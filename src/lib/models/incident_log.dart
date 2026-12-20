// Requirements: FR-07, FR-08, FR-09 | Business Rule: BR-01
/// Allowed values of `IncidentLog.status` (Firestore `incidents.status`).
class IncidentStatus {
  IncidentStatus._();

  static const String open = 'Open';
  static const String acknowledged = 'Acknowledged';
  static const String resolved = 'Resolved';
}

/// Display unit for a breached parameter name.
String unitForParameter(String parameter) => switch (parameter) {
  'Temperature' => '°C',
  'Humidity' => '%RH',
  'Ethylene' || 'Ammonia' => 'ppm',
  _ => '',
};

/// One-line alert text shared by the red banner and the OS notification
/// (TC-15): `CRITICAL: Room A Ethylene 12.4 ppm`.
String breachHeadline(
  String roomName,
  String parameter,
  double value,
  String unit,
) {
  return 'CRITICAL: $roomName $parameter ${value.toStringAsFixed(1)} $unit'
      .trim();
}

/// A single sensor reading that is outside its configured safe range.
class BreachedParameter {
  /// `Temperature`, `Humidity`, `Ethylene` or `Ammonia`.
  final String name;
  final double value;

  /// The limit that was crossed.
  final double limit;

  /// `true` when [value] is above the maximum, `false` when below the minimum.
  final bool isUpperLimit;

  const BreachedParameter({
    required this.name,
    required this.value,
    required this.limit,
    required this.isUpperLimit,
  });

  String get unit => unitForParameter(name);

  /// How far [candidate] lies beyond the crossed limit (positive = worse).
  double excessFor(double candidate) =>
      isUpperLimit ? candidate - limit : limit - candidate;
}

/// Represents a threshold breach incident audit record (Firestore `incidents` collection).
class IncidentLog {
  final String incidentId;
  final String roomId;

  /// Room name copied into the incident so UI-04 needs no second query.
  final String roomName;

  /// Comma-separated parameter names, primary parameter first
  /// (for example `Temperature, Ethylene`).
  final String breachedParameter;

  /// Worst value of the primary parameter seen during the breach.
  final double peakValue;
  final int durationMinutes;
  final String status; // 'Open', 'Acknowledged' or 'Resolved'
  final String? acknowledgedBy;
  final DateTime? acknowledgedAt;

  /// Recovery timestamp set when readings return to normal (FR-07 exception).
  final DateTime? resolvedAt;
  final String? aiRootCause;
  final String? aiRiskLevel; // 'Low', 'Moderate' or 'Critical'
  final List<String> aiContainmentSteps;
  final String? aiFeedbackRating; // 'helpful' or 'inaccurate'
  final DateTime startTime;

  const IncidentLog({
    required this.incidentId,
    required this.roomId,
    this.roomName = '',
    required this.breachedParameter,
    required this.peakValue,
    this.durationMinutes = 0,
    this.status = IncidentStatus.open,
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.resolvedAt,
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
      roomName: json['roomName'] as String? ?? '',
      breachedParameter: json['breachedParameter'] as String? ?? '',
      peakValue: _asNumber(json['peakValue'])?.toDouble() ?? 0.0,
      durationMinutes: _asNumber(json['durationMinutes'])?.toInt() ?? 0,
      status: json['status'] as String? ?? IncidentStatus.open,
      acknowledgedBy: json['acknowledgedBy'] as String?,
      acknowledgedAt: _parseNullableDate(json['acknowledgedAt']),
      resolvedAt: _parseNullableDate(json['resolvedAt']),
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
      'roomName': roomName,
      'breachedParameter': breachedParameter,
      'peakValue': peakValue,
      'durationMinutes': durationMinutes,
      'status': status,
      'acknowledgedBy': acknowledgedBy,
      'acknowledgedAt': acknowledgedAt?.toIso8601String(),
      'resolvedAt': resolvedAt?.toIso8601String(),
      'aiRootCause': aiRootCause,
      'aiRiskLevel': aiRiskLevel,
      'aiContainmentSteps': aiContainmentSteps,
      'aiFeedbackRating': aiFeedbackRating,
      'startTime': startTime.toIso8601String(),
    };
  }

  /// First entry of [breachedParameter].
  String get primaryParameter => breachedParameter.split(', ').first;

  String get unit => unitForParameter(primaryParameter);

  /// Text of the red banner and OS notification.
  String get headline =>
      breachHeadline(roomName, primaryParameter, peakValue, unit);

  bool get isOpen => status == IncidentStatus.open;

  bool get isResolved => status == IncidentStatus.resolved;

  /// Copy with the fields that FR-07 and FR-09 change during an incident.
  IncidentLog copyWith({
    String? breachedParameter,
    double? peakValue,
    int? durationMinutes,
    String? status,
    String? acknowledgedBy,
    DateTime? acknowledgedAt,
    DateTime? resolvedAt,
  }) {
    return IncidentLog(
      incidentId: incidentId,
      roomId: roomId,
      roomName: roomName,
      breachedParameter: breachedParameter ?? this.breachedParameter,
      peakValue: peakValue ?? this.peakValue,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      status: status ?? this.status,
      acknowledgedBy: acknowledgedBy ?? this.acknowledgedBy,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      aiRootCause: aiRootCause,
      aiRiskLevel: aiRiskLevel,
      aiContainmentSteps: aiContainmentSteps,
      aiFeedbackRating: aiFeedbackRating,
      startTime: startTime,
    );
  }

  static num? _asNumber(dynamic value) => value is num ? value : null;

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
