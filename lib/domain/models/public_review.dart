import 'dart:typed_data';

class PublicReview {
  const PublicReview({
    required this.uid,
    required this.name,
    required this.text,
    this.score,
    this.avatar,
    this.createdAt,
  });
  final String uid;
  final String name;
  final String text;
  final int? score;
  final Uint8List? avatar;
  final DateTime? createdAt;
}
