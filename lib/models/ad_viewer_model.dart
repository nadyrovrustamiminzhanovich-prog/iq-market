class AdViewerRecord {
  final String logId;
  final String? userId;
  final String? viewerId;
  final String displayName;
  final String photoUrl;
  final String phone;
  final String email;
  final String accountType;
  final DateTime? viewedAt;

  const AdViewerRecord({
    required this.logId,
    this.userId,
    this.viewerId,
    this.displayName = '',
    this.photoUrl = '',
    this.phone = '',
    this.email = '',
    this.accountType = 'user',
    this.viewedAt,
  });

  bool get isGuest => userId == null || userId!.isEmpty;
}
