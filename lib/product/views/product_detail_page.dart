import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/service_item.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/payments/payment_gateway_config.dart';
import 'package:doorsy/payments/payment_flow_coordinator.dart';
import 'package:doorsy/product/views/applicant_details_page.dart';
import 'package:doorsy/shared/adaptive_page_route.dart';
import 'package:doorsy/shared/tablet_width_page.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, this.productId});

  final String? productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  static const List<String> _steps = [
    'Tap Book Service',
    'Fill the details',
    'Pay for the service (if needed)',
    'Booking request submitted',
  ];

  Future<Map<String, dynamic>>? _productFuture;
  ServiceItem? _service;
  String? _productId;
  dynamic _productAmount;
  dynamic _productRange;
  List<String> _requiredDocuments = const [];
  List<String> _otherRequirements = const [];
  bool _isTimeSlotEnabled = true;
  _PendingOrderPayload? _pendingPaidOrder;
  bool _isLaunchingCheckout = false;
  final ValueNotifier<bool> _paymentFlowLoading = ValueNotifier<bool>(false);
  late final PaymentFlowCoordinator<_PendingOrderPayload>
  _paymentFlowCoordinator;

  @override
  void initState() {
    super.initState();
    _paymentFlowCoordinator = PaymentFlowCoordinator<_PendingOrderPayload>(
      paymentFlowLoading: _paymentFlowLoading,
      pendingGetter: () => _pendingPaidOrder,
      pendingSetter: (pending) => _pendingPaidOrder = pending,
      gatewayOrderIdResolver: (pending) => pending.gatewayOrderId,
      onPaymentConfirmed: (pending, transactionId) async {
        await _markPaidOrder(
          orderId: pending.appOrderId,
          fee: pending.fee,
          transactionId: transactionId,
        );

        if (!mounted) {
          return;
        }

        context.read<HomeViewModel>().requestOrdersRefresh();
      },
      showStatusDialog:
          ({required title, required message, required isSuccess}) =>
              _showPaymentStatusDialog(
                title: title,
                message: message,
                isSuccess: isSuccess,
              ),
      startFailureLogLabel: 'Paid checkout failed',
      razorpayVerificationFailureLogLabel: 'Razorpay verification failed',
      externalWalletLogLabel: 'Razorpay external wallet selected',
      successTitle: 'Booking Successful',
      successMessage: 'Your booking has been created successfully.',
      paymentFailedFallbackMessage: 'Something went wrong.Try after sometime.',
    );
    _paymentFlowCoordinator.configureCallbacks();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final routeArguments = ModalRoute.of(context)?.settings.arguments;
    final service = routeArguments is ServiceItem
        ? routeArguments
        : _serviceFromProductId(widget.productId ?? routeArguments?.toString());
    if (_productId == service.productId) {
      return;
    }

    _service = service;
    _productId = service.productId;
    _productAmount = null;
    _productRange = null;
    _requiredDocuments = const [];
    _otherRequirements = const [];
    _isTimeSlotEnabled = true;
    _productFuture = _fetchProductDetails(service.productId);
  }

  ServiceItem _serviceFromProductId(String? productId) {
    final normalizedProductId = productId?.trim() ?? '';
    return ServiceItem(
      productId: normalizedProductId,
      title: 'Service',
      description: 'Book this service online.',
      icon: FontAwesomeIcons.penRuler,
      colors: const [AppTheme.seedColor, AppTheme.splashLight],
    );
  }

  Future<Map<String, dynamic>> _fetchProductDetails(String productId) async {
    try {
      final response = await Supabase.instance.client
          .from('products')
          .select(
            'product_id, product_name, product_name_hindi, product_description, amount, mrp, range, documents, criteria, is_time_slot, tutorial_url',
          )
          .eq('is_available', true)
          .eq('product_id', productId)
          .single();

      final product = Map<String, dynamic>.from(response);
      final productName = (product['product_name'] ?? '').toString().trim();
      final productNameHindi = (product['product_name_hindi'] ?? '')
          .toString()
          .trim();
      if (_service == null || _service!.title == 'Service') {
        _service = ServiceItem(
          productId: productId,
          title: productName.isEmpty ? 'Service' : productName,
          description: productNameHindi.isEmpty
              ? 'Book this service online.'
              : productNameHindi,
          icon: _service?.icon ?? FontAwesomeIcons.penRuler,
          colors:
              _service?.colors ??
              const [AppTheme.seedColor, AppTheme.splashLight],
        );
      }
      _productAmount = product['amount'];
      _productRange = product['range'];
      _requiredDocuments = _parseDocuments(product['documents']);
      _otherRequirements = _parseDocuments(product['criteria']);
      _isTimeSlotEnabled = _parseBool(
        product['is_time_slot'],
        defaultValue: true,
      );
      return product;
    } catch (error) {
      AppLogger.log('Product details fetch failed: $error');
      rethrow;
    }
  }

  String? _formatRange(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) {
      return null;
    }

    final normalized = text.replaceAll(' ', '');
    if (normalized.startsWith('₹') ||
        normalized.toLowerCase().startsWith('rs')) {
      return text;
    }

    return '\u20b9$text';
  }

  bool _hasRange(dynamic value) => _formatRange(value) != null;

  Future<String> _createAppOrder({
    required String userId,
    required ServiceItem service,
    required String applicantName,
    required String phone,
    required bool isMine,
    required String? supportPhone,
    required num fee,
    required DateTime? timeSlot,
    String? transactionId,
  }) async {
    try {
      final payload = <String, dynamic>{
        'user_id': userId,
        'agent_id': isMine ? null : userId,
        'product_id': service.productId,
        'product_name': service.title,
        'applicant_name': applicantName,
        'phone': phone,
        'is_others': !isMine,
        'support_phone': isMine ? null : supportPhone,
        'fee': fee,
      };
      if (timeSlot != null) {
        payload['time_slot'] = timeSlot.toIso8601String();
      }
      if (transactionId != null && transactionId.trim().isNotEmpty) {
        payload['transaction_id'] = transactionId;
      }

      final response = await Supabase.instance.client
          .from('orders')
          .insert(payload)
          .select('order_id')
          .single();

      return (response['order_id'] ?? '').toString();
    } catch (e) {
      AppLogger.log('$e');
      rethrow;
    }
  }

  Future<void> _markPaidOrder({
    required String orderId,
    required num fee,
    required String transactionId,
  }) async {
    await Supabase.instance.client
        .from('orders')
        .update({'fee': fee, 'transaction_id': transactionId})
        .eq('order_id', orderId);
  }

  Future<void> _linkVaultDocumentsToOrder({
    required String orderId,
    required List<Object?> selectedDocumentIds,
  }) async {
    if (orderId.isEmpty || selectedDocumentIds.isEmpty) {
      return;
    }

    final rows = selectedDocumentIds
        .where((documentId) => documentId != null)
        .map(
          (documentId) => {
            'order_id': orderId,
            'vault_document_id': documentId,
          },
        )
        .toList(growable: false);

    if (rows.isEmpty) {
      return;
    }

    await Supabase.instance.client.from('documents').insert(rows);
  }

  List<String> _parseDocuments(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        return const [];
      }

      final normalized = trimmed
          .replaceAll('[', '')
          .replaceAll(']', '')
          .split(',')
          .map((item) => item.replaceAll('"', '').replaceAll('\'', '').trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
      return normalized;
    }

    return const [];
  }

  bool _parseBool(dynamic value, {required bool defaultValue}) {
    if (value is bool) {
      return value;
    }

    final normalized = value?.toString().trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return defaultValue;
    }

    if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
      return true;
    }

    if (normalized == 'false' || normalized == '0' || normalized == 'no') {
      return false;
    }

    return defaultValue;
  }

  String _formatAmount(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) {
      return '--';
    }

    final number = num.tryParse(text);
    if (number == null) {
      return text;
    }

    if (number <= 0) {
      return 'Free';
    }

    if (number == number.roundToDouble()) {
      return '\u20b9${number.toInt()}';
    }

    return '\u20b9${number.toStringAsFixed(2)}';
  }

  bool _isFreeProduct(dynamic value) {
    final amount = num.tryParse(value?.toString().trim() ?? '');
    if (amount == null) {
      return false;
    }
    return amount <= 0;
  }

  bool _shouldUseDirectOrderFlow({
    required dynamic amount,
    required dynamic range,
  }) {
    return _hasRange(range) ||
        _isFreeProduct(amount) ||
        !PaymentGatewayConfig.hasConfiguredGateway;
  }

  num _effectiveFee({required dynamic amount, required dynamic range}) {
    if (_hasRange(range)) {
      return 0;
    }
    return _parsedFee(amount);
  }

  num _parsedFee(dynamic value) {
    return num.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  num? _parsedAmountOrNull(dynamic value) {
    return num.tryParse(value?.toString().trim() ?? '');
  }

  int? _discountPercent({
    required dynamic mrpValue,
    required dynamic amountValue,
  }) {
    final mrp = _parsedAmountOrNull(mrpValue);
    final amount = _parsedAmountOrNull(amountValue);
    if (mrp == null || amount == null || mrp <= 0 || mrp <= amount) {
      return null;
    }

    return (((mrp - amount) / mrp) * 100).round();
  }

  String _formatApplicantName(String value) {
    return value
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) {
          final lower = part.toLowerCase();
          return '${lower[0].toUpperCase()}${lower.substring(1)}';
        })
        .join(' ');
  }

  bool _isValidTenDigitPhone(String value) {
    return RegExp(r'^\d{10}$').hasMatch(value.trim());
  }

  Future<void> _openTermsUrl() async {
    final uri = Uri.tryParse(AppConstants.termsUrl);
    if (uri == null) {
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openWhatsAppBooking() async {
    final uri = Uri.tryParse(AppConstants.supportWhatsAppUrl);
    if (uri == null) {
      return;
    }

    final didLaunch = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!didLaunch && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open WhatsApp right now.')),
      );
    }
  }

  Future<void> _openTutorialUrl(String tutorialUrl) async {
    final uri = Uri.tryParse(tutorialUrl.trim());
    if (uri == null || !uri.hasScheme) {
      return;
    }

    final didLaunch = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!didLaunch && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open tutorial right now.')),
      );
    }
  }

  Future<void> _showPaymentStatusDialog({
    required String title,
    required String message,
    required bool isSuccess,
  }) async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: !isSuccess,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isSuccess
                          ? const [Color(0xFF239D55), Color(0xFF53C87B)]
                          : const [Color(0xFFD24B4B), Color(0xFFE88888)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(
                    isSuccess ? Icons.check_rounded : Icons.close_rounded,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      if (isSuccess) {
                        context.read<HomeViewModel>().updateCurrentIndex(
                          HomeViewModel.ordersTabIndex,
                        );
                        Navigator.of(
                          context,
                          rootNavigator: true,
                        ).popUntil((route) => route.isFirst);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      isSuccess ? 'Go to Bookings' : 'Close',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startPaidCheckout({
    required String orderId,
    required String userId,
    required ServiceItem service,
    required String applicantName,
    required String phone,
    required bool isMine,
    required String? supportPhone,
    required num payableAmount,
    required List<Object?> selectedDocumentIds,
  }) async {
    if (mounted) {
      setState(() {
        _isLaunchingCheckout = true;
      });
    }

    try {
      await _paymentFlowCoordinator.startCheckout(
        userId: userId,
        applicantName: applicantName,
        phone: phone,
        payableAmount: payableAmount,
        customerEmail: Supabase.instance.client.auth.currentUser?.email,
        appOrderId: orderId,
        createPendingPayment: (gatewayOrderId) {
          return _PendingOrderPayload(
            appOrderId: orderId,
            fee: payableAmount,
            gatewayOrderId: gatewayOrderId,
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLaunchingCheckout = false;
        });
      }
    }
  }

  void _openApplicantDetails(
    BuildContext context,
    ServiceItem service, {
    required bool isFreeProduct,
    required List<String> requiredDocuments,
    required List<String> otherRequirements,
    required bool isTimeSlotEnabled,
  }) {
    final homeViewModel = context.read<HomeViewModel>();

    final rangeText = _formatRange(_productRange);
    final displayChargeText = rangeText ?? _formatAmount(_productAmount);
    final displayFee = _effectiveFee(
      amount: _productAmount,
      range: _productRange,
    );

    Navigator.of(context).push(
      adaptivePageRoute<void>(
        builder: (_) => TabletWidthPage(
          child: ApplicantDetailsScreen(
            service: service,
            isFreeProduct: isFreeProduct,
            totalChargeText: displayChargeText,
            totalChargeValue: displayFee,
            requiredDocuments: requiredDocuments,
            otherRequirements: otherRequirements,
            isTimeSlotEnabled: isTimeSlotEnabled,
            formatApplicantName: _formatApplicantName,
            isValidTenDigitPhone: _isValidTenDigitPhone,
            openTermsUrl: _openTermsUrl,
            paymentFlowLoading: _paymentFlowLoading,
            createFreeOrder:
                ({
                  required userId,
                  required applicantName,
                  required phone,
                  required isMine,
                  required supportPhone,
                  required selectedDocumentIds,
                  required timeSlot,
                }) async {
                  final orderId = await _createAppOrder(
                    userId: userId,
                    service: service,
                    applicantName: applicantName,
                    phone: phone,
                    isMine: isMine,
                    supportPhone: supportPhone,
                    fee: displayFee,
                    timeSlot: timeSlot,
                  );

                  await _linkVaultDocumentsToOrder(
                    orderId: orderId,
                    selectedDocumentIds: selectedDocumentIds,
                  );

                  if (!mounted) {
                    return;
                  }
                  homeViewModel.requestOrdersRefresh();
                },
            createPaidOrder:
                ({
                  required userId,
                  required applicantName,
                  required phone,
                  required isMine,
                  required supportPhone,
                  required selectedDocumentIds,
                  required timeSlot,
                }) async {
                  final orderId = await _createAppOrder(
                    userId: userId,
                    service: service,
                    applicantName: applicantName,
                    phone: phone,
                    isMine: isMine,
                    supportPhone: supportPhone,
                    fee: _parsedFee(_productAmount),
                    timeSlot: timeSlot,
                  );

                  await _linkVaultDocumentsToOrder(
                    orderId: orderId,
                    selectedDocumentIds: selectedDocumentIds,
                  );

                  return orderId;
                },
            startPaidCheckout:
                ({
                  required orderId,
                  required userId,
                  required applicantName,
                  required phone,
                  required isMine,
                  required supportPhone,
                  required payableAmount,
                  required selectedDocumentIds,
                }) {
                  return _startPaidCheckout(
                    orderId: orderId,
                    userId: userId,
                    service: service,
                    applicantName: applicantName,
                    phone: phone,
                    isMine: isMine,
                    supportPhone: supportPhone,
                    payableAmount: payableAmount,
                    selectedDocumentIds: selectedDocumentIds,
                  );
                },
            onPaymentSkipped: () {
              _showPaymentStatusDialog(
                title: 'Booking Successful',
                message: 'Your booking has been created successfully.',
                isSuccess: true,
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service =
        _service ??
        _serviceFromProductId(
          widget.productId ??
              ModalRoute.of(context)?.settings.arguments?.toString(),
        );

    return Scaffold(
      backgroundColor: const Color(0xFFF4FAFC),
      appBar: AppBar(title: const Text('Service Details')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 54,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLaunchingCheckout
                    ? null
                    : () => _openApplicantDetails(
                        context,
                        service,
                        isFreeProduct: _shouldUseDirectOrderFlow(
                          amount: _productAmount,
                          range: _productRange,
                        ),
                        requiredDocuments: _requiredDocuments,
                        otherRequirements: _otherRequirements,
                        isTimeSlotEnabled: _isTimeSlotEnabled,
                      ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.seedColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  'Book Service',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openWhatsAppBooking,
                icon: const FaIcon(
                  FontAwesomeIcons.whatsapp,
                  size: 20,
                  color: Colors.black,
                ),
                label: const Text(
                  'Need help? Connect on whatsapp',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  // backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _productFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError || !snapshot.hasData) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Unable to load product details right now.',
                      style: TextStyle(
                        color: AppTheme.secondaryTextColor,
                        fontSize: 15,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final product = snapshot.data!;
              final description = (product['product_description'] ?? '')
                  .toString()
                  .trim();
              final tutorialUrl = (product['tutorial_url'] ?? '')
                  .toString()
                  .trim();
              final hasTutorialUrl =
                  tutorialUrl.isNotEmpty &&
                  Uri.tryParse(tutorialUrl)?.hasScheme == true;
              final documents = _parseDocuments(product['documents']);
              final criteria = _parseDocuments(product['criteria']);
              final rangeText = _formatRange(product['range']);
              final hasRange = rangeText != null;
              final amountText = _formatAmount(product['amount']);
              final mrp = _formatAmount(product['mrp']);
              final isFree = !hasRange && amountText == 'Free';
              final hasDiscount =
                  !hasRange &&
                  amountText != 'Free' &&
                  mrp != 'Free' &&
                  mrp != '--' &&
                  mrp != amountText;
              final discountPercent = _discountPercent(
                mrpValue: product['mrp'],
                amountValue: product['amount'],
              );
              const sectionSpacing = 18.0;
              const headingSpacing = 8.0;
              const cardPadding = 16.0;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          colors: service.colors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            service.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            service.description,
                            style: const TextStyle(
                              color: Color(0xFFE8F7FC),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: sectionSpacing),
                    const Text(
                      'Description',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: headingSpacing),
                    Text(
                      description.isEmpty
                          ? 'No product description available.'
                          : description,
                      style: const TextStyle(
                        color: AppTheme.secondaryTextColor,
                        fontSize: 15,
                        height: 1.6,
                      ),
                    ),
                    if (hasTutorialUrl) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () => _openTutorialUrl(tutorialUrl),
                        icon: const Icon(
                          Icons.play_circle_outline_rounded,
                          color: Colors.white,
                        ),
                        label: const Text(
                          'Watch Tutorial',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.seedColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: sectionSpacing),
                    if (isFree)
                      const Text(
                        'Free',
                        style: TextStyle(
                          color: Color(0xFF239D55),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 10,
                            runSpacing: 6,
                            children: [
                              Text(
                                hasRange ? 'Price Range:' : 'Total Fee:',
                                style: const TextStyle(
                                  color: AppTheme.primaryTextColor,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (!hasRange && hasDiscount)
                                Text(
                                  mrp,
                                  style: const TextStyle(
                                    color: AppTheme.secondaryTextColor,
                                    fontSize: 14,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              Text(
                                hasRange ? rangeText! : amountText,
                                style: const TextStyle(
                                  color: AppTheme.primaryTextColor,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (!hasRange &&
                                  hasDiscount &&
                                  discountPercent != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE6F7EC),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Save $discountPercent%',
                                    style: const TextStyle(
                                      color: Color(0xFF239D55),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Inclusive of Application fee and Service fee.',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: sectionSpacing),
                    const Text(
                      'Documents',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: headingSpacing),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(cardPadding),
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
                      child: documents.isEmpty
                          ? const Text(
                              'No documents listed.',
                              style: TextStyle(
                                color: AppTheme.secondaryTextColor,
                                fontSize: 15,
                              ),
                            )
                          : Column(
                              children: List.generate(
                                documents.length,
                                (index) => _DocumentTile(
                                  title: documents[index],
                                  isLast: index == documents.length - 1,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: sectionSpacing),
                    const Text(
                      'Other details',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: headingSpacing),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(cardPadding),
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
                      child: criteria.isEmpty
                          ? const Text(
                              'No criteria listed.',
                              style: TextStyle(
                                color: AppTheme.secondaryTextColor,
                                fontSize: 15,
                              ),
                            )
                          : Column(
                              children: List.generate(
                                criteria.length,
                                (index) => _DocumentTile(
                                  title: criteria[index],
                                  icon: FontAwesomeIcons.circleInfo,
                                  isLast: index == criteria.length - 1,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: sectionSpacing),
                    const Text(
                      'Process Steps',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(cardPadding),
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
                          _steps.length,
                          (index) => _StepTile(
                            title: _steps[index],
                            stepNumber: index + 1,
                            isLast: index == _steps.length - 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (_isLaunchingCheckout)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xAAFFFFFF),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                          color: AppTheme.cardShadowColor,
                          blurRadius: 18,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.8,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.seedColor,
                            ),
                          ),
                        ),
                        SizedBox(height: 14),
                        Text(
                          'Opening payment...',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Please wait while we prepare your payment page.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 13,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _paymentFlowCoordinator.clearCallbacks();
    _paymentFlowLoading.dispose();
    super.dispose();
  }
}

class _PendingOrderPayload {
  const _PendingOrderPayload({
    required this.appOrderId,
    required this.fee,
    required this.gatewayOrderId,
  });

  final String appOrderId;
  final num fee;
  final String gatewayOrderId;
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.title,
    this.icon = FontAwesomeIcons.fileLines,
    this.isLast = false,
  });

  final String title;
  final FaIconData icon;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE3EEF3))),
      ),
      child: Row(
        children: [
          FaIcon(icon, color: AppTheme.seedColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.title,
    required this.stepNumber,
    required this.isLast,
  });

  final String title;
  final int stepNumber;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppTheme.seedColor, AppTheme.splashLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$stepNumber',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    color: const Color(0xFFDCEBF1),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 16),
              child: Text(
                title,
                style: const TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
