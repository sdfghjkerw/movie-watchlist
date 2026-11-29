import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:yandex_maps_mapkit_lite/init.dart' as mapkit_init;
import 'package:yandex_maps_mapkit_lite/mapkit_factory.dart' as mapkit_factory;

bool _initialized = false;
late final _MapKitLifecycleObserver _lifecycleObserver;

Future<bool> initializeMapKit() async {
  if (!Platform.isAndroid) return false;
  try {
    final config = jsonDecode(
      await rootBundle.loadString('.vscode/maps.local.json'),
    ) as Map<String, dynamic>;
    final apiKey = config['mapKitApiKey'] as String?;
    if (apiKey == null || apiKey.trim().isEmpty) return false;

    await mapkit_init.initMapkit(apiKey: apiKey.trim(), locale: 'ru_RU');
    // Geolocator asks for the user's location only when they start the cinema
    // search. Keep the map SDK from requesting location permission on startup.
    mapkit_factory.mapkit.setLocationManager(
      mapkit_factory.mapkit.createDummyLocationManager(),
    );
    mapkit_factory.mapkit.onStart();
    _lifecycleObserver = _MapKitLifecycleObserver();
    WidgetsBinding.instance.addObserver(_lifecycleObserver);
    _initialized = true;
    return true;
  } catch (error, stackTrace) {
    debugPrint('Yandex MapKit не удалось инициализировать: $error');
    debugPrintStack(stackTrace: stackTrace);
    return false;
  }
}

bool get isMapKitInitialized => _initialized;

class _MapKitLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        mapkit_factory.mapkit.onStart();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        mapkit_factory.mapkit.onStop();
      case AppLifecycleState.detached:
        mapkit_factory.mapkit.onTerminate();
    }
  }
}
