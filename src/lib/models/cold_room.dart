import '../core/constants/app_constants.dart';

/// Represents a monitored cold storage room (Firestore `rooms` collection).
class ColdRoom {
  final String roomId;
  final String roomName;
  final String targetStorageType;
  final double minTempCelsius;
  final double maxTempCelsius;
  final double minHumidityRh;
  final double maxHumidityRh;
  final double maxEthylenePpm;
  final double maxAmmoniaPpm;
  final double expectedDutyCyclePct;
  final String currentStatus; // 'Normal', 'Warning' or 'Critical'
  final String? updatedBy;

  const ColdRoom({
    required this.roomId,
    required this.roomName,
    required this.targetStorageType,
    this.minTempCelsius = AppConstants.defaultMinTemp,
    this.maxTempCelsius = AppConstants.defaultMaxTemp,
    this.minHumidityRh = AppConstants.defaultMinHumidity,
    this.maxHumidityRh = AppConstants.defaultMaxHumidity,
    this.maxEthylenePpm = AppConstants.defaultMaxEthylenePpm,
    this.maxAmmoniaPpm = AppConstants.defaultMaxAmmoniaPpm,
    this.expectedDutyCyclePct = AppConstants.defaultExpectedDutyCyclePct,
    this.currentStatus = 'Normal',
    this.updatedBy,
  });

  factory ColdRoom.fromJson(Map<String, dynamic> json, String id) {
    return ColdRoom(
      roomId: id,
      roomName: json['roomName'] as String? ?? 'Unnamed Room',
      targetStorageType: json['targetStorageType'] as String? ?? 'General',
      minTempCelsius:
          (json['minTempCelsius'] as num?)?.toDouble() ??
          AppConstants.defaultMinTemp,
      maxTempCelsius:
          (json['maxTempCelsius'] as num?)?.toDouble() ??
          AppConstants.defaultMaxTemp,
      minHumidityRh:
          (json['minHumidityRh'] as num?)?.toDouble() ??
          AppConstants.defaultMinHumidity,
      maxHumidityRh:
          (json['maxHumidityRh'] as num?)?.toDouble() ??
          AppConstants.defaultMaxHumidity,
      maxEthylenePpm:
          (json['maxEthylenePpm'] as num?)?.toDouble() ??
          AppConstants.defaultMaxEthylenePpm,
      maxAmmoniaPpm:
          (json['maxAmmoniaPpm'] as num?)?.toDouble() ??
          AppConstants.defaultMaxAmmoniaPpm,
      expectedDutyCyclePct:
          (json['expectedDutyCyclePct'] as num?)?.toDouble() ??
          AppConstants.defaultExpectedDutyCyclePct,
      currentStatus: json['currentStatus'] as String? ?? 'Normal',
      updatedBy: json['updatedBy'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'roomId': roomId,
      'roomName': roomName,
      'targetStorageType': targetStorageType,
      'minTempCelsius': minTempCelsius,
      'maxTempCelsius': maxTempCelsius,
      'minHumidityRh': minHumidityRh,
      'maxHumidityRh': maxHumidityRh,
      'maxEthylenePpm': maxEthylenePpm,
      'maxAmmoniaPpm': maxAmmoniaPpm,
      'expectedDutyCyclePct': expectedDutyCyclePct,
      'currentStatus': currentStatus,
      'updatedBy': updatedBy,
    };
  }
}
