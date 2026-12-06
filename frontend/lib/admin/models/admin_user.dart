class AdminUser {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String status;
  final DateTime? createdAt;
  final List<AdminMembership> memberships;

  AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.status,
    this.createdAt,
    this.memberships = const [],
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    return AdminUser(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      status: json['status']?.toString() ?? 'active',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      memberships: (json['memberships'] as List<dynamic>?)
          ?.map((m) => AdminMembership.fromJson(m))
          .toList() ?? [],
    );
  }
}

class AdminMembership {
  final String businessId;
  final String role;
  final String status;

  AdminMembership({
    required this.businessId,
    required this.role,
    required this.status,
  });

  factory AdminMembership.fromJson(Map<String, dynamic> json) {
    return AdminMembership(
      businessId: json['businessId']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }
}