import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:movie_watchlist/app/firebase_providers.dart';
import 'package:movie_watchlist/app/public_review_providers.dart';
import 'package:movie_watchlist/domain/models/authenticated_user.dart';
import 'package:movie_watchlist/domain/models/movie.dart';
import 'package:movie_watchlist/domain/models/public_review.dart';
import 'package:movie_watchlist/domain/repositories/public_review_repository.dart';

class MemoryPublicReviews implements PublicReviewRepository {
  final entries = <int, List<PublicReview>>{};
  final changes = StreamController<void>.broadcast(sync: true);
  bool fail = false;
  @override
  Stream<List<PublicReview>> watch(int movieId) async* {
    yield List.of(entries[movieId] ?? []);
    await for (final _ in changes.stream) {
      yield List.of(entries[movieId] ?? []);
    }
  }

  @override
  Future<void> publish(Movie movie, PublicReview review) async {
    if (fail) {
      throw StateError('Offline');
    }
    final values = entries.putIfAbsent(movie.id, () => []);
    if (values.any((entry) => entry.uid == review.uid)) {
      throw StateError('Exists');
    }
    values.insert(0, review);
    changes.add(null);
  }

  @override
  Future<void> remove(int movieId, String uid) async {
    if (fail) {
      throw StateError('Offline');
    }
    entries[movieId]?.removeWhere((entry) => entry.uid == uid);
    changes.add(null);
  }
}

List<Override> publicReviewOverrides(
  MemoryPublicReviews repository, {
  String? uid = 'author',
}) => [
  publicReviewRepositoryProvider.overrideWithValue(repository),
  authStateProvider.overrideWith(
    (ref) => Stream.value(
      uid == null
          ? null
          : AuthenticatedUser(uid: uid, displayName: 'Test author'),
    ),
  ),
];
