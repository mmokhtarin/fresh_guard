// Requirements: FR-08 | NFR-SUS-02
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/incident_log.dart';

/// High-contrast red banner for an unacknowledged breach (FR-08).
///
/// Shows the room, breached parameter and peak value with two quick actions:
/// "Run AI Diagnosis" (opens UI-05) and "Acknowledge" (FR-09). Passing a null
/// [onAcknowledge] renders the button disabled, which is what the read-only
/// Auditor role sees; a null [onRunAiDiagnosis] hides that button.
///
/// Accessibility (NFR-SUS-02): contrast above 4.5:1, 48 dp minimum touch
/// targets, buttons wrap instead of clipping at 200% text scale and the
/// banner is announced to screen readers as a live region.
class BreachBanner extends StatelessWidget {
  const BreachBanner({
    super.key,
    required this.incident,
    this.onAcknowledge,
    this.onRunAiDiagnosis,
  });

  final IncidentLog incident;
  final VoidCallback? onAcknowledge;
  final VoidCallback? onRunAiDiagnosis;

  static const Color _background = AppTheme.statusCriticalBg;
  static const Color _accent = AppTheme.statusCriticalBorder;
  static const Color _text = AppTheme.statusCritical;
  static const Size _minimumButtonSize = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _background,
          border: Border.all(color: _accent, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: _accent,
                  semanticLabel: 'Critical breach',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        incident.headline,
                        style: const TextStyle(
                          color: _text,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Breached: ${incident.breachedParameter} · '
                        'Duration: ${incident.durationMinutes} min',
                        style: const TextStyle(color: _text),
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
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.statusCritical,
                      foregroundColor: Colors.white,
                      minimumSize: _minimumButtonSize,
                    ),
                    onPressed: onRunAiDiagnosis,
                    child: const Text('Run AI Diagnosis'),
                  ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.statusCritical,
                    minimumSize: _minimumButtonSize,
                    side: const BorderSide(color: _accent),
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
