class CashfreeOrderSession {
  const CashfreeOrderSession({
    required this.orderId,
    required this.paymentSessionId,
    this.checkoutUrl,
  });

  final String orderId;
  final String paymentSessionId;
  final String? checkoutUrl;

  factory CashfreeOrderSession.fromMap(Map<String, dynamic> map) {
    return CashfreeOrderSession(
      orderId: (map['order_id'] ?? '').toString(),
      paymentSessionId: (map['payment_session_id'] ?? '').toString(),
      checkoutUrl:
          (map['checkout_url'] ??
                  map['checkoutUrl'] ??
                  map['payment_url'] ??
                  map['paymentUrl'] ??
                  map['payment_link'] ??
                  map['paymentLink'] ??
                  map['redirect_url'] ??
                  map['redirectUrl'])
              ?.toString(),
    );
  }
}
