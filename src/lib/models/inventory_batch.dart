/// Represents a perishable stock batch in the FEFO queue (Firestore `batches` collection).
class InventoryBatch {
  final String batchId;
  final String batchCode;
  final String produceName;
  final int quantityCrates;
  final String roomId;
  final DateTime arrivalDate;
  final DateTime initialExpiryDate;
  final DateTime effectiveExpiryDate;
  final int stressPenaltyHours;
  final bool isStressed;
  final bool savedFromBreach;
  final String dispatchStatus; // 'Active' or 'Dispatched'
  final String? dispatchedBy;
  final DateTime? dispatchedAt;

  const InventoryBatch({
    required this.batchId,
    required this.batchCode,
    required this.produceName,
    required this.quantityCrates,
    required this.roomId,
    required this.arrivalDate,
    required this.initialExpiryDate,
    required this.effectiveExpiryDate,
    this.stressPenaltyHours = 0,
    this.isStressed = false,
    this.savedFromBreach = false,
    this.dispatchStatus = 'Active',
    this.dispatchedBy,
    this.dispatchedAt,
  });

  factory InventoryBatch.fromJson(Map<String, dynamic> json, String id) {
    final initialExpiry =
        _parseNullableDate(json['initialExpiryDate']) ?? DateTime.now();
    return InventoryBatch(
      batchId: id,
      batchCode: json['batchCode'] as String? ?? '',
      produceName: json['produceName'] as String? ?? '',
      quantityCrates: (json['quantityCrates'] as num?)?.toInt() ?? 0,
      roomId: json['roomId'] as String? ?? '',
      arrivalDate: _parseNullableDate(json['arrivalDate']) ?? DateTime.now(),
      initialExpiryDate: initialExpiry,
      effectiveExpiryDate:
          _parseNullableDate(json['effectiveExpiryDate']) ?? initialExpiry,
      stressPenaltyHours: (json['stressPenaltyHours'] as num?)?.toInt() ?? 0,
      isStressed: json['isStressed'] as bool? ?? false,
      savedFromBreach: json['savedFromBreach'] as bool? ?? false,
      dispatchStatus: json['dispatchStatus'] as String? ?? 'Active',
      dispatchedBy: json['dispatchedBy'] as String?,
      dispatchedAt: _parseNullableDate(json['dispatchedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'batchId': batchId,
      'batchCode': batchCode,
      'produceName': produceName,
      'quantityCrates': quantityCrates,
      'roomId': roomId,
      'arrivalDate': arrivalDate.toIso8601String(),
      'initialExpiryDate': initialExpiryDate.toIso8601String(),
      'effectiveExpiryDate': effectiveExpiryDate.toIso8601String(),
      'stressPenaltyHours': stressPenaltyHours,
      'isStressed': isStressed,
      'savedFromBreach': savedFromBreach,
      'dispatchStatus': dispatchStatus,
      'dispatchedBy': dispatchedBy,
      'dispatchedAt': dispatchedAt?.toIso8601String(),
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
