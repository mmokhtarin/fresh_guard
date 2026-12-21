/// Represents the structured 4-part AI or local heuristic diagnostic report (UI-05).
class DiagnosticReport {
  final String rootCause;
  final String spoilageRiskLevel; // 'Low', 'Moderate' or 'Critical'
  final List<String> correctiveSteps;
  final String fefoRecommendation;
  final bool isFromFallback;
  final bool isCached;

  const DiagnosticReport({
    required this.rootCause,
    required this.spoilageRiskLevel,
    required this.correctiveSteps,
    required this.fefoRecommendation,
    this.isFromFallback = false,
    this.isCached = false,
  });

  factory DiagnosticReport.fromJson(
    Map<String, dynamic> json, {
    bool isFromFallback = false,
    bool isCached = false,
  }) {
    final steps = json['correctiveSteps'];
    return DiagnosticReport(
      rootCause: json['rootCause'] as String? ?? 'Unknown anomaly detected.',
      spoilageRiskLevel: json['spoilageRiskLevel'] as String? ?? 'Moderate',
      correctiveSteps: steps is List
          ? steps.map((e) => e.toString()).toList()
          : const ['Inspect cold room gauges physically.'],
      fefoRecommendation:
          json['fefoRecommendation'] as String? ??
          'Review active FEFO queue for stressed batches.',
      isFromFallback: isFromFallback,
      isCached: isCached,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rootCause': rootCause,
      'spoilageRiskLevel': spoilageRiskLevel,
      'correctiveSteps': correctiveSteps,
      'fefoRecommendation': fefoRecommendation,
    };
  }
}
