import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_logger.dart';
import 'package:doorsy/payments/models/razorpay_order_session.dart';

class RazorpayPaymentService {
  RazorpayPaymentService._();

  static final Razorpay gateway = Razorpay();
  static final SupabaseClient _client = Supabase.instance.client;

  static Future<RazorpayOrderSession> createOrderSession({
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String amount,
    String? returnUrl,
    String? appOrderId,
  }) async {
    try {
      if (AppConstants.razorpayCreateOrder.trim().isEmpty) {
        throw Exception('Razorpay create order function is not configured.');
      }

      final response = await _client.functions.invoke(
        AppConstants.razorpayCreateOrder,
        body: {
          'customer_id': customerId,
          'customer_name': customerName,
          'customer_phone': customerPhone,
          'amount': double.parse(amount),
          if (returnUrl != null && returnUrl.trim().isNotEmpty)
            'return_url': returnUrl.trim(),
          if (appOrderId != null && appOrderId.trim().isNotEmpty)
            'app_order_id': appOrderId.trim(),
        },
      );

      if (response.status != 200 && response.status != 201) {
        throw Exception('Unable to create Razorpay order.');
      }

      AppLogger.log(response.data.toString());

      final payload = Map<String, dynamic>.from(response.data as Map);
      return RazorpayOrderSession.fromMap(payload);
    } catch (error) {
      AppLogger.log('Razorpay createOrderSession failed: $error');
      rethrow;
    }
  }

  static Future<String> verifyOrder({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      if (AppConstants.razorpayVerifyOrder.trim().isEmpty) {
        throw Exception('Razorpay verify order function is not configured.');
      }

      final response = await _client.functions.invoke(
        AppConstants.razorpayVerifyOrder,
        body: {
          'order_id': orderId,
          'payment_id': paymentId,
          'signature': signature,
        },
      );

      AppLogger.log(response.data.toString());

      if (response.status != 200 && response.status != 201) {
        throw Exception('Unable to verify Razorpay payment.');
      }

      final payload = Map<String, dynamic>.from(response.data as Map);
      return (payload['order_status'] ?? '').toString();
    } catch (error) {
      AppLogger.log('Razorpay verifyOrder failed: $error');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> verifyWebPaymentReturn(Uri uri) async {
    try {
      if (AppConstants.razorpayVerifyOrder.trim().isEmpty) {
        throw Exception('Razorpay verify order function is not configured.');
      }

      final query = uri.queryParameters;
      final paymentId = (query['razorpay_payment_id'] ?? '').trim();
      final signature = (query['razorpay_signature'] ?? '').trim();
      final paymentLinkId = (query['razorpay_payment_link_id'] ?? '').trim();
      final paymentLinkReferenceId =
          (query['razorpay_payment_link_reference_id'] ?? '').trim();
      final paymentLinkStatus = (query['razorpay_payment_link_status'] ?? '')
          .trim();

      if (paymentId.isEmpty ||
          signature.isEmpty ||
          paymentLinkId.isEmpty ||
          paymentLinkReferenceId.isEmpty ||
          paymentLinkStatus.isEmpty) {
        throw Exception('Razorpay payment return is missing required fields.');
      }

      final response = await _client.functions.invoke(
        AppConstants.razorpayVerifyOrder,
        body: {
          'payment_id': paymentId,
          'signature': signature,
          'payment_link_id': paymentLinkId,
          'payment_link_reference_id': paymentLinkReferenceId,
          'payment_link_status': paymentLinkStatus,
          'app_order_id': paymentLinkReferenceId,
        },
      );

      AppLogger.log(response.data.toString());

      if (response.status != 200 && response.status != 201) {
        throw Exception('Unable to verify Razorpay payment.');
      }

      return Map<String, dynamic>.from(response.data as Map);
    } catch (error) {
      AppLogger.log('Razorpay verifyWebPaymentReturn failed: $error');
      rethrow;
    }
  }

  static Future<void> openCheckout({
    required RazorpayOrderSession session,
    required String customerName,
    required String customerPhone,
    String? customerEmail,
  }) async {
    try {
      final options = {
        'key': session.key,
        'amount': session.amount,
        'currency': session.currency,
        'name': session.name,
        'description': session.description,
        'order_id': session.orderId,
        'prefill': {
          'name': customerName,
          'contact': customerPhone,
          if (customerEmail != null && customerEmail.trim().isNotEmpty)
            'email': customerEmail.trim(),
        },
        'theme': {'color': '#0B6E8A'},
      };

      gateway.open(options);
    } catch (error) {
      AppLogger.log('Razorpay openCheckout failed: $error');
      rethrow;
    }
  }
}
