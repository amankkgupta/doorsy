import 'package:flutter/material.dart';

import '../models/service_item.dart';


class HomeViewModel extends ChangeNotifier {
  int _currentIndex = 0;

  final List<ServiceItem> _services = const [
    ServiceItem(
      title: 'Daily Essentials',
      description: 'Groceries, snacks, and staples delivered to your doorstep.',
      icon: Icons.shopping_bag_rounded,
      colors: [Color(0xFF0B6E8A), Color(0xFF35A7C8)],
    ),
    ServiceItem(
      title: 'Home Support',
      description: 'Book quick help for cleaning, repairs, and home services.',
      icon: Icons.home_repair_service_rounded,
      colors: [Color(0xFF176087), Color(0xFF5CB5D8)],
    ),
    ServiceItem(
      title: 'Health Care',
      description: 'Medicine pickups and wellness support when you need it.',
      icon: Icons.local_hospital_rounded,
      colors: [Color(0xFF1A7F76), Color(0xFF5DC8BE)],
    ),
    ServiceItem(
      title: 'Fast Delivery',
      description: 'Track same-day doorstep deliveries with live order updates.',
      icon: Icons.local_shipping_rounded,
      colors: [Color(0xFF2B5C8A), Color(0xFF82B9E8)],
    ),
  ];

  int get currentIndex => _currentIndex;
  List<ServiceItem> get services => List.unmodifiable(_services);

  void updateCurrentIndex(int index) {
    if (_currentIndex == index) {
      return;
    }

    _currentIndex = index;
    notifyListeners();
  }
}
