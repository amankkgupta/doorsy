import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_theme.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  static const String _documentsBucket = 'documents';
  static const String _downloadFolderName = 'Doorsy';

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

  Future<void> _downloadDocument(String url, String name) async {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Downloading document...'),
            duration: Duration(seconds: 1),
          ),
        );
    }

    final resolvedUrl = await _resolveDocumentUrl(url);
    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
        const SnackBar(
          content: Text('Unable to download document'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    try {
      final directory = await _downloadDirectory();
      final safeName = _safeFileName(name, uri);
      final file = File('${directory.path}/$safeName');
      final client = HttpClient();
      final request = await client.getUrl(uri);
      final response = await request.close();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Download failed with status ${response.statusCode}',
          uri: uri,
        );
      }

      final bytes = await consolidateHttpClientResponseBytes(response);
      await file.writeAsBytes(bytes, flush: true);
      client.close(force: true);

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
        SnackBar(
          content: Text('Downloaded ${file.path.split('/').last}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
        const SnackBar(
          content: Text('Unable to download document'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<String> _resolveDocumentUrl(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      return trimmed;
    }

    return Supabase.instance.client.storage
        .from(_documentsBucket)
        .createSignedUrl(trimmed, 60 * 5);
  }

  Future<Directory> _downloadDirectory() async {
    if (Platform.isAndroid) {
      final picturesDirectory = Directory(
        '/storage/emulated/0/Pictures/$_downloadFolderName',
      );
      try {
        if (!await picturesDirectory.exists()) {
          await picturesDirectory.create(recursive: true);
        }
        return picturesDirectory;
      } catch (_) {}

      final scopedPicturesDirectories = await getExternalStorageDirectories(
        type: StorageDirectory.pictures,
      );
      if (scopedPicturesDirectories != null &&
          scopedPicturesDirectories.isNotEmpty) {
        final appPicturesDirectory = Directory(
          '${scopedPicturesDirectories.first.path}/$_downloadFolderName',
        );
        if (!await appPicturesDirectory.exists()) {
          await appPicturesDirectory.create(recursive: true);
        }
        return appPicturesDirectory;
      }
    }

    final documentsDirectory = await getApplicationDocumentsDirectory();
    final appDocumentsDirectory = Directory(
      '${documentsDirectory.path}/$_downloadFolderName',
    );
    if (!await appDocumentsDirectory.exists()) {
      await appDocumentsDirectory.create(recursive: true);
    }
    return appDocumentsDirectory;
  }

  String _safeFileName(String name, Uri uri) {
    final trimmedName = name.trim();
    final sanitizedName = trimmedName
        .replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_')
        .trim();

    if (sanitizedName.isNotEmpty && sanitizedName.contains('.')) {
      return sanitizedName;
    }

    final uriExtension = uri.pathSegments.isEmpty
        ? ''
        : uri.pathSegments.last.split('.').last;
    final hasExtension = uriExtension.isNotEmpty &&
        uri.pathSegments.isNotEmpty &&
        uri.pathSegments.last.contains('.');

    if (sanitizedName.isEmpty) {
      return hasExtension ? 'document.$uriExtension' : 'document';
    }

    return hasExtension ? '$sanitizedName.$uriExtension' : sanitizedName;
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
          final status = (order['status'] ?? 'Applied').toString();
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

          void copyOrderId() {
            Clipboard.setData(ClipboardData(text: orderId));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Order ID copied'),
                duration: Duration(seconds: 1),
              ),
            );
          }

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
                    _DetailRow(
                      label: 'Order ID',
                      value: orderId,
                      trailing: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: copyOrderId,
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 18,
                            color: AppTheme.seedColor,
                          ),
                        ),
                      ),
                    ),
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
                        onTap: () =>
                            _downloadDocument(firstDocumentUrl, firstDocumentName),
                      ),
                    if (secondDocumentUrl.isNotEmpty)
                      _DocumentDownloadRow(
                        name: secondDocumentName,
                        onTap: () => _downloadDocument(
                          secondDocumentUrl,
                          secondDocumentName,
                        ),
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
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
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
