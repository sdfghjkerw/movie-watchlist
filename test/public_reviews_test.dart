import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_watchlist/domain/models/public_review.dart';
import 'package:movie_watchlist/presentation/widgets/public_reviews.dart';
import 'package:movie_watchlist/sample_data/movies.dart';
import 'package:movie_watchlist/theme/app_theme.dart';

import 'public_review_fixture.dart';

void main() {
  for (final dark in [true, false]) {
    testWidgets(
      'Publish turns the draft into a record, failure retains input, owner can delete ($dark)',
      (tester) async {
        final repository = MemoryPublicReviews();
        addTearDown(repository.changes.close);
        repository.entries[sampleMovies.first.id] = [
          const PublicReview(
            uid: 'other',
            name: 'Another viewer',
            text: 'Their impression',
            score: 6,
          ),
        ];
        await tester.pumpWidget(
          ProviderScope(
            overrides: publicReviewOverrides(repository),
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: PublicReviewSection(movie: sampleMovies.first),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String key) async {
          final finder = find.byKey(ValueKey(key));
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap('rating-star-8');
        await tester.enterText(
          find.byKey(const ValueKey('review-text')),
          'My impression',
        );
        repository.fail = true;
        await tap('save-diary');
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('review-text')))
              .controller!
              .text,
          'My impression',
        );
        expect(find.text('8/10'), findsOneWidget);
        expect(
          find.text('Не удалось опубликовать. Текст сохранён в форме.'),
          findsOneWidget,
        );
        repository.fail = false;
        await tap('save-diary');
        expect(find.byKey(const ValueKey('review-text')), findsNothing);
        expect(find.text('My impression'), findsOneWidget);
        expect(find.text('Their impression'), findsOneWidget);
        expect(find.byKey(const ValueKey('delete-own-review')), findsOneWidget);
        await tap('delete-own-review');
        await tester.tap(find.text('Удалить'));
        await tester.pumpAndSettle();
        expect(find.text('My impression'), findsNothing);
        expect(find.text('Their impression'), findsOneWidget);
        expect(find.byKey(const ValueKey('review-text')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Signed-out viewers can read but cannot publish or delete', (
    tester,
  ) async {
    final repository = MemoryPublicReviews();
    addTearDown(repository.changes.close);
    repository.entries[sampleMovies.first.id] = [
      const PublicReview(uid: 'other', name: '', text: 'Public text', score: 9),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: publicReviewOverrides(repository, uid: null),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PublicReviewSection(movie: sampleMovies.first),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Public text'), findsOneWidget);
    expect(find.byKey(const ValueKey('review-text')), findsNothing);
    expect(find.byKey(const ValueKey('delete-own-review')), findsNothing);
    expect(find.byKey(const ValueKey('sign-in-to-review')), findsOneWidget);
  });
}
