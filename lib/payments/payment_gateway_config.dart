import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';

enum PaymentGatewayType { cashfree, razorpay }

class PaymentGatewayConfig {
  PaymentGatewayConfig._();

  static PaymentGatewayType _gateway = PaymentGatewayType.cashfree;

  static PaymentGatewayType get gateway => _gateway;

  static bool get isCashfree => _gateway == PaymentGatewayType.cashfree;

  static bool get isRazorpay => _gateway == PaymentGatewayType.razorpay;

  static Future<void> initialize() async {
    try {
      final response = await Supabase.instance.client
          .from('flags')
          .select('flag_value')
          .eq('flag', 'payment_gateway')
          .maybeSingle();

      final value = (response?['flag_value'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      if (value == 'razorpay') {
        _gateway = PaymentGatewayType.razorpay;
      } else {
        _gateway = PaymentGatewayType.cashfree;
      }
    } catch (error) {
      AppLogger.log('Payment gateway flag load failed: $error');
      _gateway = PaymentGatewayType.cashfree;
    }
  }
}
