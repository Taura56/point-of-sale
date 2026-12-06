class AdminSubscription {
  final String id;
  final String businessId;
  final String businessName;
  final String planName;
  final double? planPrice;
  final String planBillingDuration;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? trialEndDate;
  final bool autoRenew;
  final DateTime? createdAt;

  AdminSubscription({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.planName,
    this.planPrice,
    required this.planBillingDuration,
    required this.status,
    this.startDate,
    this.endDate,
    this.trialEndDate,
    this.autoRenew = false,
    this.createdAt,
  });

  factory AdminSubscription.fromJson(Map<String, dynamic> json) {
    return AdminSubscription(
      id: json['id']?.toString() ?? '',
      businessId: json['businessId']?.toString() ?? '',
      businessName: json['businessName']?.toString() ?? '',
      planName: json['planName']?.toString() ?? '',
      planPrice: json['planPrice'] is num ? json['planPrice'].toDouble() : null,
      planBillingDuration: json['planBillingDuration']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      startDate: json['startDate'] != null
          ? DateTime.tryParse(json['startDate'].toString())
          : null,
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'].toString())
          : null,
      trialEndDate: json['trialEndDate'] != null
          ? DateTime.tryParse(json['trialEndDate'].toString())
          : null,
      autoRenew: json['autoRenew'] ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}