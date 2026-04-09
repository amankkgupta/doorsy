import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';

enum PaymentGatewayType { cashfree, razorpay }

class PaymentGatewayConfig {
  PaymentGatewayConfig._();

  static PaymentGatewayType _gateway = PaymentGatewayType.cashfree;
  static bool _isChatSendingDisabled = false;

  static PaymentGatewayType get gateway => _gateway;
  static bool get isChatSendingDisabled => _isChatSendingDisabled;

  static bool get isCashfree => _gateway == PaymentGatewayType.cashfree;

  static bool get isRazorpay => _gateway == PaymentGatewayType.razorpay;

  static Future<void> initialize() async {
    try {
      final response = await Supabase.instance.client
          .from('flags')
          .select('flag, flag_value')
          .inFilter('flag', ['payment_gateway', 'is_chat_enable']);

      final rows = List<Map<String, dynamic>>.from(response);
      final flags = <String, dynamic>{};
      for (final row in rows) {
        final key = (row['flag'] ?? '').toString().trim().toLowerCase();
        if (key.isNotEmpty) {
          flags[key] = row['flag_value'];
        }
      }

      final gatewayValue = (flags['payment_gateway'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      if (gatewayValue == 'razorpay') {
        _gateway = PaymentGatewayType.razorpay;
      } else {
        _gateway = PaymentGatewayType.cashfree;
      }

      final chatFlagRaw = flags['is_chat_enable'];
      final chatFlag = chatFlagRaw is bool
          ? chatFlagRaw
          : chatFlagRaw.toString().trim().toLowerCase() == 'true';

      _isChatSendingDisabled = !chatFlag;
    } catch (error) {
      AppLogger.log('Payment gateway flag load failed: $error');
      _gateway = PaymentGatewayType.cashfree;
      _isChatSendingDisabled = false;
    }
  }
}
