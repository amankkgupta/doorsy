import 'package:flutter/material.dart';

class ServiceItem {
  const ServiceItem({
    required this.productId,
    required this.title,
    required this.description,
    required this.icon,
    required this.colors,
  });

  final String productId;
  final String title;
  final String description;
  final IconData icon;
  final List<Color> colors;
}
