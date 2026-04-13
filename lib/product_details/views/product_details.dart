import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/service_item.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/payments/payment_gateway_config.dart';
import 'package:doorsy/payments/services/cashfree_payment_service.dart';
import 'package:doorsy/payments/services/razorpay_payment_service.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  static const String _hardcodedTransactionId = 'TXN_5001';
  static const List<String> _steps = [
    'Click on Apply',
    'Fill the details',
    'Pay for the service',
    'Application completed',
  ];

  Future<Map<String, dynamic>>? _productFuture;
  String? _productId;
  dynamic _productAmount;
  bool _isPayLater = false;
  List<String> _requiredDocuments = const [];
  _PendingOrderPayload? _pendingPaidOrder;
  bool _isLaunchingCheckout = false;
  final ValueNotifier<bool> _paymentFlowLoading = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    CashfreePaymentService.gateway.setCallback(_verifyPayment, _onPaymentError);
    RazorpayPaymentService.gateway.on(
      Razorpay.EVENT_PAYMENT_SUCCESS,
      _onRazorpayPaymentSuccess,
    );
    RazorpayPaymentService.gateway.on(
      Razorpay.EVENT_PAYMENT_ERROR,
      _onRazorpayPaymentError,
    );
    RazorpayPaymentService.gateway.on(
      Razorpay.EVENT_EXTERNAL_WALLET,
      _onRazorpayExternalWallet,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final service = ModalRoute.of(context)!.settings.arguments as ServiceItem;
    if (_productId == service.productId) {
      return;
    }

    _productId = service.productId;
    _productAmount = null;
    _isPayLater = false;
    _requiredDocuments = const [];
    _productFuture = _fetchProductDetails(service.productId);
  }

  Future<Map<String, dynamic>> _fetchProductDetails(String productId) async {
    try {
      final response = await Supabase.instance.client
          .from('products')
          .select(
            'product_id, product_name, product_name_hindi, product_description, amount, documents, criteria, pay_later',
          )
          .eq('is_available', true)
          .eq('product_id', productId)
          .single();

      final product = Map<String, dynamic>.from(response);
      _productAmount = product['amount'];
      _isPayLater = product['pay_later'] == true;
      _requiredDocuments = _parseDocuments(product['documents']);
      return product;
    } catch (error) {
      AppLogger.log('Product details fetch failed: $error');
      rethrow;
    }
  }

  Future<String> _createAppOrder({
    required String userId,
    required ServiceItem service,
    required String applicantName,
    required String phone,
    required bool isMine,
    required String? supportPhone,
    required num fee,
    String? transactionId,
  }) async {
    try {
      final response = await Supabase.instance.client
          .from('orders')
          .insert({
            'user_id': userId,
            'agent_id': isMine ? null : userId,
            'product_id': service.productId,
            'product_name': service.title,
            'applicant_name': applicantName,
            'phone': phone,
            'is_others': !isMine,
            'support_phone': isMine ? null : supportPhone,
            'fee': fee,
            'transaction_id': transactionId ?? _hardcodedTransactionId,
          })
          .select('order_id')
          .single();

      return (response['order_id'] ?? '').toString();
    } catch (e) {
      debugPrint('$e');
      rethrow;
    }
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
      return value.map((item) => item.toString()).where((item) => item.isNotEmpty).toList(growable: false);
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
      return 'Rs. ${number.toInt()}';
    }

    return 'Rs. ${number.toStringAsFixed(2)}';
  }

  bool _isFreeProduct(dynamic value) {
    final amount = num.tryParse(value?.toString().trim() ?? '');
    if (amount == null) {
      return false;
    }
    return amount <= 0;
  }

  bool _shouldUseDirectOrderFlow(dynamic value) {
    return _isFreeProduct(value) ||
        _isPayLater ||
        !PaymentGatewayConfig.hasConfiguredGateway;
  }

  num _parsedFee(dynamic value) {
    return num.tryParse(value?.toString().trim() ?? '') ?? 0;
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
                      isSuccess ? 'Go to Orders' : 'Close',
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

  Future<void> _verifyPayment(String orderId) async {
    final pendingOrder = _pendingPaidOrder;
    if (pendingOrder == null) {
      return;
    }

    try {
      final orderStatus = await CashfreePaymentService.verifyOrder(
        pendingOrder.orderId,
      );
      if (orderStatus.toLowerCase()!='paid') {
        if (!mounted) {
          return;
        }
        await _showPaymentStatusDialog(
          title: 'Payment Pending',
          message: 'Your payment is not confirmed yet. Please wait a moment and try again.',
          isSuccess: false,
        );
        return;
      }
      if (orderStatus.toLowerCase()=='paid') {
        final createdOrderId = await _createAppOrder(
          userId: pendingOrder.userId,
          service: pendingOrder.service,
          applicantName: pendingOrder.applicantName,
          phone: pendingOrder.phone,
          isMine: pendingOrder.isMine,
        supportPhone: pendingOrder.supportPhone,
        fee: pendingOrder.fee,
          transactionId: pendingOrder.orderId,
        );

        await _linkVaultDocumentsToOrder(
          orderId: createdOrderId,
          selectedDocumentIds: pendingOrder.selectedDocumentIds,
        );

        if (!mounted) {
          return;
        }

        context.read<HomeViewModel>().requestOrdersRefresh();
        _pendingPaidOrder = null;
        await _showPaymentStatusDialog(
          title: 'Application Successful',
          message: 'Your order has been created successfully.',
          isSuccess: true,
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      await _showPaymentStatusDialog(
        title: 'Verification Failed',
        message: 'Unable to verify payment right now. Please try again.',
        isSuccess: false,
      );
    } finally {
      _paymentFlowLoading.value = false;
    }
  }

  Future<void> _onPaymentError(CFErrorResponse error, String orderId) async {
    if (!mounted) {
      return;
    }

    _pendingPaidOrder = null;
    await _showPaymentStatusDialog(
      title: 'Payment Failed',
      message: 'Something went wrong.Try after sometime.',
      isSuccess: false,
    );
    _paymentFlowLoading.value = false;
  }

  Future<void> _onRazorpayPaymentSuccess(
    PaymentSuccessResponse response,
  ) async {
    final pendingOrder = _pendingPaidOrder;
    if (pendingOrder == null) {
      return;
    }

    try {
      final orderStatus = await RazorpayPaymentService.verifyOrder(
        orderId: pendingOrder.orderId,
        paymentId: response.paymentId ?? '',
        signature: response.signature ?? '',
      );

      if (orderStatus.toLowerCase() != 'paid') {
        if (!mounted) {
          return;
        }
        await _showPaymentStatusDialog(
          title: 'Payment Pending',
          message:
              'Your payment is not confirmed yet. Please wait a moment and try again.',
          isSuccess: false,
        );
        return;
      }

      final createdOrderId = await _createAppOrder(
        userId: pendingOrder.userId,
        service: pendingOrder.service,
        applicantName: pendingOrder.applicantName,
        phone: pendingOrder.phone,
        isMine: pendingOrder.isMine,
        supportPhone: pendingOrder.supportPhone,
        fee: pendingOrder.fee,
        transactionId: response.paymentId ?? pendingOrder.orderId,
      );

      await _linkVaultDocumentsToOrder(
        orderId: createdOrderId,
        selectedDocumentIds: pendingOrder.selectedDocumentIds,
      );

      if (!mounted) {
        return;
      }

      context.read<HomeViewModel>().requestOrdersRefresh();
      _pendingPaidOrder = null;
      await _showPaymentStatusDialog(
        title: 'Application Successful',
        message: 'Your order has been created successfully.',
        isSuccess: true,
      );
    } catch (error) {
      print(error);
      if (!mounted) {
        return;
      }
      await _showPaymentStatusDialog(
        title: 'Verification Failed',
        message: 'Unable to verify payment right now. Please try again.',
        isSuccess: false,
      );
    } finally {
      _paymentFlowLoading.value = false;
    }
  }

  Future<void> _onRazorpayPaymentError(
    PaymentFailureResponse response,
  ) async {
    print(response.message);
    if (!mounted) {
      return;
    }

    _pendingPaidOrder = null;
    await _showPaymentStatusDialog(
      title: 'Payment Failed',
      message: 'Something went wrong.Try after sometime.',
      isSuccess: false,
    );
    _paymentFlowLoading.value = false;
  }

  Future<void> _onRazorpayExternalWallet(
    ExternalWalletResponse response,
  ) async {
    print(response.walletName);
    if (!mounted) {
      return;
    }

    await _showPaymentStatusDialog(
      title: 'Payment Pending',
      message:
          'Please complete the payment in your selected wallet and check again.',
      isSuccess: false,
    );
    _paymentFlowLoading.value = false;
  }

  Future<void> _startPaidCheckout({
    required String userId,
    required ServiceItem service,
    required String applicantName,
    required String phone,
    required bool isMine,
    required String? supportPhone,
    required List<Object?> selectedDocumentIds,
  }) async {
    if (mounted) {
      setState(() {
        _isLaunchingCheckout = true;
      });
    }
    _paymentFlowLoading.value = true;

    try {
      final amountText = (_productAmount ?? '').toString().trim();

      if (PaymentGatewayConfig.isRazorpay) {
        final paymentSession = await RazorpayPaymentService.createOrderSession(
          customerId: userId,
          customerName: applicantName,
          customerPhone: phone,
          amount: amountText,
        );

        _pendingPaidOrder = _PendingOrderPayload(
          userId: userId,
          service: service,
          applicantName: applicantName,
          phone: phone,
          isMine: isMine,
          supportPhone: supportPhone,
          fee: _parsedFee(_productAmount),
          orderId: paymentSession.orderId,
          selectedDocumentIds: selectedDocumentIds,
        );

        await RazorpayPaymentService.openCheckout(
          session: paymentSession,
          customerName: applicantName,
          customerPhone: phone,
          customerEmail: Supabase.instance.client.auth.currentUser?.email,
        );
      } else {
        final paymentSession = await CashfreePaymentService.createOrderSession(
          customerId: userId,
          customerName: applicantName,
          customerPhone: phone,
          amount: amountText,
        );

        _pendingPaidOrder = _PendingOrderPayload(
          userId: userId,
          service: service,
          applicantName: applicantName,
          phone: phone,
          isMine: isMine,
          supportPhone: supportPhone,
          fee: _parsedFee(_productAmount),
          orderId: paymentSession.orderId,
          selectedDocumentIds: selectedDocumentIds,
        );

        await CashfreePaymentService.openCheckout(paymentSession);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLaunchingCheckout = false;
        });
      }
    }
  }

  void _showApplyDialog(
    BuildContext context,
    ServiceItem service, {
    required bool isFreeProduct,
    required List<String> requiredDocuments,
  }) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in to continue.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ApplicantDetailsScreen(
          service: service,
          isFreeProduct: isFreeProduct,
          requiredDocuments: requiredDocuments,
          formatApplicantName: _formatApplicantName,
          isValidTenDigitPhone: _isValidTenDigitPhone,
          openTermsUrl: _openTermsUrl,
          paymentFlowLoading: _paymentFlowLoading,
          createFreeOrder: ({
            required String userId,
            required String applicantName,
            required String phone,
            required bool isMine,
            required String? supportPhone,
            required List<Object?> selectedDocumentIds,
          }) async {
            final orderId = await _createAppOrder(
              userId: userId,
              service: service,
              applicantName: applicantName,
              phone: phone,
              isMine: isMine,
              supportPhone: supportPhone,
              fee: 0,
            );
            await _linkVaultDocumentsToOrder(
              orderId: orderId,
              selectedDocumentIds: selectedDocumentIds,
            );
          },
          startPaidCheckout: ({
            required String userId,
            required String applicantName,
            required String phone,
            required bool isMine,
            required String? supportPhone,
            required List<Object?> selectedDocumentIds,
          }) async {
            await _startPaidCheckout(
              userId: userId,
              service: service,
              applicantName: applicantName,
              phone: phone,
              isMine: isMine,
              supportPhone: supportPhone,
              selectedDocumentIds: selectedDocumentIds,
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ModalRoute.of(context)!.settings.arguments as ServiceItem;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: _isLaunchingCheckout
                ? null
                : () => _showApplyDialog(
                      context,
                      service,
                      isFreeProduct: _shouldUseDirectOrderFlow(_productAmount),
                      requiredDocuments: _requiredDocuments,
                    ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.seedColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Text(
              'Apply',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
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
              final documents = _parseDocuments(product['documents']);
              final criteria = _parseDocuments(product['criteria']);
              final amount = _formatAmount(product['amount']);
              final isFree = amount == 'Free';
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
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 18,
                      ),
                      children: [
                        const TextSpan(
                          text: 'Fee: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: amount,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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
                              icon: Icons.info_outline_rounded,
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
    CashfreePaymentService.gateway.setCallback((orderId) {}, (error, failedOrderId) {});
    RazorpayPaymentService.gateway.clear();
    _paymentFlowLoading.dispose();
    super.dispose();
  }
}

class _PendingOrderPayload {
  const _PendingOrderPayload({
    required this.userId,
    required this.service,
    required this.applicantName,
    required this.phone,
    required this.isMine,
    required this.supportPhone,
    required this.fee,
    required this.orderId,
    required this.selectedDocumentIds,
  });

  final String userId;
  final ServiceItem service;
  final String applicantName;
  final String phone;
  final bool isMine;
  final String? supportPhone;
  final num fee;
  final String orderId;
  final List<Object?> selectedDocumentIds;
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.title,
    this.icon = Icons.description_outlined,
    this.isLast = false,
  });

  final String title;
  final IconData icon;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(
                  color: Color(0xFFE3EEF3),
                ),
              ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppTheme.seedColor,
            size: 22,
          ),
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

class _ApplicantDetailsScreen extends StatefulWidget {
  const _ApplicantDetailsScreen({
    required this.service,
    required this.isFreeProduct,
    required this.requiredDocuments,
    required this.formatApplicantName,
    required this.isValidTenDigitPhone,
    required this.openTermsUrl,
    required this.paymentFlowLoading,
    required this.createFreeOrder,
    required this.startPaidCheckout,
  });

  final ServiceItem service;
  final bool isFreeProduct;
  final List<String> requiredDocuments;
  final String Function(String value) formatApplicantName;
  final bool Function(String value) isValidTenDigitPhone;
  final Future<void> Function() openTermsUrl;
  final ValueNotifier<bool> paymentFlowLoading;
  final Future<void> Function({
    required String userId,
    required String applicantName,
    required String phone,
    required bool isMine,
    required String? supportPhone,
    required List<Object?> selectedDocumentIds,
  }) createFreeOrder;
  final Future<void> Function({
    required String userId,
    required String applicantName,
    required String phone,
    required bool isMine,
    required String? supportPhone,
    required List<Object?> selectedDocumentIds,
  }) startPaidCheckout;

  @override
  State<_ApplicantDetailsScreen> createState() => _ApplicantDetailsScreenState();
}

class _ApplicantDetailsScreenState extends State<_ApplicantDetailsScreen> {
  static const String _documentsBucket = 'documents';
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocusNode = FocusNode();
  bool _isLoading = false;
  bool _isApplied = false;
  String? _errorMessage;
  String _phoneNumber = '';
  String _supportPhoneNumber = '';
  bool _isMine = true;
  bool _hasAgreedToShareDocuments = false;
  Map<String, Map<String, dynamic>> _selectedDocumentsByRequirement = const {};

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  void _formatNameField() {
    final formattedValue = widget.formatApplicantName(_nameController.text);
    if (formattedValue == _nameController.text) {
      return;
    }

    _nameController.value = TextEditingValue(
      text: formattedValue,
      selection: TextSelection.collapsed(offset: formattedValue.length),
    );
  }

  List<Object?> get _selectedDocumentIds => _selectedDocumentsByRequirement.values
      .map((item) => item['id'])
      .where((id) => id != null)
      .toSet()
      .toList(growable: false);

  Future<PlatformFile?> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        withData: true,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );

      if (result == null || result.files.isEmpty) {
        return null;
      }

      return result.files.single;
    } on MissingPluginException catch (error) {
      AppLogger.log('Apply file picker missing plugin: $error');

      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );

        if (result == null || result.files.isEmpty) {
          return null;
        }

        return result.files.single;
      } on MissingPluginException catch (fallbackError) {
        AppLogger.log(
          'Apply fallback file picker missing plugin: $fallbackError',
        );
        if (!mounted) {
          return null;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'File picker is not available yet. Please fully restart the app.',
            ),
          ),
        );
        return null;
      }
    } catch (error) {
      AppLogger.log('Apply file pick failed: $error');
      return null;
    }
  }

  Future<Uint8List> _readFileBytes(PlatformFile file) async {
    if (file.bytes != null) {
      return file.bytes!;
    }

    final filePath = file.path;
    if (filePath == null || filePath.isEmpty) {
      throw const FileSystemException('Unable to read the selected file.');
    }

    return File(filePath).readAsBytes();
  }

  String _buildStoragePath(String userId, String fileName) {
    final sanitizedFileName =
        fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return '$userId/vault/${DateTime.now().millisecondsSinceEpoch}_$sanitizedFileName';
  }

  String _contentTypeForFileName(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    switch (extension) {
      case 'pdf':
        return 'application/pdf';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _uploadDocumentForRequirement(String requirementName) async {
    if (_isLoading) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    final file = await _pickFile();
    if (file == null) {
      return;
    }

    setState(() {
      _errorMessage = null;
      _selectedDocumentsByRequirement = Map<String, Map<String, dynamic>>.from(
        _selectedDocumentsByRequirement,
      )..[requirementName] = {
          'id': null,
          'name': file.name,
          'value': '',
          'file': file,
        };
    });
  }

  Future<void> _uploadPendingDocuments(String userId) async {
    final updatedDocuments = Map<String, Map<String, dynamic>>.from(
      _selectedDocumentsByRequirement,
    );

    for (final entry in updatedDocuments.entries) {
      final requirementName = entry.key;
      final document = Map<String, dynamic>.from(entry.value);
      if (document['id'] != null) {
        continue;
      }

      final file = document['file'];
      if (file is! PlatformFile) {
        throw Exception('Missing file for $requirementName.');
      }

      try {
        final fileBytes = await _readFileBytes(file);
        final storagePath = _buildStoragePath(userId, file.name);

        await Supabase.instance.client.storage.from(_documentsBucket).uploadBinary(
              storagePath,
              fileBytes,
              fileOptions: FileOptions(
                contentType: _contentTypeForFileName(file.name),
              ),
            );

        final response = await Supabase.instance.client
            .from('vault')
            .insert({
              'user_id': userId,
              'name': file.name,
              'value': storagePath,
              'type': 'file',
            })
            .select('id, name, value')
            .single();

        updatedDocuments[requirementName] = {
          ...Map<String, dynamic>.from(response),
          'file': file,
        };
      } catch (error) {
        AppLogger.log(
          'Apply document upload failed for $requirementName: $error',
        );
        rethrow;
      }
    }

    _selectedDocumentsByRequirement = updatedDocuments;
  }

  InputDecoration _inputDecoration({
    required String labelText,
    required String hintText,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(
        color: Color(0xFFDCEBF1),
      ),
    );

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: true,
      fillColor: const Color(0xFFF6FBFD),
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(
          color: AppTheme.seedColor,
          width: 1.2,
        ),
      ),
      disabledBorder: border,
      border: border,
    );
  }

  Future<void> _handleSubmit() async {
    _formatNameField();
    final trimmedName = widget.formatApplicantName(_nameController.text);
    final trimmedPhone = _phoneNumber.trim();

    if (trimmedName.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter your name.';
      });
      return;
    }

    if (trimmedPhone.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter your phone number.';
      });
      return;
    }

    if (!widget.isValidTenDigitPhone(trimmedPhone)) {
      setState(() {
        _errorMessage = 'Phone number must be exactly 10 digits.';
      });
      return;
    }

    final trimmedSupportPhone = _supportPhoneNumber.trim();
    if (!_isMine && trimmedSupportPhone.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter the support number.';
      });
      return;
    }

    if (!_isMine && !widget.isValidTenDigitPhone(trimmedSupportPhone)) {
      setState(() {
        _errorMessage = 'Support number must be exactly 10 digits.';
      });
      return;
    }

    if (!_hasAgreedToShareDocuments) {
      setState(() {
        _errorMessage =
            'Please agree to share the documents for this service.';
      });
      return;
    }

    if (widget.requiredDocuments.isNotEmpty &&
        _selectedDocumentsByRequirement.length < widget.requiredDocuments.length) {
      setState(() {
        _errorMessage =
            'Please select one document from Secure Vault for each requirement.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) {
        throw Exception('User not signed in.');
      }

      await _uploadPendingDocuments(userId);

      if (widget.isFreeProduct) {
        await widget.createFreeOrder(
          userId: userId,
          applicantName: trimmedName,
          phone: trimmedPhone,
          isMine: _isMine,
          supportPhone: _isMine ? null : trimmedSupportPhone,
          selectedDocumentIds: _selectedDocumentIds,
        );

        if (!mounted) {
          return;
        }

        context.read<HomeViewModel>().requestOrdersRefresh();
        setState(() {
          _isApplied = true;
        });
        return;
      }

      await widget.startPaidCheckout(
        userId: userId,
        applicantName: trimmedName,
        phone: trimmedPhone,
        isMine: _isMine,
        supportPhone: _isMine ? null : trimmedSupportPhone,
        selectedDocumentIds: _selectedDocumentIds,
      );
    } on PostgrestException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Unable to create the order right now.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _goToOrders() {
    context.read<HomeViewModel>().updateCurrentIndex(
          HomeViewModel.ordersTabIndex,
        );
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
  }

  // Future<void> _openDocumentSelector(String requirementName) async {
  //   if (_isLoading) {
  //     return;
  //   }
  //
  //   FocusManager.instance.primaryFocus?.unfocus();
  //
  //   final initialDocument = _selectedDocumentsByRequirement[requirementName];
  //
  //   final selectedDocuments =
  //       await Navigator.of(context).push<List<Map<String, dynamic>>>(
  //     MaterialPageRoute(
  //       builder: (_) => DocumentsScreen(
  //         selectionMode: true,
  //         singleSelection: true,
  //         initialSelectedDocumentIds: initialDocument == null
  //             ? const []
  //             : [initialDocument['id']],
  //       ),
  //     ),
  //   );
  //
  //   if (!mounted || selectedDocuments == null) {
  //     return;
  //   }
  //
  //   setState(() {
  //     if (selectedDocuments.isEmpty) {
  //       _selectedDocumentsByRequirement =
  //           Map<String, Map<String, dynamic>>.from(
  //         _selectedDocumentsByRequirement,
  //       )..remove(requirementName);
  //     } else {
  //       _selectedDocumentsByRequirement =
  //           Map<String, Map<String, dynamic>>.from(
  //         _selectedDocumentsByRequirement,
  //       )..[requirementName] = selectedDocuments.first;
  //     }
  //   });
  // }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.paymentFlowLoading,
      builder: (context, isPaymentFlowLoading, _) {
        final isBusy = _isLoading || isPaymentFlowLoading;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Applicant Details'),
          ),
          body: SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                            color: AppTheme.cardShadowColor,
                            blurRadius: 18,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: _isApplied
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFF239D55), Color(0xFF53C87B)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Application Successful',
                        style: TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your order has been created successfully.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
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
                          onPressed: _goToOrders,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.seedColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Go to Orders',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Please fill details of the person you are apply for.',
                        style: TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Apply for',
                        style: TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      RadioGroup<bool>(
                        groupValue: _isMine,
                        onChanged: (value) {
                          if (_isLoading || value == null) {
                            return;
                          }
                          setState(() {
                            _isMine = value;
                          });
                        },
                        child: const Row(
                          children: [
                            Expanded(
                              child: RadioListTile<bool>(
                                value: true,
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text('Me'),
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<bool>(
                                value: false,
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text('Other'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameController,
                        focusNode: _nameFocusNode,
                        enabled: !_isLoading,
                        onEditingComplete: _formatNameField,
                        onTapOutside: (_) => _formatNameField(),
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: _inputDecoration(
                          labelText: 'Name',
                          hintText: 'Enter your full name',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        enabled: !_isLoading,
                        onChanged: (value) {
                          _phoneNumber = value;
                        },
                        onTapOutside: (_) =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: _inputDecoration(
                          labelText: 'Phone Number',
                          hintText: 'Enter your phone number',
                        ),
                      ),
                      if (_isMine) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'Note: We may call you for the further process.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (!_isMine) ...[
                        const SizedBox(height: 18),
                        const Text(
                          'Support Number',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          enabled: !_isLoading,
                          onChanged: (value) {
                            _supportPhoneNumber = value;
                          },
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          decoration: _inputDecoration(
                            labelText: 'Support Number',
                            hintText: 'Enter support phone number',
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Note: This is only for support and contact. We may call on this number for the further process.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Text(
                        'Documents',
                        style: TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (widget.requiredDocuments.isEmpty) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'No document requirements listed for this service.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ] else ...[
                        ...widget.requiredDocuments.map((requirementName) {
                          final selectedDocument =
                              _selectedDocumentsByRequirement[requirementName];
                          final selectedName = (selectedDocument?['name'] ??
                                  'Document')
                              .toString();

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6FBFD),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFDCEBF1),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          requirementName,
                                          style: const TextStyle(
                                            color:
                                                AppTheme.primaryTextColor,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            height: 1.4,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      // OutlinedButton(
                                      //   onPressed: isBusy
                                      //       ? null
                                      //       : () => _openDocumentSelector(
                                      //           requirementName,
                                      //         ),
                                      //   style: OutlinedButton.styleFrom(
                                      //     foregroundColor:
                                      //         AppTheme.seedColor,
                                      //     side: const BorderSide(
                                      //       color: AppTheme.seedColor,
                                      //     ),
                                      //     padding: const EdgeInsets.symmetric(
                                      //       horizontal: 14,
                                      //       vertical: 10,
                                      //     ),
                                      //     minimumSize: Size.zero,
                                      //     tapTargetSize:
                                      //         MaterialTapTargetSize
                                      //             .shrinkWrap,
                                      //     shape: RoundedRectangleBorder(
                                      //       borderRadius:
                                      //           BorderRadius.circular(12),
                                      //     ),
                                      //   ),
                                      //   child: Text(
                                      //     selectedDocument == null
                                      //         ? 'Select'
                                      //         : 'Change',
                                      //     style: const TextStyle(
                                      //       fontSize: 13,
                                      //       fontWeight: FontWeight.w700,
                                      //     ),
                                      //   ),
                                      // ),
                                      OutlinedButton(
                                        onPressed: isBusy
                                            ? null
                                            : () => _uploadDocumentForRequirement(
                                                requirementName,
                                              ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              AppTheme.seedColor,
                                          side: const BorderSide(
                                            color: AppTheme.seedColor,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize
                                                  .shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        child: Text(
                                          selectedDocument == null
                                              ? 'Upload'
                                              : 'Change',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (selectedDocument != null) ...[
                                    const SizedBox(height: 5),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFDCEBF1),
                                        ),
                                      ),
                                      child: Text(
                                        selectedName,
                                        style: const TextStyle(
                                          color:
                                              AppTheme.primaryTextColor,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                        const Text(
                          'Upload file for each requirement. It will be added to Secure Vault automatically.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: isBusy
                            ? null
                            : () {
                                setState(() {
                                  _hasAgreedToShareDocuments =
                                      !_hasAgreedToShareDocuments;
                                });
                              },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Theme(
                              data: Theme.of(context).copyWith(
                                checkboxTheme: CheckboxThemeData(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              child: Checkbox(
                                value: _hasAgreedToShareDocuments,
                                onChanged: isBusy
                                    ? null
                                    : (value) {
                                        setState(() {
                                          _hasAgreedToShareDocuments =
                                              value ?? false;
                                        });
                                      },
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    'I agree to ',
                                    style: TextStyle(
                                      color: AppTheme.primaryTextColor,
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: widget.openTermsUrl,
                                    child: const Text(
                                      'terms and conditions',
                                      style: TextStyle(
                                        color: AppTheme.seedColor,
                                        fontSize: 13,
                                        height: 1.4,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: isBusy ? null : _handleSubmit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.seedColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                      "Apply",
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
                ),
                if (isPaymentFlowLoading)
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
                                'Processing payment...',
                                style: TextStyle(
                                  color: AppTheme.primaryTextColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Please wait while we update your payment status.',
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
            ),
          ),
        );
      },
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
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    color: const Color(0xFFD6EAF1),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18, top: 6),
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
