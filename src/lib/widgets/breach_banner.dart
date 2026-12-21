// Requirements: FR-08 | NFR-SUS-02
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/incident_time_format.dart';
import '../models/incident_log.dart';

/// Red banner for an unacknowledged breach on UI-04 (FR-08), laid out like the
/// Hi-Fi design: `CRITICAL BREACH · #INC-008` with the start time, the room
/// and breached sensors, the readings against their limits, and two quick
/// actions.
///
/// "Run AI Diagnosis" opens UI-05 and is hidden when [onRunAiDiagnosis] is
/// null. "Acknowledge" is shown disabled when [onAcknowledge] is null, which is
/// what the read-only Auditor role sees.
///
/// Accessibility (NFR-SUS-02): contrast above 4.5:1, 48 dp minimum touch
/// targets, buttons wrap instead of clipping at 200% text scale and the banner
/// is announced to screen readers as a live region.
class BreachBanner extends StatelessWidget {
  final IncidentLog incident;
  final VoidCallback? onAcknowledge;
  final VoidCallback? onRunAiDiagnosis;

  const BreachBanner({
    super.key,
    required this.incident,
    this.onAcknowledge,
    this.onRunAiDiagnosis,
  });

  static const Size _minimumButtonSize = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.statusCriticalBg,
          border: Border.all(color: AppTheme.statusCriticalBorder, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.statusCritical,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                    size: 22,
                    semanticLabel: 'Critical breach',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        children: [
                          Text(
                            'CRITICAL BREACH · ${incident.displayCode}',
                            style: const TextStyle(
                              color: AppTheme.statusCritical,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                          Text(
                            formatClock(incident.startTime),
                            style: const TextStyle(
                              color: AppTheme.statusCritical,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        incident.title,
                        style: const TextStyle(
                          color: AppTheme.primaryNavy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        incident.detailLine,
                        style: const TextStyle(
                          color: AppTheme.secondaryText,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if (onRunAiDiagnosis != null)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryNavy,
                      foregroundColor: Colors.white,
                      minimumSize: _minimumButtonSize,
                    ),
                    onPressed: onRunAiDiagnosis,
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text('Run AI Diagnosis'),
                  ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.statusCritical,
                    minimumSize: _minimumButtonSize,
                    side: const BorderSide(
                      color: AppTheme.statusCriticalBorder,
                    ),
                  ),
                  onPressed: onAcknowledge,
                  child: const Text('Acknowledge'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
