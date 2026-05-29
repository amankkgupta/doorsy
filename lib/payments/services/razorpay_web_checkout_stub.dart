import 'package:doorsy/payments/models/razorpay_order_session.dart';

Future<Map<String, String>> openRazorpayWebCheckout({
  required RazorpayOrderSession session,
  required String customerName,
  required String customerPhone,
  String? customerEmail,
}) {
  throw UnsupportedError('Razorpay web checkout is only available on web.');
}
