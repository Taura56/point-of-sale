class AdminKPI {
  final int totalUsers;
  final int activeUsers;
  final int suspendedUsers;
  final int totalBusinesses;
  final int activeBusinesses;
  final int suspendedBusinesses;
  final int totalSubscriptions;
  final int activeSubscriptions;
  final int expiredSubscriptions;
  final int totalPayments;
  final int successfulPayments;
  final int pendingPayments;
  final int failedPayments;
  final double totalRevenue;

  AdminKPI({
    required this.totalUsers,
    required this.activeUsers,
    required this.suspendedUsers,
    required this.totalBusinesses,
    required this.activeBusinesses,
    required this.suspendedBusinesses,
    required this.totalSubscriptions,
    required this.activeSubscriptions,
    required this.expiredSubscriptions,
    required this.totalPayments,
    required this.successfulPayments,
    required this.pendingPayments,
    required this.failedPayments,
    required this.totalRevenue,
  });

  factory AdminKPI.fromJson(Map<String, dynamic> json) {
    return AdminKPI(
      totalUsers: json['totalUsers'] ?? 0,
      activeUsers: json['activeUsers'] ?? 0,
      suspendedUsers: json['suspendedUsers'] ?? 0,
      totalBusinesses: json['totalBusinesses'] ?? 0,
      activeBusinesses: json['activeBusinesses'] ?? 0,
      suspendedBusinesses: json['suspendedBusinesses'] ?? 0,
      totalSubscriptions: json['totalSubscriptions'] ?? 0,
      activeSubscriptions: json['activeSubscriptions'] ?? 0,
      expiredSubscriptions: json['expiredSubscriptions'] ?? 0,
      totalPayments: json['totalPayments'] ?? 0,
      successfulPayments: json['successfulPayments'] ?? 0,
      pendingPayments: json['pendingPayments'] ?? 0,
      failedPayments: json['failedPayments'] ?? 0,
      totalRevenue: (json['totalRevenue'] ?? 0) is num
          ? (json['totalRevenue'] as num).toDouble()
          : 0.0,
    );
  }
}