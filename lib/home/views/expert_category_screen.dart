import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/service_item.dart';
import 'package:doorsy/home/widgets/service_tile.dart';

class ExpertCategoryScreen extends StatefulWidget {
  const ExpertCategoryScreen({
    super.key,
    required this.title,
    required this.categoryId,
  });

  final String title;
  final String categoryId;

  @override
  State<ExpertCategoryScreen> createState() => _ExpertCategoryScreenState();
}

class _ExpertCategoryScreenState extends State<ExpertCategoryScreen> {
  static const List<List<Color>> _serviceGradients = [
    [Color(0xFF0B6E8A), Color(0xFF35A7C8)],
    [Color(0xFF176087), Color(0xFF5CB5D8)],
    [Color(0xFF1A7F76), Color(0xFF5DC8BE)],
    [Color(0xFF1C5B8F), Color(0xFF63A8DA)],
  ];

  late Future<List<ServiceItem>> _servicesFuture;

  @override
  void initState() {
    super.initState();
    _servicesFuture = _fetchServices();
  }

  Future<List<ServiceItem>> _fetchServices() async {
    if (widget.categoryId.isEmpty) {
      return const [];
    }

    try {
      final response = await Supabase.instance.client
          .from('products')
          .select('product_id, product_name, product_name_hindi')
          .eq('is_available', true)
          .eq('category_id', widget.categoryId)
          .order('product_id');

      final items = List<Map<String, dynamic>>.from(response);
      return List<ServiceItem>.generate(items.length, (index) {
        final item = items[index];
        final colors = _serviceGradients[index % _serviceGradients.length];
        return ServiceItem(
          productId: (item['product_id'] ?? '').toString(),
          title: (item['product_name'] ?? 'Service').toString(),
          description: (item['product_name_hindi'] ?? '').toString(),
          icon: FontAwesomeIcons.receipt,
          colors: colors,
        );
      }, growable: false);
    } catch (error) {
      AppLogger.log('Category services fetch failed: $error');
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(title: Text(widget.title)),
      body: FutureBuilder<List<ServiceItem>>(
        future: _servicesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _ExpertCategoryMessage(
              message: 'Unable to load services right now.',
              action: OutlinedButton(
                onPressed: () {
                  setState(() {
                    _servicesFuture = _fetchServices();
                  });
                },
                child: const Text('Retry'),
              ),
            );
          }

          final services = snapshot.data ?? const <ServiceItem>[];
          if (services.isEmpty) {
            return const _ExpertCategoryMessage(
              message: 'No services available right now.',
            );
          }

          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              children: services
                  .map((service) => ServiceTile(service: service))
                  .toList(growable: false),
            ),
          );
        },
      ),
    );
  }
}

class _ExpertCategoryMessage extends StatelessWidget {
  const _ExpertCategoryMessage({required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.secondaryTextColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}
