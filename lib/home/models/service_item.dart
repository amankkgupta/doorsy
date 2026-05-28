import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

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
  final FaIconData icon;
  final List<Color> colors;
}
