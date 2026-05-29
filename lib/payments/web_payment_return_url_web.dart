import 'package:web/web.dart' as web;

void clearPaymentReturnQuery() {
  final uri = Uri.base;
  final query = Map<String, String>.from(uri.queryParameters)
    ..remove('payment_return')
    ..remove('razorpay_payment_id')
    ..remove('razorpay_payment_link_id')
    ..remove('razorpay_payment_link_reference_id')
    ..remove('razorpay_payment_link_status')
    ..remove('razorpay_signature');

  final cleanUri = uri.replace(queryParameters: query.isEmpty ? null : query);
  web.window.history.replaceState(null, '', cleanUri.toString());
}
