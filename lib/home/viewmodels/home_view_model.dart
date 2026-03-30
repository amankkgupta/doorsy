import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/service_item.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel() {
    loadProducts();
  }

  static const int homeTabIndex = 0;
  static const int updatesTabIndex = 1;
  static const int chatTabIndex = 2;
  static const int ordersTabIndex = 3;
  static const int profileTabIndex = 4;

  static const List<List<Color>> _serviceGradients = [
    [Color(0xFF0B6E8A), Color(0xFF35A7C8)],
    [Color(0xFF176087), Color(0xFF5CB5D8)],
    [Color(0xFF1A7F76), Color(0xFF5DC8BE)],
    [Color(0xFF1C5B8F), Color(0xFF63A8DA)],
  ];

  int _currentIndex = 0;
  bool _isLoadingProducts = false;
  String? _productsError;
  List<ServiceItem> _services = const [];

  int get currentIndex => _currentIndex;
  bool get isLoadingProducts => _isLoadingProducts;
  String? get productsError => _productsError;
  List<ServiceItem> get services => List.unmodifiable(_services);

  Future<void> loadProducts() async {
    _isLoadingProducts = true;
    _productsError = null;
    notifyListeners();

    try {
      final response = await Supabase.instance.client
          .from('products')
          .select('product_id, product_name, product_name_hindi')
          .order('product_id');

      final items = List<Map<String, dynamic>>.from(response);
      _services = List<ServiceItem>.generate(items.length, (index) {
        final item = items[index];
        final colors = _serviceGradients[index % _serviceGradients.length];
        return ServiceItem(
          productId: (item['product_id'] ?? '').toString(),
          title: (item['product_name'] ?? 'Service').toString(),
          description: (item['product_name_hindi'] ?? '').toString(),
          icon: Icons.receipt_long_rounded,
          colors: colors,
        );
      }, growable: false);
    } catch (_) {
      _productsError = 'Unable to load services right now.';
    } finally {
      _isLoadingProducts = false;
      notifyListeners();
    }
  }

  void updateCurrentIndex(int index) {
    if (_currentIndex == index) {
      return;
    }

    _currentIndex = index;
    notifyListeners();
  }
}
