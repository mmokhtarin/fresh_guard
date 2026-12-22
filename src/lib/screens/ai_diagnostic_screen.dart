import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/diagnostic_provider.dart';

/// UI-05: AI Anomaly Diagnostic & Containment Screen.
/// Associated Requirements: FR-AI-01, FR-AI-04, NFR-AI-05, NFR-SUS-02
class AiDiagnosticScreen extends StatelessWidget {
  final String incidentId;

  const AiDiagnosticScreen({
    super.key,
    this.incidentId = 'active-incident',
  });

  static const Color _navy = Color(0xFF0B192C);
  static const Color _teal = Color(0xFF0D9488);
  static const Color _slateBg = Color(0xFFF8FAFC);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _slateBg,
      appBar: AppBar(
        backgroundColor: _navy,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'AI Anomaly Diagnostic',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Consumer<DiagnosticProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: _navy),
                  SizedBox(height: 16),
                  Text('Analyzing multi-sensor telemetry...'),
                ],
              ),
            );
          }

          if (provider.errorMessage != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  provider.errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontSize: 15,
                  ),
                ),
              ),
            );
          }

          final report = provider.currentReport;
          if (report == null) {
            return const Center(
              child: Text('No active breach telemetry found to analyze.'),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Engine Source & Offline Indicator Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: report.isFromFallback
                            ? const Color(0xFFB45309)
                            : _teal,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        report.isFromFallback
                            ? 'Offline Local Engine'
                            : (report.isCached
                                ? 'Gemini 3.5 Lite (Cached)'
                                : 'Gemini 3.5 Lite'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (report.isFromFallback)
                      const Row(
                        children: [
                          Icon(
                            Icons.wifi_off,
                            color: Color(0xFFB45309),
                            size: 18,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Offline Mode',
                            style: TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Card 1: Root Cause Hypothesis
                _buildCard(
                  title: 'ROOT CAUSE HYPOTHESIS',
                  icon: Icons.search,
                  headerColor: _navy,
                  content: report.rootCause,
                ),
                const SizedBox(height: 12),

                // Risk Level Badge
                _buildRiskLevelCard(report.spoilageRiskLevel),
                const SizedBox(height: 16),

                // Card 2: Recommended Containment Steps
                _buildCard(
                  title: 'RECOMMENDED CONTAINMENT STEPS',
                  icon: Icons.warning_amber_rounded,
                  headerColor: _navy,
                  customContent: Column(
                    children: report.correctiveSteps.asMap().entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: _navy,
                              child: Text(
                                '${entry.key + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.value,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.black87,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),

                // Card 3: FEFO Dispatch Recommendation
                _buildCard(
                  title: 'FEFO DISPATCH RECOMMENDATION',
                  icon: Icons.swap_vert_rounded,
                  headerColor: _teal,
                  content: report.fefoRecommendation,
                ),
                const SizedBox(height: 16),

                // Card 4: Mandatory Safety Disclaimer (NFR-AI-05)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: Color(0xFFB45309)),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'AI-generated advisory. Verify equipment and stock physically before disposal.',
                          style: TextStyle(
                            color: Color(0xFFB45309),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Operator Accuracy Feedback (FR-AI-04)
                const Text(
                  'Was this diagnosis accurate?',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: provider.submittedFeedback == 'helpful'
                              ? const Color(0xFFCCFBF1)
                              : null,
                          side: const BorderSide(color: _teal),
                        ),
                        onPressed: () =>
                            provider.submitFeedback(incidentId, 'helpful'),
                        icon: const Icon(Icons.thumb_up, color: _teal),
                        label: const Text(
                          'Helpful',
                          style: TextStyle(color: _teal),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: provider.submittedFeedback == 'flagged'
                              ? const Color(0xFFFEE2E2)
                              : null,
                          side: const BorderSide(color: Color(0xFFB91C1C)),
                        ),
                        onPressed: () =>
                            provider.submitFeedback(incidentId, 'flagged'),
                        icon: const Icon(
                          Icons.thumb_down,
                          color: Color(0xFFB91C1C),
                        ),
                        label: const Text(
                          'Flag Inaccurate',
                          style: TextStyle(color: Color(0xFFB91C1C)),
                        ),
                      ),
                    ),
                  ],
                ),
                if (provider.submittedFeedback != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    provider.submittedFeedback == 'helpful'
                        ? 'Thank you! Marked as helpful.'
                        : 'Thank you! Flagged for diagnostic review.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Color headerColor,
    String? content,
    Widget? customContent,
  }) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: headerColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: customContent ??
                Text(
                  content ?? '',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiskLevelCard(String risk) {
    Color badgeColor = const Color(0xFF15803D); // Low - Green
    if (risk.toLowerCase() == 'moderate') {
      badgeColor = const Color(0xFFB45309); // Moderate - Amber
    } else if (risk.toLowerCase() == 'critical') {
      badgeColor = const Color(0xFFB91C1C); // Critical - Red
    }

    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'SPOILAGE RISK LEVEL:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                risk.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
