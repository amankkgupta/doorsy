class ExpertCategoryItem {
  const ExpertCategoryItem({
    required this.categoryId,
    required this.title,
    required this.description,
    required this.iconName,
  });

  final String categoryId;
  final String title;
  final String description;
  final String iconName;

  factory ExpertCategoryItem.fromMap(Map<String, dynamic> map) {
    return ExpertCategoryItem(
      categoryId: (map['category_id'] ?? '').toString().trim(),
      title: (map['category_name'] ?? '').toString().trim(),
      description: (map['category_description'] ?? '').toString().trim(),
      iconName: (map['category_icon'] ?? '').toString().trim(),
    );
  }
}
