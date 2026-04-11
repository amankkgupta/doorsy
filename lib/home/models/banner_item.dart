class BannerItem {
  const BannerItem({
    required this.imageUrl,
    required this.launchUrl,
  });

  final String imageUrl;
  final String launchUrl;

  factory BannerItem.fromMap(Map<String, dynamic> map) {
    return BannerItem(
      imageUrl: (map['banner_url'] ?? '').toString(),
      launchUrl: (map['launch_url'] ?? '').toString(),
    );
  }
}
