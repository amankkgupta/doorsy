import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorstep/app_theme.dart';
import 'package:doorstep/home/models/service_item.dart';
import 'package:doorstep/home/viewmodels/home_view_model.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  static const String _hardcodedTransactionId = 'TXN_5001';
  static const List<String> _steps = [
    'Click on Apply',
    'Pay for the service',
    'Fill the details',
    'Application completed',
  ];

  Future<Map<String, dynamic>>? _productFuture;
  String? _productId;
  dynamic _productAmount;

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

  void _showApplyDialog(
    BuildContext context,
    ServiceItem service, {
    required bool isFreeProduct,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        bool isLoading = false;
        bool isPaid = false;
        String? errorMessage;
        String customerName = '';
        String phoneNumber = '';
        String supportPhoneNumber = '';
        bool isMine = true;

        return StatefulBuilder(
          builder: (dialogContext, setState) {
            Future<void> handlePayment() async {
              final trimmedName = customerName.trim();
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

              final trimmedSupportPhone = supportPhoneNumber.trim();
              if (!isMine && trimmedSupportPhone.isEmpty) {
                setState(() {
                  errorMessage = 'Please enter the support number.';
                });
                return;
              }

              setState(() {
                isLoading = true;
                errorMessage = null;
              });

              if (!isFreeProduct) {
                setState(() {
                  isLoading = false;
                  errorMessage =
                      'Paid service flow will be added separately.';
                });
                return;
              }

              try {
                final userId = Supabase.instance.client.auth.currentUser?.id;
                if (userId == null || userId.isEmpty) {
                  throw Exception('User not signed in.');
                }

                await Supabase.instance.client.from('orders').insert({
                  'user_id': userId,
                  'agent_id': isMine ? null : userId,
                  'product_name': service.title,
                  'applicant_name': trimmedName,
                  'phone': trimmedPhone,
                  'is_others': !isMine,
                  'support_phone': isMine ? null : trimmedSupportPhone,
                  'status': 'in_progress',
                  'transaction_id': _hardcodedTransactionId,
                  'message': 'Payment received. Your application is being processed.',
                });

                if (!dialogContext.mounted) {
                  return;
                }

                dialogContext.read<HomeViewModel>().requestOrdersRefresh();

                setState(() {
                  isPaid = true;
                });
              } on PostgrestException catch (error) {
                setState(() {
                  errorMessage = error.message;
                });
              } catch (_) {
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
                            enabled: !isLoading,
                            onChanged: (value) {
                              customerName = value;
                            },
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
          final isFreeProduct = _isFreeProduct(product['amount']);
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
                  'Document Required',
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
