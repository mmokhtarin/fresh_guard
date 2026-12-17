/// Represents an authenticated FreshGuard user (Firestore `users` collection).
class AppUser {
  final String userId;
  final String fullName;
  final String email;
  final String role; // 'manager', 'operator' or 'auditor'
  final DateTime createdAt;

  const AppUser({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.createdAt,
  });

  bool get isManager => role == 'manager';
  bool get isOperator => role == 'operator';
  bool get isAuditor => role == 'auditor';

  factory AppUser.fromJson(Map<String, dynamic> json, String id) {
    return AppUser(
      userId: id,
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'operator',
      createdAt: _parseDate(json['createdAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'fullName': fullName,
      'email': email,
      'role': role,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  static DateTime _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    try {
      return (value as dynamic).toDate() as DateTime;
    } catch (_) {
      return DateTime.now();
    }
  }
}
