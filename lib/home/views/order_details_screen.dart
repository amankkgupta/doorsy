import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorstep/app_theme.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  Future<Map<String, dynamic>>? _orderFuture;
  String? _orderId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final orderId = ModalRoute.of(context)!.settings.arguments as String;
    if (_orderId == orderId) {
      return;
    }

    _orderId = orderId;
    _orderFuture = _fetchOrderDetails(orderId);
  }

  Future<Map<String, dynamic>> _fetchOrderDetails(String orderId) async {
    try {
      final response = await Supabase.instance.client
          .from('orders')
          .select('''
            order_id,
            created_at,
            product_name,
            message,
            status,
            first_document_url,
            second_document_name,
            first_document_name,
            second_document_url,
            phone,
            applicant_name,
            is_others,
            support_phone
          ''')
          .eq('order_id', orderId)
          .single();

      return Map<String, dynamic>.from(response);
    } catch (error) {
      print(error);
      rethrow;
    }
  }

  String _formatDate(dynamic value) {
    if (value is! String || value.isEmpty) {
      return '--';
    }

    final dateTime = DateTime.tryParse(value);
    if (dateTime == null) {
      return value;
    }

    final local = dateTime.toLocal();
    final month = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ][local.month - 1];
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${local.day} $month ${local.year}, $hour:$minute $period';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF239D55);
      case 'rejected':
        return const Color(0xFFD24B4B);
      case 'refunded':
        return const Color(0xFF9C6ADE);
      case 'in progress':
      case 'in_progress':
        return const Color(0xFFE39A22);
      case 'applied':
      default:
        return AppTheme.seedColor;
    }
  }

  Future<void> _openDocument(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (launched || !mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Unable to open document'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Details'),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _orderFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Unable to load order details right now.',
                  style: TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 15,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final order = snapshot.data!;
          final orderId = (order['order_id'] ?? '--').toString();
          final productName = (order['product_name'] ?? 'Unknown Product').toString();
          final applicantName =
              (order['applicant_name'] ?? 'Unknown Applicant').toString();
          final message = (order['message'] ?? 'No message available').toString();
          final status = (order['order_status'] ?? 'Applied').toString();
          final createdAt = _formatDate(order['created_at']);
          final phone = (order['phone'] ?? '--').toString();
          final supportPhone = (order['support_phone'] ?? '').toString();
          final isOthers = order['is_others'] == true;
          final firstDocumentUrl = (order['first_document_url'] ?? '').toString().trim();
          final firstDocumentName =
              (order['first_document_name'] ?? 'First Document').toString();
          final secondDocumentUrl = (order['second_document_url'] ?? '').toString().trim();
          final secondDocumentName =
              (order['second_document_name'] ?? 'Second Document').toString();
          final statusColor = _statusColor(status);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [AppTheme.splashDark, AppTheme.splashLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        productName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            color: statusColor == AppTheme.seedColor
                                ? Colors.white
                                : statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _DetailCard(
                  children: [
                    _DetailRow(label: 'Order ID', value: orderId),
                    _DetailRow(label: 'Created At', value: createdAt),
                    _DetailRow(label: 'Applicant', value: applicantName),
                    _DetailRow(label: 'Phone', value: phone),
                    if (isOthers && supportPhone.isNotEmpty)
                      _DetailRow(label: 'Support Phone', value: supportPhone),
                    _DetailRow(label: 'Message', value: message),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Documents',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _DetailCard(
                  children: [
                    if (firstDocumentUrl.isNotEmpty)
                      _DocumentDownloadRow(
                        name: firstDocumentName,
                        onTap: () => _openDocument(firstDocumentUrl),
                      ),
                    if (secondDocumentUrl.isNotEmpty)
                      _DocumentDownloadRow(
                        name: secondDocumentName,
                        onTap: () => _openDocument(secondDocumentUrl),
                      ),
                    if (firstDocumentUrl.isEmpty && secondDocumentUrl.isEmpty)
                      const Text(
                        'No documents available.',
                        style: TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 15,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: AppTheme.cardShadowColor,
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: List.generate(
          children.length,
          (index) => Padding(
            padding: EdgeInsets.only(bottom: index == children.length - 1 ? 0 : 12),
            child: children[index],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _DocumentDownloadRow extends StatelessWidget {
  const _DocumentDownloadRow({
    required this.name,
    required this.onTap,
  });

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FBFD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCEBF1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(
                Icons.download_rounded,
                size: 20,
                color: AppTheme.seedColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
