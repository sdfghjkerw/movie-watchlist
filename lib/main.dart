import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'app/providers.dart';
import 'app/router.dart';
import 'app/tmdb_configuration.dart';
import 'app/local_storage.dart';
import 'app/firebase_configuration.dart';
import 'app/firebase_providers.dart';
import 'app/mapkit_bootstrap.dart';
import 'presentation/state/settings_controller.dart';
import 'presentation/state/cloud_sync_controller.dart';
import 'presentation/localization/app_strings.dart';

import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    // Identify our app to map tile providers with a stable User-Agent.
    await setHttpHeaders({
      'User-Agent': 'MovieWatchlist/1.0 (com.example.movie_watchlist)',
    });
  }
  await initializeMapKit();
  final apiKey = await loadTmdbApiKey();
  final firebaseConfiguration = await loadFirebaseConfiguration();
  var firebaseEnabled = false;
  String? firebaseSetupMessage;
  if (firebaseConfiguration?.isCurrentPlatformConfigured == true) {
    try {
      await Firebase.initializeApp(
        options: firebaseConfiguration!.currentPlatformOptions,
      );
      firebaseEnabled = true;
    } catch (error) {
      firebaseSetupMessage =
          'Firebase не запустился: $error. Локальный режим приложения доступен.';
    }
    if (firebaseEnabled &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          true,
        );
        FlutterError.onError =
            FirebaseCrashlytics.instance.recordFlutterFatalError;
        PlatformDispatcher.instance.onError = (error, stack) {
          FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
          return true;
        };
        if (const bool.fromEnvironment('CRASHLYTICS_TEST')) {
          FirebaseCrashlytics.instance.crash();
        }
      } catch (error) {
        debugPrint('Crashlytics не запустился: $error');
      }
    }
  } else {
    firebaseSetupMessage =
        'Заполни Firebase-конфигурацию для ${firebaseConfiguration?.platformName ?? 'этой платформы'} в .vscode/firebase.local.json.';
  }
  try {
    runApp(
      MovieWatchlistApp(
        apiKey: apiKey,
        useAccountStorage: true,
        firebaseConfiguration: firebaseConfiguration,
        firebaseEnabled: firebaseEnabled,
        firebaseSetupMessage: firebaseSetupMessage,
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Не удалось открыть локальное хранилище. Данные не удалены.',
                ),
                FilledButton(onPressed: main, child: const Text('Повторить')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MovieWatchlistApp extends StatelessWidget {
  const MovieWatchlistApp({
    super.key,
    this.apiKey = '',
    this.storageOverrides = const [],
    this.firebaseConfiguration,
    this.firebaseEnabled = false,
    this.firebaseSetupMessage,
    this.useAccountStorage = false,
  });
  final String apiKey;
  final List<Override> storageOverrides;
  final FirebaseLocalConfiguration? firebaseConfiguration;
  final bool firebaseEnabled;
  final String? firebaseSetupMessage;
  final bool useAccountStorage;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        tmdbApiKeyProvider.overrideWithValue(apiKey),
        firebaseEnabledProvider.overrideWithValue(firebaseEnabled),
        firebaseLocalConfigurationProvider.overrideWithValue(
          firebaseConfiguration,
        ),
        firebaseSetupMessageProvider.overrideWithValue(firebaseSetupMessage),
        ...storageOverrides,
      ],
      child: useAccountStorage
          ? _AccountStorageGate(
              baseOverrides: [
                tmdbApiKeyProvider.overrideWithValue(apiKey),
                firebaseEnabledProvider.overrideWithValue(firebaseEnabled),
                firebaseLocalConfigurationProvider.overrideWithValue(
                  firebaseConfiguration,
                ),
                firebaseSetupMessageProvider.overrideWithValue(
                  firebaseSetupMessage,
                ),
              ],
            )
          : const _AppContent(),
    );
  }
}

final _accountStorageProvider = FutureProvider.family<List<Override>, String?>(
  (ref, uid) => openLocalStorage(uid: uid),
);

class _AccountStorageGate extends ConsumerWidget {
  const _AccountStorageGate({required this.baseOverrides});
  final List<Override> baseOverrides;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    if (auth.isLoading) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    final uid = auth.value?.uid;
    return ref
        .watch(_accountStorageProvider(uid))
        .when(
          data: (overrides) => _AccountApp(
            key: ValueKey(uid ?? 'guest'),
            overrides: [...baseOverrides, ...overrides],
          ),
          loading: () => const MaterialApp(
            home: Scaffold(body: Center(child: CircularProgressIndicator())),
          ),
          error: (_, _) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => ref.invalidate(_accountStorageProvider(uid)),
                  child: const Text('Повторить открытие дневника'),
                ),
              ),
            ),
          ),
        );
  }
}

class _AccountApp extends StatefulWidget {
  const _AccountApp({super.key, required this.overrides});
  final List<Override> overrides;
  @override
  State<_AccountApp> createState() => _AccountAppState();
}

class _AccountAppState extends State<_AccountApp> {
  late final ProviderContainer container = ProviderContainer(
    overrides: widget.overrides,
  );
  @override
  void dispose() {
    container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(
    container: container,
    child: const _AppContent(),
  );
}

class _AppContent extends StatelessWidget {
  const _AppContent();
  @override
  Widget build(BuildContext context) => Consumer(
    builder: (context, ref, _) {
      final settings = ref.watch(settingsProvider);
      if (ref.watch(firebaseEnabledProvider)) {
        ref.watch(cloudSyncProvider);
        ref.watch(cloudSyncAuthBootstrapProvider);
      }
      final router = ref.watch(appRouterProvider);
      return AppLanguage(
        language: settings.language,
        child: MaterialApp.router(
          title: 'Movie Watchlist',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: switch (settings.theme) {
            'light' => ThemeMode.light,
            'system' => ThemeMode.system,
            _ => ThemeMode.dark,
          },
          locale: Locale(settings.language),
          supportedLocales: const [Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
        ),
      );
    },
  );
}
