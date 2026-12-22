// Requirements: FR-04, FR-05 | NFR-SUS-02
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../providers/telemetry_provider.dart';

/// Displays a single environmental sensor reading with a BR-02 status badge
/// (color + icon + text) and renders missing values as "--" without false alarms.
class SensorCard extends StatelessWidget {
  final String label;
  final String? formulaLabel;
  final double? value;
  final String unit;
  final String thresholdLabel;
  final ZoneStatus status;
  final IconData icon;
  final int fractionDigits;

  const SensorCard({
    super.key,
    required this.label,
    this.formulaLabel,
    required this.value,
    required this.unit,
    required this.thresholdLabel,
    required this.status,
    required this.icon,
    this.fractionDigits = 1,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    final style = _resolveStyle(hasValue ? status : null);
    final displayValue = hasValue
        ? value!.toStringAsFixed(fractionDigits)
        : '--';
    final displayTitle = formulaLabel == null
        ? label
        : '$label ($formulaLabel)';
    final semanticLabel = hasValue
        ? '$displayTitle: $displayValue $unit. Status: ${style.label}. $thresholdLabel'
        : '$displayTitle: no reading available. $thresholdLabel';

    return Semantics(
      container: true,
      label: semanticLabel,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: style.cardBg,
            border: Border.all(
              color: style.borderColor,
              width: style.borderWidth,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: style.iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: style.iconColor, size: 20),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: style.badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(style.badgeIcon, color: style.badgeFg, size: 13),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            style.label,
                            style: TextStyle(
                              color: style.badgeFg,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                displayTitle,
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 4,
                children: [
                  Text(
                    displayValue,
                    style: const TextStyle(
                      color: AppTheme.primaryNavy,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  if (hasValue)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        unit,
                        style: const TextStyle(
                          color: AppTheme.secondaryText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                thresholdLabel,
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _SensorCardStyle _resolveStyle(ZoneStatus? effectiveStatus) {
    switch (effectiveStatus) {
      case ZoneStatus.critical:
        return const _SensorCardStyle(
          label: 'CRITICAL',
          cardBg: AppTheme.statusCriticalBg,
          borderColor: AppTheme.statusCriticalBorder,
          borderWidth: 1.5,
          iconBg: AppTheme.statusCritical,
          iconColor: Colors.white,
          badgeBg: AppTheme.statusCriticalBadgeBg,
          badgeFg: AppTheme.statusCritical,
          badgeIcon: Icons.error_outline,
        );
      case ZoneStatus.warning:
        return const _SensorCardStyle(
          label: 'WARNING',
          cardBg: AppTheme.statusWarningBg,
          borderColor: AppTheme.statusWarningBorder,
          borderWidth: 1.5,
          iconBg: AppTheme.statusWarningBorder,
          iconColor: Colors.white,
          badgeBg: AppTheme.statusWarningBadgeBg,
          badgeFg: AppTheme.statusWarning,
          badgeIcon: Icons.warning_amber_rounded,
        );
      case ZoneStatus.normal:
        return const _SensorCardStyle(
          label: 'NORMAL',
          cardBg: AppTheme.cardSurface,
          borderColor: AppTheme.cardBorder,
          borderWidth: 1.0,
          iconBg: AppTheme.infoSurface,
          iconColor: AppTheme.accentAqua,
          badgeBg: AppTheme.statusNormalBg,
          badgeFg: AppTheme.statusNormal,
          badgeIcon: Icons.check_circle_outline,
        );
      case null:
        return const _SensorCardStyle(
          label: 'NO DATA',
          cardBg: AppTheme.cardSurface,
          borderColor: AppTheme.cardBorder,
          borderWidth: 1.0,
          iconBg: AppTheme.infoSurface,
          iconColor: AppTheme.secondaryText,
          badgeBg: AppTheme.tabTrack,
          badgeFg: AppTheme.secondaryText,
          badgeIcon: Icons.remove_circle_outline,
        );
    }
  }
}

class _SensorCardStyle {
  final String label;
  final Color cardBg;
  final Color borderColor;
  final double borderWidth;
  final Color iconBg;
  final Color iconColor;
  final Color badgeBg;
  final Color badgeFg;
  final IconData badgeIcon;

  const _SensorCardStyle({
    required this.label,
    required this.cardBg,
    required this.borderColor,
    required this.borderWidth,
    required this.iconBg,
    required this.iconColor,
    required this.badgeBg,
    required this.badgeFg,
    required this.badgeIcon,
  });
}
