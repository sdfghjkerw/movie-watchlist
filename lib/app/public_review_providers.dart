import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/firestore_public_review_repository.dart';
import '../domain/models/public_review.dart';
import '../domain/repositories/public_review_repository.dart';
import 'firebase_providers.dart';

final publicReviewRepositoryProvider = Provider<PublicReviewRepository?>(
  (ref) => ref.watch(firebaseEnabledProvider)
      ? FirestorePublicReviewRepository(FirebaseFirestore.instance)
      : null,
);
final publicReviewsProvider = StreamProvider.autoDispose
    .family<List<PublicReview>, int>(
      (ref, movieId) =>
          ref.watch(publicReviewRepositoryProvider)?.watch(movieId) ??
          Stream.value([]),
    );
