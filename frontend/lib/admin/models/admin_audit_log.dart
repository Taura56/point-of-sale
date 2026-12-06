class AdminAuditLog {
  final String id;
  final String actorName;
  final String action;
  final String entityType;
  final String? entityName;
  final String description;
  final DateTime? timestamp;
  final String? ipAddress;

  AdminAuditLog({
    required this.id,
    required this.actorName,
    required this.action,
    required this.entityType,
    this.entityName,
    required this.description,
    this.timestamp,
    this.ipAddress,
  });

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'] is Map
        ? Map<String, dynamic>.from(json['actor'] as Map)
        : <String, dynamic>{};
    final entity = json['entity'] is Map
        ? Map<String, dynamic>.from(json['entity'] as Map)
        : <String, dynamic>{};
    return AdminAuditLog(
      id: json['id']?.toString() ?? '',
      actorName: json['actorName']?.toString() ??
          actor['name']?.toString() ??
          '',
      action: json['action']?.toString() ?? '',
      entityType: json['entityType']?.toString() ??
          entity['type']?.toString() ??
          '',
      entityName: json['entityName']?.toString() ??
          entity['name']?.toString(),
      description: json['description']?.toString() ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
      ipAddress: json['ipAddress']?.toString(),
    );
  }
}