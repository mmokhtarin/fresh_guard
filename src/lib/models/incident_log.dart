/// Represents a threshold breach incident audit record (Firestore `incidents` collection).
class IncidentLog {
  final String incidentId;
  final String roomId;
  final String breachedParameter;
  final double peakValue;
  final int durationMinutes;
  final String status; // 'Open', 'Acknowledged' or 'Resolved'
  final String? acknowledgedBy;
  final DateTime? acknowledgedAt;
  final String? aiRootCause;
  final String? aiRiskLevel; // 'Low', 'Moderate' or 'Critical'
  final List<String> aiContainmentSteps;
  final String? aiFeedbackRating; // 'helpful' or 'inaccurate'
  final DateTime startTime;

  const IncidentLog({
    required this.incidentId,
    required this.roomId,
    required this.breachedParameter,
    required this.peakValue,
    this.durationMinutes = 0,
    this.status = 'Open',
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.aiRootCause,
    this.aiRiskLevel,
    this.aiContainmentSteps = const [],
    this.aiFeedbackRating,
    required this.startTime,
  });

  factory IncidentLog.fromJson(Map<String, dynamic> json, String id) {
    final steps = json['aiContainmentSteps'];
    return IncidentLog(
      incidentId: id,
      roomId: json['roomId'] as String? ?? '',
      breachedParameter: json['breachedParameter'] as String? ?? '',
      peakValue: (json['peakValue'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'Open',
      acknowledgedBy: json['acknowledgedBy'] as String?,
      acknowledgedAt: _parseNullableDate(json['acknowledgedAt']),
      aiRootCause: json['aiRootCause'] as String?,
      aiRiskLevel: json['aiRiskLevel'] as String?,
      aiContainmentSteps: steps is List
          ? steps.map((e) => e.toString()).toList()
          : const [],
      aiFeedbackRating: json['aiFeedbackRating'] as String?,
      startTime: _parseNullableDate(json['startTime']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'incidentId': incidentId,
      'roomId': roomId,
      'breachedParameter': breachedParameter,
      'peakValue': peakValue,
      'durationMinutes': durationMinutes,
      'status': status,
      'acknowledgedBy': acknowledgedBy,
      'acknowledgedAt': acknowledgedAt?.toIso8601String(),
      'aiRootCause': aiRootCause,
      'aiRiskLevel': aiRiskLevel,
      'aiContainmentSteps': aiContainmentSteps,
      'aiFeedbackRating': aiFeedbackRating,
      'startTime': startTime.toIso8601String(),
    };
  }

  static DateTime? _parseNullableDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    try {
      return (value as dynamic).toDate() as DateTime;
    } catch (_) {
      return null;
    }
  }
}
