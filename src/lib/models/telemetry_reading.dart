/// Represents a 4-parameter sensor reading plus compressor duty cycle (Firestore `telemetry` collection).
class TelemetryReading {
  final String readingId;
  final String roomId;
  final double? temperatureCelsius;
  final double? humidityRh;
  final double? ethylenePpm;
  final double? ammoniaPpm;
  final double? compressorDutyCyclePct;
  final bool isSimulated;
  final DateTime timestamp;

  const TelemetryReading({
    required this.readingId,
    required this.roomId,
    this.temperatureCelsius,
    this.humidityRh,
    this.ethylenePpm,
    this.ammoniaPpm,
    this.compressorDutyCyclePct,
    this.isSimulated = false,
    required this.timestamp,
  });

  factory TelemetryReading.fromJson(Map<String, dynamic> json, String id) {
    return TelemetryReading(
      readingId: id,
      roomId: json['roomId'] as String? ?? '',
      temperatureCelsius:
          (json['temperatureCelsius'] as num?)?.toDouble() ??
          (json['temperature_celsius'] as num?)?.toDouble(),
      humidityRh:
          (json['humidityRh'] as num?)?.toDouble() ??
          (json['humidity_rh'] as num?)?.toDouble(),
      ethylenePpm:
          (json['ethylenePpm'] as num?)?.toDouble() ??
          (json['ethylene_ppm'] as num?)?.toDouble(),
      ammoniaPpm:
          (json['ammoniaPpm'] as num?)?.toDouble() ??
          (json['ammonia_ppm'] as num?)?.toDouble(),
      compressorDutyCyclePct: (json['compressorDutyCyclePct'] as num?)
          ?.toDouble(),
      isSimulated: json['isSimulated'] as bool? ?? false,
      timestamp: _parseDate(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'readingId': readingId,
      'roomId': roomId,
      'temperatureCelsius': temperatureCelsius,
      'humidityRh': humidityRh,
      'ethylenePpm': ethylenePpm,
      'ammoniaPpm': ammoniaPpm,
      'compressorDutyCyclePct': compressorDutyCyclePct,
      'isSimulated': isSimulated,
      'timestamp': timestamp.toIso8601String(),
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
