class NewsItem {
  const NewsItem({
    required this.title,
    required this.createdAt,
    required this.launchUrl,
    required this.imageUrl,
  });

  final String title;
  final String createdAt;
  final String launchUrl;
  final String imageUrl;

  factory NewsItem.fromMap(Map<String, dynamic> map) {
    return NewsItem(
      title: (map['title'] ?? '').toString(),
      createdAt: (map['created_at'] ?? '').toString(),
      launchUrl: (map['launch_url'] ?? '').toString(),
      imageUrl: (map['image_url'] ?? '').toString(),
    );
  }
}
