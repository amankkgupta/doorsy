import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/service_item.dart';
import 'package:doorsy/product/views/product_flow_types.dart';

class PaymentSummaryScreen extends StatefulWidget {
  const PaymentSummaryScreen({
    super.key,
    required this.orderId,
    required this.service,
    required this.applicantName,
    required this.phone,
    required this.isMine,
    required this.supportPhone,
    required this.totalChargeText,
    required this.totalChargeValue,
    required this.selectedDocumentIds,
    required this.paymentFlowLoading,
    required this.startPaidCheckout,
  });

  final String orderId;
  final ServiceItem service;
  final String applicantName;
  final String phone;
  final bool isMine;
  final String? supportPhone;
  final String totalChargeText;
  final num totalChargeValue;
  final List<Object?> selectedDocumentIds;
  final ValueNotifier<bool> paymentFlowLoading;
  final StartPaidCheckoutCallback startPaidCheckout;

  @override
  State<PaymentSummaryScreen> createState() => _PaymentSummaryScreenState();
}

class _PaymentSummaryScreenState extends State<PaymentSummaryScreen> {
  final TextEditingController _couponController = TextEditingController();
  String? _couponMessage;
  String? _appliedCouponCode;
  num? _appliedDiscountPercent;
  bool _isCouponApplied = false;
  bool _isSubmitting = false;
  bool _showCouponField = false;
  late num _payableAmount;
  late String _payableAmountText;

  @override
  void initState() {
    super.initState();
    _payableAmount = widget.totalChargeValue;
    _payableAmountText = widget.totalChargeText;
  }

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  String _formatAmount(num value) {
    if (value <= 0) {
      return 'Free';
    }

    if (value == value.roundToDouble()) {
      return '\u20b9${value.toInt()}';
    }

    return '\u20b9${value.toStringAsFixed(2)}';
  }

  num? _extractCouponDiscountPercent(String couponCode) {
    final match = RegExp(r'(\d+)$').firstMatch(couponCode);
    if (match == null) {
      return null;
    }

    return num.tryParse(match.group(1)!);
  }

  void _handleCouponInputChanged(String value) {
    if (!_isCouponApplied) {
      return;
    }

    final trimmedValue = value.trim();
    if (_appliedCouponCode != null &&
        trimmedValue.toLowerCase() == _appliedCouponCode!.toLowerCase()) {
      return;
    }

    setState(() {
      _isCouponApplied = false;
      _appliedCouponCode = null;
      _payableAmount = widget.totalChargeValue;
      _payableAmountText = widget.totalChargeText;
      _couponMessage = 'Coupon changed. Apply again to update the total.';
      _appliedDiscountPercent = null;
    });
  }

  Future<void> _applyCoupon() async {
    FocusScope.of(context).unfocus();

    final couponCode = _couponController.text.trim();
    if (couponCode.isEmpty) {
      setState(() {
        _isCouponApplied = false;
        _appliedCouponCode = null;
        _appliedDiscountPercent = null;
        _payableAmount = widget.totalChargeValue;
        _payableAmountText = widget.totalChargeText;
        _couponMessage = 'Enter a coupon code to continue.';
      });
      return;
    }

    setState(() {
      _couponMessage = null;
    });

    try {
      final response = await Supabase.instance.client
          .from('coupons')
          .select('coupon, product_id')
          .ilike('coupon', couponCode)
          .maybeSingle();
      AppLogger.log(
        'Coupon lookup for "$couponCode" on product "${widget.service.productId}": $response',
      );

      final matchedCouponCode = (response?['coupon'] ?? '').toString();
      final couponProductId = response?['product_id']?.toString().trim();
      final serviceProductId = widget.service.productId.trim();
      final matchesProduct =
          couponProductId == null ||
          couponProductId.isEmpty ||
          couponProductId == serviceProductId;
      final discountPercent = _extractCouponDiscountPercent(matchedCouponCode);
      if (response == null ||
          !matchesProduct ||
          discountPercent == null ||
          discountPercent <= 0) {
        AppLogger.log(
          'Coupon rejected. matchedCouponCode="$matchedCouponCode", '
          'couponProductId="$couponProductId", serviceProductId="$serviceProductId", '
          'matchesProduct=$matchesProduct, discountPercent=$discountPercent',
        );
        setState(() {
          _isCouponApplied = false;
          _appliedCouponCode = null;
          _appliedDiscountPercent = null;
          _payableAmount = widget.totalChargeValue;
          _payableAmountText = widget.totalChargeText;
          _couponMessage = 'Invalid coupon code.';
        });
        return;
      }

      final normalizedDiscountPercent = discountPercent.clamp(0, 100);
      final updatedAmount =
          (widget.totalChargeValue * ((100 - normalizedDiscountPercent) / 100))
              .clamp(0, widget.totalChargeValue);

      setState(() {
        _isCouponApplied = true;
        _appliedCouponCode = matchedCouponCode;
        _appliedDiscountPercent = normalizedDiscountPercent;
        _payableAmount = updatedAmount;
        _payableAmountText = _formatAmount(updatedAmount);
        _couponMessage =
            'Coupon applied successfully. You saved ${normalizedDiscountPercent.toStringAsFixed(normalizedDiscountPercent == normalizedDiscountPercent.roundToDouble() ? 0 : 2)}%.';
      });
    } catch (error) {
      AppLogger.log(
        'Coupon verification failed for "$couponCode" on product "${widget.service.productId}": $error',
      );
      setState(() {
        _isCouponApplied = false;
        _appliedCouponCode = null;
        _appliedDiscountPercent = null;
        _payableAmount = widget.totalChargeValue;
        _payableAmountText = widget.totalChargeText;
        _couponMessage = 'Unable to verify coupon right now.';
      });
    }
  }

  Future<void> _startPayment() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to continue.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await widget.startPaidCheckout(
        orderId: widget.orderId,
        userId: userId,
        applicantName: widget.applicantName,
        phone: widget.phone,
        isMine: widget.isMine,
        supportPhone: widget.supportPhone,
        payableAmount: _payableAmount,
        selectedDocumentIds: widget.selectedDocumentIds,
      );
    } catch (error) {
      AppLogger.log('Payment start failed from summary screen: $error');
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(_friendlyPaymentError(error)),
            duration: const Duration(seconds: 4),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _friendlyPaymentError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    if (message.isEmpty) {
      return 'Unable to start payment right now.';
    }

    return message;
  }

  InputDecoration _couponDecoration() {
    return InputDecoration(
      labelText: 'Coupon code',
      hintText: 'Enter code',
      filled: true,
      fillColor: const Color(0xFFF8FBFD),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFDCEBF1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFDCEBF1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppTheme.seedColor, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.paymentFlowLoading,
      builder: (context, isPaymentFlowLoading, _) {
        final isBusy = isPaymentFlowLoading || _isSubmitting;

        return Scaffold(
          appBar: AppBar(title: const Text('Payment')),
          body: SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                children: [
                  Container(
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Service details',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.service.title,
                          style: const TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.service.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            widget.service.description,
                            style: const TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 14,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        _PaymentInfoRow(
                          label: 'Booking for',
                          value: widget.applicantName,
                        ),
                        const SizedBox(height: 8),
                        _PaymentInfoRow(
                          label: 'Phone number',
                          value: widget.phone,
                        ),
                        if (!widget.isMine &&
                            widget.supportPhone != null &&
                            widget.supportPhone!.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _PaymentInfoRow(
                            label: 'Support number',
                            value: widget.supportPhone!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Payment summary',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FBFD),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFDCEBF1)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    const Text(
                                      'Total Fee',
                                      style: TextStyle(
                                        color: AppTheme.primaryTextColor,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (_isCouponApplied &&
                                        _appliedDiscountPercent != null &&
                                        _payableAmount <
                                            widget.totalChargeValue)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE6F7EC),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          'Save ${_appliedDiscountPercent!.toStringAsFixed(_appliedDiscountPercent == _appliedDiscountPercent!.roundToDouble() ? 0 : 2)}%',
                                          style: const TextStyle(
                                            color: Color(0xFF239D55),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  runAlignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    if (_isCouponApplied &&
                                        _payableAmount <
                                            widget.totalChargeValue)
                                      Text(
                                        widget.totalChargeText,
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          color: AppTheme.secondaryTextColor,
                                          fontSize: 14,
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                    Text(
                                      _payableAmountText,
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        color: AppTheme.primaryTextColor,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Inclusive of all service charges.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: isBusy
                                ? null
                                : () {
                                    setState(() {
                                      _showCouponField = !_showCouponField;
                                    });
                                  },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.seedColor,
                              side: const BorderSide(color: AppTheme.seedColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: Icon(
                              _showCouponField
                                  ? Icons.expand_less_rounded
                                  : Icons.local_offer_outlined,
                            ),
                            label: Text(
                              _showCouponField ? 'Hide Coupon' : 'Apply Coupon',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (_showCouponField) ...[
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _couponController,
                                  enabled: !isBusy,
                                  onChanged: _handleCouponInputChanged,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: _couponDecoration(),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: isBusy ? null : _applyCoupon,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.seedColor,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: Text(
                                    _isCouponApplied ? 'Applied' : 'Apply',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_couponMessage != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _couponMessage!,
                            style: TextStyle(
                              color: _isCouponApplied
                                  ? const Color(0xFF239D55)
                                  : Colors.redAccent,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 54,
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isBusy ? null : _startPayment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: isBusy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            'Pay $_payableAmountText',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: isBusy
                      ? null
                      : () {
                          Navigator.of(context).pop(true);
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryTextColor,
                  ),
                  child: const Text(
                    'Skip for now',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PaymentInfoRow extends StatelessWidget {
  const _PaymentInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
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
