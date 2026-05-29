import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/payments/payment_gateway_config.dart';
import 'package:doorsy/payments/services/cashfree_payment_service.dart';
import 'package:doorsy/payments/services/razorpay_payment_service.dart';

typedef PaymentPendingGetter<TPending> = TPending? Function();
typedef PaymentPendingSetter<TPending> = void Function(TPending? pending);
typedef PaymentPendingFactory<TPending> =
    FutureOr<TPending> Function(String gatewayOrderId);
typedef PaymentOrderIdResolver<TPending> = String? Function(TPending pending);
typedef PaymentConfirmationHandler<TPending> =
    Future<void> Function(TPending pending, String transactionId);
typedef PaymentStatusDialogHandler =
    Future<void> Function({
      required String title,
      required String message,
      required bool isSuccess,
    });

class PaymentFlowCoordinator<TPending> {
  PaymentFlowCoordinator({
    required this.paymentFlowLoading,
    required PaymentPendingGetter<TPending> pendingGetter,
    required PaymentPendingSetter<TPending> pendingSetter,
    required PaymentOrderIdResolver<TPending> gatewayOrderIdResolver,
    required PaymentConfirmationHandler<TPending> onPaymentConfirmed,
    required PaymentStatusDialogHandler showStatusDialog,
    required this.startFailureLogLabel,
    this.razorpayVerificationFailureLogLabel,
    this.externalWalletLogLabel,
    this.pendingTitle = 'Payment Pending',
    this.pendingMessage =
        'Your payment is not confirmed yet. Please wait a moment and try again.',
    this.successTitle = 'Payment Successful',
    this.successMessage = 'Your payment has been recorded successfully.',
    this.verificationFailedTitle = 'Verification Failed',
    this.verificationFailedMessage =
        'Unable to verify payment right now. Please try again.',
    this.paymentFailedTitle = 'Payment Failed',
    this.paymentFailedFallbackMessage =
        'Something went wrong. Try again after sometime.',
    this.externalWalletPendingMessage =
        'Please complete the payment in your selected wallet and check again.',
  }) : _pendingGetter = pendingGetter,
       _pendingSetter = pendingSetter,
       _gatewayOrderIdResolver = gatewayOrderIdResolver,
       _onPaymentConfirmed = onPaymentConfirmed,
       _showStatusDialog = showStatusDialog;

  final ValueNotifier<bool> paymentFlowLoading;
  final String startFailureLogLabel;
  final String? razorpayVerificationFailureLogLabel;
  final String? externalWalletLogLabel;
  final String pendingTitle;
  final String pendingMessage;
  final String successTitle;
  final String successMessage;
  final String verificationFailedTitle;
  final String verificationFailedMessage;
  final String paymentFailedTitle;
  final String paymentFailedFallbackMessage;
  final String externalWalletPendingMessage;

  final PaymentPendingGetter<TPending> _pendingGetter;
  final PaymentPendingSetter<TPending> _pendingSetter;
  final PaymentOrderIdResolver<TPending> _gatewayOrderIdResolver;
  final PaymentConfirmationHandler<TPending> _onPaymentConfirmed;
  final PaymentStatusDialogHandler _showStatusDialog;

  void configureCallbacks() {
    CashfreePaymentService.gateway.setCallback(
      _verifyCashfreePayment,
      _onCashfreePaymentError,
    );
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

  void clearCallbacks() {
    CashfreePaymentService.gateway.setCallback(
      (orderId) {},
      (error, failedOrderId) {},
    );
    RazorpayPaymentService.gateway.clear();
  }

  Future<void> startCheckout({
    required String userId,
    required String applicantName,
    required String phone,
    required num payableAmount,
    required PaymentPendingFactory<TPending> createPendingPayment,
    String? customerEmail,
    String? appOrderId,
  }) async {
    paymentFlowLoading.value = true;

    try {
      if (!PaymentGatewayConfig.hasLoaded) {
        await PaymentGatewayConfig.initialize();
      }
      if (!PaymentGatewayConfig.hasConfiguredGateway) {
        throw Exception('Payment gateway is not configured right now.');
      }

      if (PaymentGatewayConfig.isRazorpay) {
        final amountText = payableAmount.toStringAsFixed(2);
        final paymentSession = await RazorpayPaymentService.createOrderSession(
          customerId: userId,
          customerName: applicantName,
          customerPhone: phone,
          amount: amountText,
          appOrderId: appOrderId,
        );

        _pendingSetter(await createPendingPayment(paymentSession.orderId));

        if (kIsWeb) {
          final response = await RazorpayPaymentService.openWebCheckout(
            session: paymentSession,
            customerName: applicantName,
            customerPhone: phone,
            customerEmail: customerEmail,
          );
          await _verifyRazorpayPayment(
            paymentId: response['payment_id'] ?? '',
            signature: response['signature'] ?? '',
          );
          return;
        }

        await RazorpayPaymentService.openCheckout(
          session: paymentSession,
          customerName: applicantName,
          customerPhone: phone,
          customerEmail: customerEmail,
        );
        return;
      }

      final amountText = payableAmount.toStringAsFixed(2);
      final returnUrl = kIsWeb ? _webPaymentReturnUrl() : null;
      final paymentSession = await CashfreePaymentService.createOrderSession(
        customerId: userId,
        customerName: applicantName,
        customerPhone: phone,
        amount: amountText,
        returnUrl: returnUrl,
      );

      _pendingSetter(await createPendingPayment(paymentSession.orderId));
      if (kIsWeb) {
        await _openWebCheckout(paymentSession.checkoutUrl);
        paymentFlowLoading.value = false;
        await _showWebCheckoutPendingStatus();
        return;
      }
      await CashfreePaymentService.openCheckout(paymentSession);
    } catch (error) {
      AppLogger.log('$startFailureLogLabel: $error');
      paymentFlowLoading.value = false;
      rethrow;
    }
  }

  String _webPaymentReturnUrl() {
    final current = Uri.base;
    return current
        .replace(
          queryParameters: {...current.queryParameters, 'payment_return': '1'},
        )
        .toString();
  }

  Future<void> _openWebCheckout(String? checkoutUrl) async {
    final uri = Uri.tryParse(checkoutUrl?.trim() ?? '');
    if (uri == null || !uri.hasScheme) {
      throw Exception(
        'Web checkout URL was not returned by the payment function. Update the payment Edge Function to return checkout_url, payment_url, payment_link, or redirect_url for web.',
      );
    }

    final didLaunch = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_self',
    );
    if (!didLaunch) {
      throw Exception('Unable to open web checkout.');
    }
  }

  Future<void> _showWebCheckoutPendingStatus() {
    return _showStatusDialog(
      title: pendingTitle,
      message:
          'Complete the payment in the checkout window. Return here after payment and refresh your bookings if the status does not update immediately.',
      isSuccess: false,
    );
  }

  Future<void> _verifyCashfreePayment(String orderId) async {
    final pendingPayment = _pendingGetter();
    final gatewayOrderId = pendingPayment == null
        ? null
        : _gatewayOrderIdResolver(pendingPayment);
    if (pendingPayment == null ||
        gatewayOrderId == null ||
        gatewayOrderId.isEmpty) {
      return;
    }

    try {
      final orderStatus = await CashfreePaymentService.verifyOrder(
        gatewayOrderId,
      );

      if (orderStatus.toLowerCase() != 'paid') {
        await _showPendingStatus();
        return;
      }

      await _onPaymentConfirmed(pendingPayment, gatewayOrderId);
      _pendingSetter(null);
      await _showSuccessStatus();
    } catch (error) {
      await _showVerificationFailedStatus();
    } finally {
      paymentFlowLoading.value = false;
    }
  }

  Future<void> _onCashfreePaymentError(dynamic error, String orderId) async {
    _pendingSetter(null);
    await _showStatusDialog(
      title: paymentFailedTitle,
      message: paymentFailedFallbackMessage,
      isSuccess: false,
    );
    paymentFlowLoading.value = false;
  }

  Future<void> _onRazorpayPaymentSuccess(
    PaymentSuccessResponse response,
  ) async {
    await _verifyRazorpayPayment(
      paymentId: response.paymentId ?? '',
      signature: response.signature ?? '',
    );
  }

  Future<void> _verifyRazorpayPayment({
    required String paymentId,
    required String signature,
  }) async {
    final pendingPayment = _pendingGetter();
    final gatewayOrderId = pendingPayment == null
        ? null
        : _gatewayOrderIdResolver(pendingPayment);
    if (pendingPayment == null ||
        gatewayOrderId == null ||
        gatewayOrderId.isEmpty) {
      return;
    }

    try {
      final orderStatus = await RazorpayPaymentService.verifyOrder(
        orderId: gatewayOrderId,
        paymentId: paymentId,
        signature: signature,
      );

      if (orderStatus.toLowerCase() != 'paid') {
        await _showPendingStatus();
        return;
      }

      await _onPaymentConfirmed(pendingPayment, paymentId);
      _pendingSetter(null);
      await _showSuccessStatus();
    } catch (error) {
      if (razorpayVerificationFailureLogLabel != null) {
        AppLogger.log('$razorpayVerificationFailureLogLabel: $error');
      }
      await _showVerificationFailedStatus();
    } finally {
      paymentFlowLoading.value = false;
    }
  }

  Future<void> _onRazorpayPaymentError(PaymentFailureResponse response) async {
    _pendingSetter(null);
    await _showStatusDialog(
      title: paymentFailedTitle,
      message: response.message ?? paymentFailedFallbackMessage,
      isSuccess: false,
    );
    paymentFlowLoading.value = false;
  }

  Future<void> _onRazorpayExternalWallet(
    ExternalWalletResponse response,
  ) async {
    if (externalWalletLogLabel != null) {
      AppLogger.log('$externalWalletLogLabel: ${response.walletName}');
    }

    await _showStatusDialog(
      title: pendingTitle,
      message: externalWalletPendingMessage,
      isSuccess: false,
    );
    paymentFlowLoading.value = false;
  }

  Future<void> _showPendingStatus() {
    return _showStatusDialog(
      title: pendingTitle,
      message: pendingMessage,
      isSuccess: false,
    );
  }

  Future<void> _showSuccessStatus() {
    return _showStatusDialog(
      title: successTitle,
      message: successMessage,
      isSuccess: true,
    );
  }

  Future<void> _showVerificationFailedStatus() {
    return _showStatusDialog(
      title: verificationFailedTitle,
      message: verificationFailedMessage,
      isSuccess: false,
    );
  }
}
