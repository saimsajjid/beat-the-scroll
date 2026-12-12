import 'package:cloud_firestore/cloud_firestore.dart';

class PlaceReview {
  const PlaceReview({
    required this.id,
    required this.placeId,
    required this.placeName,
    required this.uid,
    required this.authorName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String placeId;
  final String placeName;
  final String uid;
  final String authorName;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory PlaceReview.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final createdRaw = data['createdAt'];
    return PlaceReview(
      id: doc.id,
      placeId: (data['placeId'] as String?) ?? '',
      placeName: (data['placeName'] as String?) ?? '',
      uid: (data['uid'] as String?) ?? '',
      authorName: (data['authorName'] as String?) ?? 'Student',
      rating: ((data['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
      comment: (data['comment'] as String?) ?? '',
      createdAt:
          createdRaw is Timestamp ? createdRaw.toDate() : DateTime.now(),
    );
  }
}
