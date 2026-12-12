class ClientReview {
  const ClientReview({
    required this.approvedAt,
    this.rating,
    this.comment = '',
  });

  final DateTime approvedAt;
  final int? rating;
  final String comment;

  factory ClientReview.fromJson(Map<String, dynamic> json) => ClientReview(
    approvedAt: DateTime.parse(json['approvedAt'] as String),
    rating: json['rating'] as int?,
    comment: json['comment'] as String? ?? '',
  );

  Map<String, dynamic> get json => {
    'approvedAt': approvedAt.toUtc().toIso8601String(),
    if (rating != null) 'rating': rating,
    if (comment.isNotEmpty) 'comment': comment,
  };

  ClientReview withFeedback(int stars, String notes) {
    if (stars < 1 || stars > 5 || notes.length > 1000) {
      throw ArgumentError('Invalid event feedback');
    }
    return ClientReview(
      approvedAt: approvedAt,
      rating: stars,
      comment: notes.trim(),
    );
  }
}
