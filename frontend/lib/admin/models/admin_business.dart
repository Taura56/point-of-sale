class AdminBusiness {
  final String id;
  final String name;
  final String businessType;
  final String status;
  final String? phone;
  final String? email;
  final String? location;
  final List<String> enabledModules;
  final DateTime? createdAt;
  final AdminBusinessOwner? owner;
  final List<AdminMember> members;

  AdminBusiness({
    required this.id,
    required this.name,
    required this.businessType,
    required this.status,
    this.phone,
    this.email,
    this.location,
    this.enabledModules = const [],
    this.createdAt,
    this.owner,
    this.members = const [],
  });

  factory AdminBusiness.fromJson(Map<String, dynamic> json) {
    return AdminBusiness(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      businessType: json['businessType']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      location: json['location']?.toString(),
      enabledModules: (json['enabledModules'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList() ?? [],
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      owner: json['owner'] != null
          ? AdminBusinessOwner.fromJson(json['owner'])
          : null,
      members: (json['members'] as List<dynamic>?)
          ?.map((m) => AdminMember.fromJson(m))
          .toList() ?? [],
    );
  }
}

class AdminBusinessOwner {
  final String id;
  final String fullName;
  final String email;
  final String? phone;

  AdminBusinessOwner({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
  });

  factory AdminBusinessOwner.fromJson(Map<String, dynamic> json) {
    return AdminBusinessOwner(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
    );
  }
}

class AdminMember {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String role;
  final String status;

  AdminMember({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.role,
    required this.status,
  });

  factory AdminMember.fromJson(Map<String, dynamic> json) {
    return AdminMember(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      role: json['role']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }
}