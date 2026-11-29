import '../models/public_review.dart';
import '../models/movie.dart';

abstract interface class PublicReviewRepository {
  Stream<List<PublicReview>> watch(int movieId);
  Future<void> publish(Movie movie, PublicReview review);
  Future<void> remove(int movieId, String uid);
}
