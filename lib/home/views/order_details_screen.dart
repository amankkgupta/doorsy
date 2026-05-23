import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/shared/time_slot_picker.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  static const String _documentsBucket = 'documents';

  Future<Map<String, dynamic>>? _orderFuture;
  String? _orderId;
  ScaffoldMessengerState? _scaffoldMessenger;
  bool _isUpdatingTimeSlot = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scaffoldMessenger = ScaffoldMessenger.maybeOf(context);

    final orderId = ModalRoute.of(context)!.settings.arguments as String;
    if (_orderId == orderId) {
      return;
    }

    _orderId = orderId;
    _orderFuture = _fetchOrderDetails(orderId);
  }

  void _showSnackBar(SnackBar snackBar) {
    final messenger = _scaffoldMessenger;
    if (!mounted || messenger == null) {
      return;
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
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
            time_slot,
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
      AppLogger.log('Order details fetch failed: $error');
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

  bool _hasTimeSlot(dynamic value) {
    return value is String && value.trim().isNotEmpty;
  }

  DateTime? _parseDateTime(dynamic value) {
    if (value is! String || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value)?.toLocal();
  }

  Future<void> _changeTimeSlot(String orderId, dynamic currentValue) async {
    if (_isUpdatingTimeSlot) {
      return;
    }

    final pickedTimeSlot = await showTimeSlotPicker(
      context,
      selectedTimeSlot: _parseDateTime(currentValue),
    );
    if (pickedTimeSlot == null || !mounted) {
      return;
    }

    setState(() {
      _isUpdatingTimeSlot = true;
    });

    try {
      await Supabase.instance.client
          .from('orders')
          .update({'time_slot': pickedTimeSlot.toIso8601String()})
          .eq('order_id', orderId);

      if (!mounted) {
        return;
      }

      setState(() {
        _orderFuture = _fetchOrderDetails(orderId);
      });
      context.read<HomeViewModel>().requestOrdersRefresh();
      _showSnackBar(
        const SnackBar(
          content: Text('Time slot updated'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (error) {
      AppLogger.log('Time slot update failed: $error');
      if (!mounted) {
        return;
      }

      _showSnackBar(
        const SnackBar(
          content: Text('Unable to update time slot'),
          duration: Duration(seconds: 1),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingTimeSlot = false;
        });
      }
    }
  }

  Color _statusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'completed':
        return const Color(0xFF239D55);
      case 'rejected':
        return const Color(0xFFD24B4B);
      case 'refunded':
        return const Color(0xFF9C6ADE);
      case 'in progress':
      case 'in_progress':
      case 'action needed':
      case 'action_needed':
        return const Color(0xFFE39A22);
      case 'applied':
      default:
        return AppTheme.seedColor;
    }
  }

  String _formatStatus(String status) {
    switch (status.trim().toLowerCase()) {
      case 'in_progress':
      case 'in progress':
        return 'In Progress';
      case 'applied':
        return 'Applied';
      case 'completed':
        return 'Completed';
      case 'rejected':
        return 'Rejected';
      case 'refunded':
        return 'Refunded';
      case 'action_needed':
      case 'action needed':
        return 'Action Needed';
      default:
        return status;
    }
  }

  Future<void> _openHelpOnWhatsApp({
    required String orderId,
    required String applicantName,
  }) async {
    final baseUri = Uri.tryParse(AppConstants.supportWhatsAppUrl);
    if (baseUri == null) {
      _showSnackBar(
        const SnackBar(
          content: Text('Unable to open WhatsApp right now.'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    final message =
        'Hi, I need help with my order.'
        '\nOrder ID: $orderId'
        '\nApplicant Name: $applicantName'
        '\nYour message: \n';
    final uri = baseUri.replace(
      queryParameters: {...baseUri.queryParameters, 'text': message},
    );

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched || !mounted) {
      return;
    }

    _showSnackBar(
      const SnackBar(
        content: Text('Unable to open WhatsApp right now.'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _downloadDocument(String url, String name) async {
    _showSnackBar(
      const SnackBar(
        content: Text('Downloading document...'),
        duration: Duration(seconds: 1),
      ),
    );

    final resolvedUrl = await _resolveDocumentUrl(url);
    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null) {
      if (!mounted) {
        return;
      }

      _showSnackBar(
        const SnackBar(
          content: Text('Unable to download document'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    try {
      final safeName = _safeFileName(name, uri);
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
      client.close(force: true);
      final fileExtension = _fileExtension(safeName);
      final fileNameWithoutExtension = _fileNameWithoutExtension(safeName);
      final mimeType = _mimeTypeForFileName(safeName);

      if (Platform.isAndroid) {
        await FileSaver.instance.saveAs(
          name: fileNameWithoutExtension,
          bytes: bytes,
          fileExtension: fileExtension,
          mimeType: mimeType,
        );
      } else {
        await FileSaver.instance.saveFile(
          name: fileNameWithoutExtension,
          bytes: bytes,
          fileExtension: fileExtension,
          mimeType: mimeType,
        );
      }

      if (!mounted) {
        return;
      }

      _showSnackBar(
        SnackBar(
          content: Text(
            Platform.isAndroid
                ? 'Choose Downloads or Pictures to save $safeName'
                : 'Saved $safeName',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      AppLogger.log('Document download failed: $e');
      if (!mounted) {
        return;
      }

      _showSnackBar(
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
    final hasExtension =
        uriExtension.isNotEmpty &&
        uri.pathSegments.isNotEmpty &&
        uri.pathSegments.last.contains('.');

    if (sanitizedName.isEmpty) {
      return hasExtension ? 'document.$uriExtension' : 'document';
    }

    return hasExtension ? '$sanitizedName.$uriExtension' : sanitizedName;
  }

  String _fileExtension(String fileName) {
    final parts = fileName.split('.');
    if (parts.length < 2) {
      return '';
    }
    return parts.last;
  }

  String _fileNameWithoutExtension(String fileName) {
    final parts = fileName.split('.');
    if (parts.length < 2) {
      return fileName;
    }
    parts.removeLast();
    return parts.join('.');
  }

  MimeType _mimeTypeForFileName(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    switch (extension) {
      case 'pdf':
        return MimeType.pdf;
      case 'jpg':
      case 'jpeg':
        return MimeType.jpeg;
      case 'png':
        return MimeType.png;
      case 'webp':
        return MimeType.webp;
      default:
        return MimeType.other;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order Details')),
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
          final productName = (order['product_name'] ?? 'Unknown Product')
              .toString();
          final applicantName = (order['applicant_name'] ?? 'Unknown Applicant')
              .toString();
          final message = (order['message'] ?? 'No message available')
              .toString();
          final status = (order['status'] ?? 'Applied').toString();
          final displayStatus = _formatStatus(status);
          final createdAt = _formatDate(order['created_at']);
          final hasTimeSlot = _hasTimeSlot(order['time_slot']);
          final timeSlot = hasTimeSlot ? _formatDate(order['time_slot']) : '';
          final phone = (order['phone'] ?? '--').toString();
          final supportPhone = (order['support_phone'] ?? '').toString();
          final isOthers = order['is_others'] == true;
          final firstDocumentUrl = (order['first_document_url'] ?? '')
              .toString()
              .trim();
          final firstDocumentName =
              (order['first_document_name'] ?? 'First Document').toString();
          final secondDocumentUrl = (order['second_document_url'] ?? '')
              .toString()
              .trim();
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
                    _DetailRow(
                      label: 'Status',
                      value: displayStatus,
                      valueWidget: _StatusBadge(
                        status: displayStatus,
                        color: statusColor,
                      ),
                    ),
                    _DetailRow(label: 'Book Date', value: createdAt),
                    _DetailRow(label: 'Applicant', value: applicantName),
                    _DetailRow(label: 'Phone', value: phone),
                    if (isOthers && supportPhone.isNotEmpty)
                      _DetailRow(label: 'Support Phone', value: supportPhone),
                    _DetailRow(label: 'Message', value: message),
                    if (hasTimeSlot)
                      _DetailRow(
                        label: 'Time Slot',
                        value: timeSlot,
                        emphasized: true,
                        note:
                            'At your selected time slot, please open the chat and send "Hi" so our team can connect with you quickly.',
                        trailing: _isUpdatingTimeSlot
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _changeTimeSlot(
                                  orderId,
                                  order['time_slot'],
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.edit_calendar_rounded,
                                    size: 20,
                                    color: AppTheme.seedColor,
                                  ),
                                ),
                              ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openHelpOnWhatsApp(
                      orderId: orderId,
                      applicantName: applicantName,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1FAF5A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.support_agent_rounded, size: 20),
                    label: const Text(
                      'Need help? Connect on WhatsApp',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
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
                        onTap: () => _downloadDocument(
                          firstDocumentUrl,
                          firstDocumentName,
                        ),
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
            padding: EdgeInsets.only(
              bottom: index == children.length - 1 ? 0 : 12,
            ),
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
    this.emphasized = false,
    this.note,
    this.valueWidget,
  });

  final String label;
  final String value;
  final Widget? trailing;
  final bool emphasized;
  final String? note;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    final row = Row(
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
                child:
                    valueWidget ??
                    Text(
                      value,
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 14,
                        fontWeight: emphasized
                            ? FontWeight.w800
                            : FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ],
    );

    if (!emphasized) {
      return row;
    }

    final noteText = note;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.seedColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.seedColor.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          if (noteText != null && noteText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              noteText,
              style: const TextStyle(
                color: AppTheme.secondaryTextColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.color});

  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          status,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DocumentDownloadRow extends StatelessWidget {
  const _DocumentDownloadRow({required this.name, required this.onTap});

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
