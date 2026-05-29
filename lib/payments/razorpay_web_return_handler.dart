import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/payments/services/razorpay_payment_service.dart';
import 'package:doorsy/payments/web_payment_return_url.dart';

class RazorpayWebReturnHandler extends StatefulWidget {
  const RazorpayWebReturnHandler({super.key, required this.child});

  final Widget child;

  @override
  State<RazorpayWebReturnHandler> createState() =>
      _RazorpayWebReturnHandlerState();
}

class _RazorpayWebReturnHandlerState extends State<RazorpayWebReturnHandler> {
  static final Set<String> _handledReturns = <String>{};
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_verifyReturnIfNeeded());
      });
    }
  }

  Future<void> _verifyReturnIfNeeded() async {
    if (!mounted) {
      return;
    }

    final uri = Uri.base;
    final query = uri.queryParameters;
    final paymentId = query['razorpay_payment_id'] ?? '';
    final signature = query['razorpay_signature'] ?? '';
    final hasPaymentReturn = query['payment_return'] == '1';
    if (!hasPaymentReturn || paymentId.isEmpty || signature.isEmpty) {
      return;
    }

    final returnKey = '$paymentId:$signature';
    if (!_handledReturns.add(returnKey)) {
      return;
    }

    setState(() {
      _isVerifying = true;
    });

    try {
      final payload = await RazorpayPaymentService.verifyWebPaymentReturn(uri);
      final status = (payload['order_status'] ?? '').toString().toLowerCase();
      final isPaid = status == 'paid';

      if (!mounted) {
        return;
      }

      if (isPaid) {
        context.read<HomeViewModel>().requestOrdersRefresh();
      }

      await _showPaymentReturnDialog(
        title: isPaid ? 'Payment Successful' : 'Payment Pending',
        message: isPaid
            ? 'Your payment has been verified successfully.'
            : 'Your payment is not confirmed yet. Please wait a moment and refresh your bookings.',
        isSuccess: isPaid,
      );
    } catch (error) {
      AppLogger.log('Razorpay web return verification failed: $error');
      if (mounted) {
        await _showPaymentReturnDialog(
          title: 'Verification Failed',
          message: 'Unable to verify payment right now. Please try again.',
          isSuccess: false,
        );
      }
    } finally {
      clearPaymentReturnQuery();
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  Future<void> _showPaymentReturnDialog({
    required String title,
    required String message,
    required bool isSuccess,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !isSuccess,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isSuccess ? 'Done' : 'Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_isVerifying)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66000000),
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.seedColor),
              ),
            ),
          ),
      ],
    );
  }
}
