import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:movie_watchlist/app/providers.dart';
import 'package:movie_watchlist/data/repositories/diary_repositories.dart';
import 'package:movie_watchlist/data/repositories/in_memory_watchlist_repository.dart';
import 'package:movie_watchlist/data/repositories/static_catalog_repository.dart';
import 'package:movie_watchlist/main.dart';
import 'package:movie_watchlist/presentation/widgets/movie_card.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('movie diary flow persists across collection and reviews', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final diary = InMemoryDiaryRepository();
    final watchlist = InMemoryWatchlistRepository();
    await tester.pumpWidget(
      MovieWatchlistApp(
        storageOverrides: [
          catalogRepositoryProvider.overrideWithValue(
            StaticCatalogRepository(),
          ),
          diaryRepositoryProvider.overrideWithValue(diary),
          watchlistRepositoryProvider.overrideWithValue(watchlist),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(MovieCard).first);
    await tester.pumpAndSettle();
    expect(find.text('Interstellar'), findsWidgets);

    final watchlistButton = find.byKey(const ValueKey('toggle-watchlist'));
    await tester.ensureVisible(watchlistButton);
    await tester.tap(watchlistButton);
    await tester.pumpAndSettle();
    expect(watchlist.movies, hasLength(1));

    final rating = find.byKey(const ValueKey('rating-star-8'));
    await tester.ensureVisible(rating);
    await tester.tap(rating);
    await tester.pumpAndSettle();

    final reviewField = find.byKey(const ValueKey('review-text'));
    await tester.ensureVisible(reviewField);
    await tester.enterText(reviewField, 'A film I want to remember.');
    final saveButton = find.byKey(const ValueKey('save-diary'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(diary.entries.single.score, 8);
    expect(diary.entries.single.review, 'A film I want to remember.');

    await tester.tap(find.text('Коллекция'));
    await tester.pumpAndSettle();
    expect(find.text('Interstellar'), findsWidgets);

    await tester.tap(find.text('Отзывы'));
    await tester.pumpAndSettle();
    expect(find.text('A film I want to remember.'), findsOneWidget);

    final reviewEntry = find.byKey(const ValueKey('review-entry-1'));
    await tester.ensureVisible(reviewEntry);
    await tester.tap(reviewEntry);
    await tester.pumpAndSettle();

    final reopenedReview = tester.widget<TextField>(reviewField).controller;
    expect(reopenedReview?.text, 'A film I want to remember.');
    expect(diary.entries.single.score, 8);
    expect(tester.takeException(), isNull);
  });
}
