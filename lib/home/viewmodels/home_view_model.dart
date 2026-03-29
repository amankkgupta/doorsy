import 'package:flutter/material.dart';

import '../models/service_item.dart';

class HomeViewModel extends ChangeNotifier {
  static const int homeTabIndex = 0;
  static const int updatesTabIndex = 1;
  static const int chatTabIndex = 2;
  static const int ordersTabIndex = 3;
  static const int profileTabIndex = 4;

  int _currentIndex = 0;

  final List<ServiceItem> _services = const [
    ServiceItem(
      title: 'Income Certificate',
      description: 'आय प्रमाण पत्र',
      icon: Icons.receipt_long_rounded,
      colors: [Color(0xFF0B6E8A), Color(0xFF35A7C8)],
    ),
    ServiceItem(
      title: 'Resident Certificate',
      description: 'निवास प्रमाण पत्र',
      icon: Icons.receipt_long_rounded,
      colors: [Color(0xFF176087), Color(0xFF5CB5D8)],
    ),
    ServiceItem(
      title: 'Resident Certificate',
      description: 'निवास प्रमाण पत्र',
      icon: Icons.receipt_long_rounded,
      colors: [Color(0xFF1A7F76), Color(0xFF5DC8BE)],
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
