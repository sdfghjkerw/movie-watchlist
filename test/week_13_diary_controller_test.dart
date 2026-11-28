import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:movie_watchlist/app/providers.dart';
import 'package:movie_watchlist/domain/models/diary_entry.dart';
import 'package:movie_watchlist/domain/repositories/diary_repository.dart';
import 'package:movie_watchlist/presentation/state/diary_controller.dart';
import 'package:movie_watchlist/sample_data/movies.dart';

class _MockDiaryRepository extends Mock implements DiaryRepository {}

class _FakeDiaryEntry extends Fake implements DiaryEntry {}

void main() {
  setUpAll(() => registerFallbackValue(_FakeDiaryEntry()));

  late _MockDiaryRepository repository;
  late List<DiaryEntry> savedEntries;
  var failNextSave = false;

  setUp(() {
    repository = _MockDiaryRepository();
    savedEntries = [
      DiaryEntry(
        movie: sampleMovies.first,
        score: 6,
        review: 'An earlier note',
        watchedAt: DateTime(2026, 10, 1),
      ),
    ];
    failNextSave = false;

    when(() => repository.entries)
        .thenAnswer((_) => List.unmodifiable(savedEntries));
    when(() => repository.save(any<DiaryEntry>()))
        .thenAnswer((invocation) async {
          if (failNextSave) {
            failNextSave = false;
            throw StateError('Storage unavailable');
          }
          final entry = invocation.positionalArguments.single as DiaryEntry;
          savedEntries.removeWhere((saved) => saved.movie.id == entry.movie.id);
          savedEntries.add(entry);
        });
  });

  test('diary updates preserve unrelated fields and delegate saves', () async {
    final container = ProviderContainer(
      overrides: [diaryRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(diaryProvider.notifier);
    final movie = sampleMovies.first;
    await controller.update(movie, review: 'A quieter second thought');
    await controller.update(movie, favorite: true);

    final entry = container.read(diaryProvider).single;
    expect(entry.score, 6);
    expect(entry.review, 'A quieter second thought');
    expect(entry.favorite, isTrue);
    expect(entry.watchedAt, DateTime(2026, 10, 1));
    verify(() => repository.save(any<DiaryEntry>())).called(2);
  });

  test('failed writes keep controller state and a retry can succeed', () async {
    final container = ProviderContainer(
      overrides: [diaryRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(diaryProvider.notifier);
    final movie = sampleMovies.first;

    failNextSave = true;
    await expectLater(
      controller.update(movie, review: 'Draft'),
      throwsA(isA<StateError>()),
    );
    expect(container.read(diaryProvider).single.review, 'An earlier note');

    await controller.update(movie, updateScore: true, score: 9);
    final saved = container.read(diaryProvider).single;
    expect(saved.score, 9);
    expect(saved.review, 'An earlier note');
  });

  test('invalid rating is rejected before the repository is called', () async {
    final container = ProviderContainer(
      overrides: [diaryRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(diaryProvider.notifier);

    await expectLater(
      controller.save(DiaryEntry(movie: sampleMovies.first, score: 11)),
      throwsArgumentError,
    );
    verifyNever(() => repository.save(any<DiaryEntry>()));
  });
}
