class RazorpayOrderSession {
  const RazorpayOrderSession({
    required this.orderId,
    required this.key,
    required this.amount,
    required this.currency,
    required this.name,
    required this.description,
  });

  final String orderId;
  final String key;
  final num amount;
  final String currency;
  final String name;
  final String description;

  factory RazorpayOrderSession.fromMap(Map<String, dynamic> map) {
    return RazorpayOrderSession(
      orderId: (map['order_id'] ?? '').toString(),
      key: (map['key'] ?? map['key_id'] ?? '').toString(),
      amount: (map['amount'] as num?) ?? 0,
      currency: (map['currency'] ?? 'INR').toString(),
      name: (map['name'] ?? 'Doorsy').toString(),
      description: (map['description'] ?? 'Service payment').toString(),
    );
  }
}
