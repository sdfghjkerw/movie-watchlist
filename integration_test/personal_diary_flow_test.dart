import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:movie_watchlist/app/firebase_providers.dart';
import 'package:movie_watchlist/app/providers.dart';
import 'package:movie_watchlist/app/public_review_providers.dart';
import 'package:movie_watchlist/data/repositories/diary_repositories.dart';
import 'package:movie_watchlist/data/repositories/in_memory_watchlist_repository.dart';
import 'package:movie_watchlist/data/repositories/static_catalog_repository.dart';
import 'package:movie_watchlist/main.dart';
import 'package:movie_watchlist/domain/models/authenticated_user.dart';
import 'package:movie_watchlist/domain/models/movie.dart';
import 'package:movie_watchlist/domain/models/public_review.dart';
import 'package:movie_watchlist/domain/repositories/public_review_repository.dart';
import 'package:movie_watchlist/presentation/widgets/movie_card.dart';

class _MemoryPublicReviews implements PublicReviewRepository {
  final _entries = <int, List<PublicReview>>{};
  final _changes = StreamController<void>.broadcast(sync: true);

  @override
  Stream<List<PublicReview>> watch(int movieId) async* {
    yield List.of(_entries[movieId] ?? []);
    await for (final _ in _changes.stream) {
      yield List.of(_entries[movieId] ?? []);
    }
  }

  @override
  Future<void> publish(Movie movie, PublicReview review) async {
    _entries.putIfAbsent(movie.id, () => []).insert(0, review);
    _changes.add(null);
  }

  @override
  Future<void> remove(int movieId, String uid) async {
    _entries[movieId]?.removeWhere((entry) => entry.uid == uid);
    _changes.add(null);
  }
}

List<Override> _reviewOverrides() => [
  publicReviewRepositoryProvider.overrideWithValue(_MemoryPublicReviews()),
  authStateProvider.overrideWith(
    (ref) => Stream.value(
      const AuthenticatedUser(uid: 'author', displayName: 'Test author'),
    ),
  ),
];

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
          ..._reviewOverrides(),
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

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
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

    expect(find.text('A film I want to remember.'), findsWidgets);
    expect(reviewField, findsNothing);
    expect(diary.entries.single.score, 8);
    expect(tester.takeException(), isNull);
  });
}
