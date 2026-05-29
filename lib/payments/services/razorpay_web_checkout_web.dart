import 'dart:js_interop';

import 'package:doorsy/payments/models/razorpay_order_session.dart';

@JS('doorsyOpenRazorpayCheckout')
external JSPromise<_RazorpayWebCheckoutResult> _openRazorpayCheckout(
  JSObject options,
);

extension type _RazorpayWebCheckoutResult(JSObject _) implements JSObject {
  @JS('razorpay_payment_id')
  external String get paymentId;

  @JS('razorpay_order_id')
  external String get orderId;

  @JS('razorpay_signature')
  external String get signature;
}

Future<Map<String, String>> openRazorpayWebCheckout({
  required RazorpayOrderSession session,
  required String customerName,
  required String customerPhone,
  String? customerEmail,
}) async {
  final prefill = {
    'name': customerName,
    'contact': customerPhone,
    if (customerEmail != null && customerEmail.trim().isNotEmpty)
      'email': customerEmail.trim(),
  };

  final options =
      {
            'key': session.key,
            'amount': session.amount,
            'currency': session.currency,
            'name': session.name,
            'description': session.description,
            'order_id': session.orderId,
            'prefill': prefill,
            'theme': {'color': '#0B6E8A'},
          }.jsify()
          as JSObject;

  final response = await _openRazorpayCheckout(options).toDart;
  return {
    'payment_id': response.paymentId,
    'order_id': response.orderId,
    'signature': response.signature,
  };
}
