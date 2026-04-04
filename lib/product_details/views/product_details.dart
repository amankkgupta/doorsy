import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/service_item.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/payments/services/cashfree_payment_service.dart';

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
  _PendingOrderPayload? _pendingPaidOrder;

  @override
  void initState() {
    super.initState();
    CashfreePaymentService.gateway.setCallback(_verifyPayment, _onPaymentError);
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
    _productFuture = _fetchProductDetails(service.productId);
  }

  Future<Map<String, dynamic>> _fetchProductDetails(String productId) async {
    final response = await Supabase.instance.client
        .from('products')
        .select('product_id, product_name, product_name_hindi, product_description, amount, documents')
        .eq('product_id', productId)
        .single();

    final product = Map<String, dynamic>.from(response);
    _productAmount = product['amount'];
    return product;
  }

  Future<void> _createAppOrder({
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
      await Supabase.instance.client.from('orders').insert({
        'user_id': userId,
        'agent_id': isMine ? null : userId,
        'product_name': service.title,
        'applicant_name': applicantName,
        'phone': phone,
        'is_others': !isMine,
        'support_phone': isMine ? null : supportPhone,
        'fee': fee,
        'transaction_id': transactionId ?? _hardcodedTransactionId,
      });
    } catch (e) {
      print(e);
    }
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
                        Navigator.of(context).pop();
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
        await _createAppOrder(
          userId: pendingOrder.userId,
          service: pendingOrder.service,
          applicantName: pendingOrder.applicantName,
          phone: pendingOrder.phone,
          isMine: pendingOrder.isMine,
        supportPhone: pendingOrder.supportPhone,
        fee: pendingOrder.fee,
        transactionId: pendingOrder.orderId,
      );

        if (!mounted) {
          return;
        }

        context.read<HomeViewModel>().requestOrdersRefresh();
        _pendingPaidOrder = null;
        await _showPaymentStatusDialog(
          title: 'Payment Successful',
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
  }

  void _showApplyDialog(
    BuildContext context,
    ServiceItem service, {
    required bool isFreeProduct,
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

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        bool isLoading = false;
        bool isPaid = false;
        String? errorMessage;
        final nameController = TextEditingController();
        final nameFocusNode = FocusNode();
        String phoneNumber = '';
        String supportPhoneNumber = '';
        bool isMine = true;
        bool fetchFromSecureVault = true;
        bool hasAgreedToShareDocuments = false;

        return StatefulBuilder(
          builder: (dialogContext, setState) {
            void formatNameField() {
              final formattedValue = _formatApplicantName(nameController.text);
              if (formattedValue == nameController.text) {
                return;
              }

              nameController.value = TextEditingValue(
                text: formattedValue,
                selection: TextSelection.collapsed(
                  offset: formattedValue.length,
                ),
              );
            }

            Future<void> handlePayment() async {
              formatNameField();
              final trimmedName = _formatApplicantName(nameController.text);
              final trimmedPhone = phoneNumber.trim();

              if (trimmedName.isEmpty) {
                setState(() {
                  errorMessage = 'Please enter your name.';
                });
                return;
              }

              if (trimmedPhone.isEmpty) {
                setState(() {
                  errorMessage = 'Please enter your phone number.';
                });
                return;
              }

              if (!_isValidTenDigitPhone(trimmedPhone)) {
                setState(() {
                  errorMessage =
                      'Phone number must be exactly 10 digits.';
                });
                return;
              }

              final trimmedSupportPhone = supportPhoneNumber.trim();
              if (!isMine && trimmedSupportPhone.isEmpty) {
                setState(() {
                  errorMessage = 'Please enter the support number.';
                });
                return;
              }

              if (!isMine && !_isValidTenDigitPhone(trimmedSupportPhone)) {
                setState(() {
                  errorMessage =
                      'Support number must be exactly 10 digits.';
                });
                return;
              }

              if (!hasAgreedToShareDocuments) {
                setState(() {
                  errorMessage =
                      'Please agree to share the documents for this service.';
                });
                return;
              }

              setState(() {
                isLoading = true;
                errorMessage = null;
              });

              try {
                final userId = Supabase.instance.client.auth.currentUser?.id;
                if (userId == null || userId.isEmpty) {
                  throw Exception('User not signed in.');
                }

                if (isFreeProduct) {
                  await _createAppOrder(
                    userId: userId,
                    service: service,
                    applicantName: trimmedName,
                    phone: trimmedPhone,
                    isMine: isMine,
                    supportPhone: trimmedSupportPhone,
                    fee: 0
                  );

                  if (!dialogContext.mounted) {
                    return;
                  }

                  dialogContext.read<HomeViewModel>().requestOrdersRefresh();

                  setState(() {
                    isPaid = true;
                  });
                } else {
                  final amountText = (_productAmount ?? '').toString().trim();
                  final paymentSession =
                      await CashfreePaymentService.createOrderSession(
                        customerId: userId,
                        customerName: trimmedName,
                        customerPhone: trimmedPhone,
                        amount: amountText,
                      );

                  _pendingPaidOrder = _PendingOrderPayload(
                    userId: userId,
                    service: service,
                    applicantName: trimmedName,
                    phone: trimmedPhone,
                    isMine: isMine,
                    supportPhone: isMine ? null : trimmedSupportPhone,
                    fee: _parsedFee(_productAmount),
                    orderId: paymentSession.orderId,
                  );

                  if (!dialogContext.mounted) {
                    return;
                  }

                  Navigator.of(dialogContext).pop();
                  await CashfreePaymentService.openCheckout(paymentSession);
                }
              } on PostgrestException catch (error) {
                setState(() {
                  errorMessage = error.message;
                });
              } catch (e) {
                setState(() {
                  errorMessage = 'Unable to create the order right now.';
                });
              } finally {
                setState(() {
                  isLoading = false;
                });
              }
            }

            void goToOrders() {
              context.read<HomeViewModel>().updateCurrentIndex(
                    HomeViewModel.ordersTabIndex,
                  );
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pop();
            }

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: isPaid
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFF239D55),
                                  Color(0xFF53C87B),
                                ],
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
                            'Payment Successful',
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
                              onPressed: goToOrders,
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
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Applicant Details',
                            style: TextStyle(
                              color: AppTheme.primaryTextColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Please fill details of the person you are apply for.',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Apply for',
                            style: TextStyle(
                              color: AppTheme.primaryTextColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          RadioGroup<bool>(
                            groupValue: isMine,
                            onChanged: (value) {
                              if (isLoading || value == null) {
                                return;
                              }
                              setState(() {
                                isMine = value;
                              });
                            },
                            child: Row(
                              children: const [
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
                            controller: nameController,
                            focusNode: nameFocusNode,
                            enabled: !isLoading,
                            onEditingComplete: formatNameField,
                            onTapOutside: (_) => formatNameField(),
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Name',
                              hintText: 'Enter your full name',
                              filled: true,
                              fillColor: const Color(0xFFF6FBFD),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            enabled: !isLoading,
                            onChanged: (value) {
                              phoneNumber = value;
                            },
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: 'Phone Number',
                              hintText: 'Enter your phone number',
                              filled: true,
                              fillColor: const Color(0xFFF6FBFD),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          if (isMine) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Note: We may call you for the further process.',
                              style: TextStyle(
                                color: AppTheme.secondaryTextColor,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ],
                          if (!isMine) ...[
                            const SizedBox(height: 22),
                            const Text(
                              'Support Number',
                              style: TextStyle(
                                color: AppTheme.primaryTextColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              enabled: !isLoading,
                              onChanged: (value) {
                                supportPhoneNumber = value;
                              },
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(10),
                              ],
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                labelText: 'Support Number',
                                hintText: 'Enter support phone number',
                                filled: true,
                                fillColor: const Color(0xFFF6FBFD),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Note: This is only for support and contact. We may call on this number for the further process.',
                              style: TextStyle(
                                color: AppTheme.secondaryTextColor,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          const Text(
                            'Documents',
                            style: TextStyle(
                              color: AppTheme.primaryTextColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          RadioGroup<bool>(
                            groupValue: fetchFromSecureVault,
                            onChanged: (value) {
                              if (isLoading || value == null) {
                                return;
                              }
                              setState(() {
                                fetchFromSecureVault = value;
                              });
                            },
                            child: const RadioListTile<bool>(
                              value: true,
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text('Automatically fetch from Secure Vault'),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.only(left: 12, top: 2),
                            child: Text(
                              'Don\'t worry! If documents are not found, a request will be raised to upload under Request tab.',
                              style: TextStyle(
                                color: AppTheme.secondaryTextColor,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: isLoading
                                ? null
                                : () {
                                    setState(() {
                                      hasAgreedToShareDocuments =
                                          !hasAgreedToShareDocuments;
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
                                    value: hasAgreedToShareDocuments,
                                    onChanged: isLoading
                                        ? null
                                        : (value) {
                                            setState(() {
                                              hasAgreedToShareDocuments =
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
                                        onTap: _openTermsUrl,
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
                          if (errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              errorMessage!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : handlePayment,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.seedColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: isLoading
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
                                      isFreeProduct
                                          ? 'Apply for free'
                                          : 'Pay for the service',
                                      style: TextStyle(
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
      },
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
            onPressed: () => _showApplyDialog(
              context,
              service,
              isFreeProduct: _isFreeProduct(_productAmount),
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
      body: FutureBuilder<Map<String, dynamic>>(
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
          final amount = _formatAmount(product['amount']);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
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
                const SizedBox(height: 20),
                const Text(
                  'Description',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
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
                const SizedBox(height: 24),
                const Text(
                  'Fee',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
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
                  child: Text(
                    amount,
                    style: const TextStyle(
                      color: AppTheme.primaryTextColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Requirements',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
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
                const SizedBox(height: 24),
                const Text(
                  'Process Steps',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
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
    );
  }

  @override
  void dispose() {
    CashfreePaymentService.gateway.setCallback((orderId) {}, (error, failedOrderId) {});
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
  });

  final String userId;
  final ServiceItem service;
  final String applicantName;
  final String phone;
  final bool isMine;
  final String? supportPhone;
  final num fee;
  final String orderId;
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.title,
    this.isLast = false,
  });

  final String title;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      margin: EdgeInsets.only(bottom: isLast ? 0 : 14),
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
          const Icon(
            Icons.description_outlined,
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
