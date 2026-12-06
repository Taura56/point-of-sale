class AdminPayment {
  final String id;
  final String reference;
  final String? businessId;
  final String? businessName;
  final String? userId;
  final String? userName;
  final double amount;
  final String currency;
  final String paymentMethod;
  final String status;
  final DateTime? transactionDate;
  final String? description;

  AdminPayment({
    required this.id,
    required this.reference,
    this.businessId,
    this.businessName,
    this.userId,
    this.userName,
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.status,
    this.transactionDate,
    this.description,
  });

  factory AdminPayment.fromJson(Map<String, dynamic> json) {
    return AdminPayment(
      id: json['id']?.toString() ?? '',
      reference: json['reference']?.toString() ?? '',
      businessId: json['businessId']?.toString(),
      businessName: json['businessName']?.toString(),
      userId: json['userId']?.toString(),
      userName: json['userName']?.toString(),
      amount: json['amount'] is num ? json['amount'].toDouble() : 0.0,
      currency: json['currency']?.toString() ?? 'KES',
      paymentMethod: json['paymentMethod']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      transactionDate: json['transactionDate'] != null
          ? DateTime.tryParse(json['transactionDate'].toString())
          : null,
      description: json['description']?.toString(),
    );
  }
}