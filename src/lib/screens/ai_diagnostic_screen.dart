import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cold_room.dart';
import '../models/telemetry_reading.dart';
import '../providers/diagnostic_provider.dart';
import '../providers/facility_provider.dart';
import '../providers/telemetry_provider.dart';

/// UI-05: AI Anomaly Diagnostic & Containment Screen matching Hi-Fi design.
/// Requirements: FR-AI-01 to FR-AI-04, NFR-AI-05, NFR-SUS-02
class AiDiagnosticScreen extends StatelessWidget {
  final String incidentId;

  const AiDiagnosticScreen({super.key, this.incidentId = 'active-incident'});

  static const Color _navy = Color(0xFF0B192C);
  static const Color _teal = Color(0xFF0D9488);
  static const Color _slateBg = Color(0xFFF8FAFC);

  T? _tryWatch<T>(BuildContext context) {
    try {
      return context.watch<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final facility = _tryWatch<FacilityProvider>(context);
    final telemetry = _tryWatch<TelemetryProvider>(context);
    final ColdRoom? activeRoom = facility?.selectedRoom;
    final TelemetryReading? latestReading = telemetry?.latestReading;

    return Consumer<DiagnosticProvider>(
      builder: (context, provider, _) {
        final report = provider.currentReport;

        return Scaffold(
          backgroundColor: _slateBg,
          appBar: AppBar(
            backgroundColor: _navy,
            iconTheme: const IconThemeData(color: Colors.white),
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Anomaly Diagnostic',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Cloud Proxy · Anonymised JSON',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: report?.isFromFallback == true
                          ? const Color(0xFFB45309)
                          : _teal.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: report?.isFromFallback == true
                            ? const Color(0xFFF59E0B)
                            : _teal,
                      ),
                    ),
                    child: Text(
                      report?.isFromFallback == true
                          ? 'Offline Local Engine'
                          : (report?.isCached == true
                                ? 'Gemini 3.5 Lite (Cached)'
                                : 'Gemini 3.5 Lite'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: _buildBody(
            context: context,
            provider: provider,
            activeRoom: activeRoom,
            latestReading: latestReading,
          ),
        );
      },
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required DiagnosticProvider provider,
    required ColdRoom? activeRoom,
    required TelemetryReading? latestReading,
  }) {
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                provider.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 15),
              ),
              if (activeRoom != null && latestReading != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () =>
                      provider.runDiagnosis(latestReading, activeRoom, 15),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry AI Diagnosis'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final report = provider.currentReport;
    if (report == null) {
      if (activeRoom != null && latestReading != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome, size: 40, color: _teal),
                    const SizedBox(height: 12),
                    Text(
                      'Ready to Analyze ${activeRoom.roomName}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${latestReading.temperatureCelsius?.toStringAsFixed(1) ?? '--'}°C · '
                      '${latestReading.humidityRh?.toStringAsFixed(0) ?? '--'}% RH · '
                      '${latestReading.ethylenePpm?.toStringAsFixed(1) ?? '--'} ppm C2H4 · '
                      '${latestReading.ammoniaPpm?.toStringAsFixed(1) ?? '--'} ppm NH3',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _navy,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => provider.runDiagnosis(
                          latestReading,
                          activeRoom,
                          15,
                        ),
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Run AI Diagnosis'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No active breach telemetry found to analyze.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    Color riskColor = const Color(0xFF15803D);
    if (report.spoilageRiskLevel.toLowerCase() == 'moderate') {
      riskColor = const Color(0xFFB45309);
    } else if (report.spoilageRiskLevel.toLowerCase() == 'critical') {
      riskColor = const Color(0xFFB91C1C);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (report.isFromFallback)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off, color: Color(0xFFB45309)),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Offline Mode',
                            style: TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Showing Local Rule-Based Diagnosis',
                            style: TextStyle(
                              color: Color(0xFFB45309),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (activeRoom != null && latestReading != null)
                      TextButton(
                        onPressed: () => provider.runDiagnosis(
                          latestReading,
                          activeRoom,
                          15,
                        ),
                        child: const Text('Retry Cloud AI'),
                      ),
                  ],
                ),
              ),

            // Analysed Breach & Risk Summary Card
            Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ANALYSED BREACH',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _teal,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            activeRoom != null
                                ? '${activeRoom.roomName} (${activeRoom.targetStorageType})'
                                : 'Cold Storage Compartment',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          if (latestReading != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${latestReading.temperatureCelsius?.toStringAsFixed(1) ?? '--'}°C · '
                              '${latestReading.humidityRh?.toStringAsFixed(0) ?? '--'}% RH · '
                              '${latestReading.ethylenePpm?.toStringAsFixed(1) ?? '--'} ppm C2H4',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: riskColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'RISK: ',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            report.spoilageRiskLevel.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Root Cause & Containment Steps Card
            Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ROOT CAUSE HYPOTHESIS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFFF8FAFC,
                        ), // Soft slate tint (or AppTheme.infoSurface)
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                        ), // Clean full border, no left bar
                      ),
                      child: Text(
                        report.rootCause,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: Color(0xFF0B192C),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'RECOMMENDED CONTAINMENT STEPS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...report.correctiveSteps.asMap().entries.map((entry) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _slateBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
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
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // FEFO Dispatch Recommendation Card (Dark Navy Hi-Fi style)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FEFO DISPATCH RECOMMENDATION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2DD4BF),
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    report.fefoRecommendation,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Mandatory Safety Disclaimer (NFR-AI-05)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Color(0xFFB45309)),
                  SizedBox(width: 10),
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
            const SizedBox(height: 16),

            // Operator Accuracy Feedback (FR-AI-04)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: provider.submittedFeedback == 'helpful'
                          ? const Color(0xFFCCFBF1)
                          : Colors.white,
                      side: const BorderSide(color: _teal),
                    ),
                    onPressed: () =>
                        provider.submitFeedback(incidentId, 'helpful'),
                    icon: const Icon(Icons.thumb_up_outlined, color: _teal),
                    label: const Text(
                      'Helpful',
                      style: TextStyle(
                        color: _teal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: provider.submittedFeedback == 'flagged'
                          ? const Color(0xFFFEE2E2)
                          : Colors.white,
                      side: const BorderSide(color: Color(0xFFB91C1C)),
                    ),
                    onPressed: () =>
                        provider.submitFeedback(incidentId, 'flagged'),
                    icon: const Icon(
                      Icons.flag_outlined,
                      color: Color(0xFFB91C1C),
                    ),
                    label: const Text(
                      'Flag Inaccurate',
                      style: TextStyle(
                        color: Color(0xFFB91C1C),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (provider.submittedFeedback != null) ...[
              const SizedBox(height: 8),
              Text(
                provider.submittedFeedback == 'helpful'
                    ? 'Thank you! Marked as helpful.'
                    : 'Thank you! Flagged for diagnostic review.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black54,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (activeRoom != null && latestReading != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () =>
                    provider.runDiagnosis(latestReading, activeRoom, 15),
                icon: const Icon(Icons.refresh),
                label: const Text('Re-run AI Diagnosis'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
