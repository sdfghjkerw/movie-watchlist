import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models/movie.dart';
import '../../domain/models/public_review.dart';
import '../../domain/repositories/public_review_repository.dart';
import '../local/movie_codec.dart';

class FirestorePublicReviewRepository implements PublicReviewRepository {
  FirestorePublicReviewRepository(this.db);
  final FirebaseFirestore db;
  DocumentReference<Map<String, dynamic>> _review(int movieId, String uid) => db
      .collection('movieReviews')
      .doc('$movieId')
      .collection('entries')
      .doc(uid);
  DocumentReference<Map<String, dynamic>> _marker(int movieId, String uid) => db
      .collection('users')
      .doc(uid)
      .collection('reviewMigration')
      .doc('$movieId');

  @override
  Stream<List<PublicReview>> watch(int movieId) => db
      .collection('movieReviews')
      .doc('$movieId')
      .collection('entries')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map((doc) {
          final data = doc.data();
          return PublicReview(
            uid: doc.id,
            name: data['name'] as String,
            text: data['text'] as String,
            score: data['score'] as int?,
            avatar: (data['avatar'] as Blob?)?.bytes,
            createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
          );
        }).toList(),
      );

  @override
  Future<void> publish(Movie movie, PublicReview review) =>
      _publish(movie, review, migrating: false);

  Future<void> migrate(Movie movie, PublicReview review) =>
      _publish(movie, review, migrating: true);

  Future<void> _publish(
    Movie movie,
    PublicReview review, {
    required bool migrating,
  }) async {
    if ((review.score == null && review.text.trim().isEmpty) ||
        (review.score != null && (review.score! < 1 || review.score! > 10)) ||
        review.text.length > 10000) {
      throw ArgumentError('Invalid review');
    }
    await db.runTransaction((transaction) async {
      final document = _review(movie.id, review.uid);
      final marker = _marker(movie.id, review.uid);
      final existing = await transaction.get(document);
      final migrated = await transaction.get(marker);
      final diaryRef = db
          .collection('users')
          .doc(review.uid)
          .collection('diary')
          .doc('${movie.id}');
      final diary = await transaction.get(diaryRef);
      if (migrating && (migrated.exists || existing.exists)) return;
      if (existing.exists) throw StateError('Отзыв уже опубликован.');
      transaction.set(document, {
        'uid': review.uid,
        'name': review.name.trim(),
        'text': review.text.trim(),
        'score': review.score,
        'avatar': review.avatar == null || review.avatar!.length > 131072
            ? null
            : Blob(review.avatar!),
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(marker, {'updatedAt': FieldValue.serverTimestamp()});
      transaction.set(diaryRef, {
        if (!diary.exists) ...{'favorite': false, 'watchedAt': null},
        'movie': encodeMovie(movie),
        'review': review.text.trim(),
        'score': review.score,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  @override
  Future<void> remove(int movieId, String uid) async {
    await db.runTransaction((transaction) async {
      final diary = db
          .collection('users')
          .doc(uid)
          .collection('diary')
          .doc('$movieId');
      final existingDiary = await transaction.get(diary);
      transaction.delete(_review(movieId, uid));
      // Preserve a marker so an old offline copy cannot republish a deleted review.
      transaction.set(_marker(movieId, uid), {
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (existingDiary.exists) {
        transaction.update(diary, {
          'review': '',
          'score': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}
