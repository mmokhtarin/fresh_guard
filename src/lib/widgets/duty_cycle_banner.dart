// Requirements: NFR-SUS-01 (SDG 7.3) | NFR-SUS-02
import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';

/// Displays compressor duty cycle against the room's expected baseline and flags
/// sustained energy anomalies exceeding baseline + threshold (SDG 7.3).
class DutyCycleBanner extends StatelessWidget {
  final double? dutyCyclePct;
  final double expectedDutyCyclePct;
  final bool hasAnomaly;
  final int sustainedHighDutyMinutes;
  final VoidCallback? onReviewBaseline;

  const DutyCycleBanner({
    super.key,
    required this.dutyCyclePct,
    required this.expectedDutyCyclePct,
    required this.hasAnomaly,
    required this.sustainedHighDutyMinutes,
    this.onReviewBaseline,
  });

  static const Size _minimumButtonSize = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    final excessPct = AppConstants.dutyCycleAnomalyExcessPct.toDouble();
    final minMinutes = AppConstants.dutyCycleAnomalyMinMinutes;
    final anomalyLimit = expectedDutyCyclePct + excessPct;
    final isElevated = dutyCyclePct != null && dutyCyclePct! > anomalyLimit;
    final isMonitoring = !hasAnomaly && isElevated;
    final isMissing = !hasAnomaly && dutyCyclePct == null;

    final Color bgColor;
    final Color borderColor;
    final double borderWidth;
    final Color iconBg;
    final Color iconColor;
    final IconData leadingIcon;
    final Color badgeBg;
    final Color badgeFg;
    final IconData badgeIcon;
    final String badgeText;
    final Color headerTextColor;
    final String headerText;
    final Color progressColor;
    final String titleText;
    final String detailText;

    if (hasAnomaly) {
      bgColor = AppTheme.statusWarningBg;
      borderColor = AppTheme.statusWarningBorder;
      borderWidth = 1.5;
      iconBg = AppTheme.statusWarningBorder;
      iconColor = Colors.white;
      leadingIcon = Icons.bolt_rounded;
      badgeBg = AppTheme.statusWarningBadgeBg;
      badgeFg = AppTheme.statusWarning;
      badgeIcon = Icons.warning_amber_rounded;
      badgeText = 'ANOMALY';
      headerTextColor = AppTheme.statusWarning;
      headerText = 'ENERGY ANOMALY · SDG 7.3';
      progressColor = AppTheme.statusWarningBorder;
      titleText =
          'Compressor running at ${_formatPct(dutyCyclePct)} duty cycle';
      detailText =
          'Baseline: ${_formatNumber(expectedDutyCyclePct)}% · '
          'Limit: ${_formatNumber(anomalyLimit)}% (+${_formatNumber(excessPct)}%) · '
          'Sustained for $sustainedHighDutyMinutes min';
    } else if (isMonitoring) {
      bgColor = AppTheme.statusWarningBg;
      borderColor = AppTheme.statusWarningBorder;
      borderWidth = 1.2;
      iconBg = AppTheme.statusWarningBadgeBg;
      iconColor = AppTheme.statusWarning;
      leadingIcon = Icons.bolt_rounded;
      badgeBg = AppTheme.statusWarningBadgeBg;
      badgeFg = AppTheme.statusWarning;
      badgeIcon = Icons.schedule;
      badgeText = 'MONITORING';
      headerTextColor = AppTheme.statusWarning;
      headerText = 'ELEVATED DUTY CYCLE · SDG 7.3';
      progressColor = AppTheme.statusWarningBorder;
      titleText =
          'Duty cycle at ${_formatPct(dutyCyclePct)} (above ${_formatNumber(anomalyLimit)}%)';
      detailText =
          'Baseline: ${_formatNumber(expectedDutyCyclePct)}% · '
          'Sustained $sustainedHighDutyMinutes/$minMinutes min before anomaly flag';
    } else if (isMissing) {
      bgColor = AppTheme.cardSurface;
      borderColor = AppTheme.cardBorder;
      borderWidth = 1.0;
      iconBg = AppTheme.infoSurface;
      iconColor = AppTheme.secondaryText;
      leadingIcon = Icons.speed;
      badgeBg = AppTheme.tabTrack;
      badgeFg = AppTheme.secondaryText;
      badgeIcon = Icons.remove_circle_outline;
      badgeText = 'NO DATA';
      headerTextColor = AppTheme.secondaryText;
      headerText = 'COMPRESSOR DUTY CYCLE';
      progressColor = AppTheme.accentAqua;
      titleText = '-- duty cycle';
      detailText =
          'Baseline: ${_formatNumber(expectedDutyCyclePct)}% · '
          'Anomaly limit: >${_formatNumber(anomalyLimit)}% for $minMinutes min';
    } else {
      bgColor = AppTheme.cardSurface;
      borderColor = AppTheme.cardBorder;
      borderWidth = 1.0;
      iconBg = AppTheme.stockSavedBg;
      iconColor = AppTheme.stockSavedText;
      leadingIcon = Icons.bolt_rounded;
      badgeBg = AppTheme.statusNormalBg;
      badgeFg = AppTheme.statusNormal;
      badgeIcon = Icons.check_circle_outline;
      badgeText = 'NORMAL';
      headerTextColor = AppTheme.secondaryText;
      headerText = 'COMPRESSOR DUTY CYCLE';
      progressColor = AppTheme.accentAqua;
      titleText = 'Duty cycle at ${_formatPct(dutyCyclePct)}';
      detailText =
          'Baseline: ${_formatNumber(expectedDutyCyclePct)}% · '
          'Anomaly limit: >${_formatNumber(anomalyLimit)}% for $minMinutes min';
    }

    final progressValue = dutyCyclePct == null
        ? 0.0
        : (dutyCyclePct! / 100.0).clamp(0.0, 1.0);

    return Semantics(
      container: true,
      liveRegion: hasAnomaly,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor, width: borderWidth),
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
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(leadingIcon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            headerText,
                            style: TextStyle(
                              color: headerTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(badgeIcon, color: badgeFg, size: 13),
                                const SizedBox(width: 4),
                                Text(
                                  badgeText,
                                  style: TextStyle(
                                    color: badgeFg,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        titleText,
                        style: const TextStyle(
                          color: AppTheme.primaryNavy,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        detailText,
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
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progressValue,
                minHeight: 8,
                backgroundColor: AppTheme.tabTrack,
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                semanticsLabel: 'Compressor duty cycle percentage',
                semanticsValue: dutyCyclePct == null
                    ? '0'
                    : dutyCyclePct!.toStringAsFixed(0),
              ),
            ),
            if (onReviewBaseline != null && (hasAnomaly || isMonitoring)) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.statusWarning,
                  minimumSize: _minimumButtonSize,
                  side: const BorderSide(color: AppTheme.statusWarningBorder),
                ),
                onPressed: onReviewBaseline,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Review Baseline'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatPct(double? value) {
    if (value == null) return '--';
    return '${value.toStringAsFixed(1)}%';
  }

  static String _formatNumber(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }
}
