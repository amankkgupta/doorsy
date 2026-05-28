import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_constants.dart';
import 'package:doorsy/payments/models/cashfree_order_session.dart';

class CashfreePaymentService {
  CashfreePaymentService._();

  static final CFPaymentGatewayService gateway = CFPaymentGatewayService();
  static final SupabaseClient _client = Supabase.instance.client;

  static Future<CashfreeOrderSession> createOrderSession({
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String amount,
    String? returnUrl,
  }) async {
    if (AppConstants.cashfreeCreateOrder.trim().isEmpty) {
      throw Exception('Cashfree create order URL is not configured.');
    }

    final response = await _client.functions.invoke(
      AppConstants.cashfreeCreateOrder,
      body: {
        'customer_id': customerId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'amount': double.parse(amount),
        if (returnUrl != null && returnUrl.trim().isNotEmpty)
          'return_url': returnUrl.trim(),
      },
    );

    if (response.status != 200 && response.status != 201) {
      throw Exception('Unable to create Cashfree order.');
    }
    AppLogger.log(response.data.toString());

    final payload = Map<String, dynamic>.from(response.data as Map);
    return CashfreeOrderSession.fromMap(payload);
  }

  static Future<String> verifyOrder(String orderId) async {
    if (AppConstants.cashfreeVerifyOrder.trim().isEmpty) {
      throw Exception('Cashfree verify order URL is not configured.');
    }
    final response = await _client.functions.invoke(
      AppConstants.cashfreeVerifyOrder,
      body: {'order_id': orderId},
    );
    AppLogger.log(response.data.toString());

    if (response.status != 200 && response.status != 201) {
      throw Exception('Unable to verify Cashfree payment.');
    }

    final payload = Map<String, dynamic>.from(response.data as Map);
    return payload['order_status'];
  }

  static Future<void> openCheckout(CashfreeOrderSession session) async {
    final checkoutSession = CFSessionBuilder()
        .setEnvironment(
          AppConstants.cashfreeUseSandbox
              ? CFEnvironment.SANDBOX
              : CFEnvironment.PRODUCTION,
        )
        .setOrderId(session.orderId)
        .setPaymentSessionId(session.paymentSessionId)
        .build();

    final payment = CFWebCheckoutPaymentBuilder()
        .setSession(checkoutSession)
        .setTheme(
          CFThemeBuilder()
              .setNavigationBarBackgroundColorColor('#0B6E8A')
              .setNavigationBarTextColor('#FFFFFF')
              .setPrimaryTextColor('#0B2230')
              .setSecondaryTextColor('#53717D')
              .build(),
        )
        .build();

    await gateway.doPayment(payment);
  }
}

typedef CashfreeErrorCallback =
    void Function(CFErrorResponse error, String orderId);
