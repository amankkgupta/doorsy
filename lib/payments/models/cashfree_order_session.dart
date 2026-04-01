class CashfreeOrderSession {
  const CashfreeOrderSession({
    required this.orderId,
    required this.paymentSessionId,
  });

  final String orderId;
  final String paymentSessionId;

  factory CashfreeOrderSession.fromMap(Map<String, dynamic> map) {
    return CashfreeOrderSession(
      orderId: (map['order_id'] ?? '').toString(),
      paymentSessionId: (map['payment_session_id'] ?? '').toString(),
    );
  }
}
