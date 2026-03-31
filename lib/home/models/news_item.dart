class NewsItem {
  const NewsItem({
    required this.title,
    required this.subtitle,
    required this.launchUrl,
    required this.imageUrl,
  });

  final String title;
  final String subtitle;
  final String launchUrl;
  final String imageUrl;

  factory NewsItem.fromMap(Map<String, dynamic> map) {
    return NewsItem(
      title: (map['title'] ?? '').toString(),
      subtitle: (map['subtitle'] ?? '').toString(),
      launchUrl: (map['launch_url'] ?? '').toString(),
      imageUrl: (map['image_url'] ?? '').toString(),
    );
  }
}
