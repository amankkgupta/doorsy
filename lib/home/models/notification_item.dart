class NotificationItem {
  const NotificationItem({
    required this.content,
    required this.launchUrl,
    required this.createdAt,
  });

  final String content;
  final String launchUrl;
  final String createdAt;

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    return NotificationItem(
      content: (map['content'] ?? '').toString(),
      launchUrl: (map['launch_url'] ?? '').toString(),
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}
