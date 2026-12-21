// Requirements: FR-07, FR-08, FR-09 | BR-01 | NFR-SUS-02
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/incident_time_format.dart';
import '../models/incident_log.dart';
import '../providers/auth_provider.dart';
import '../providers/incident_provider.dart';
import '../widgets/breach_banner.dart';

import 'package:flutter/foundation.dart';

import '../models/cold_room.dart';
import '../models/telemetry_reading.dart';

/// UI-04: Breach Alerts & 12-Month Incident Audit Log (FR-07 to FR-09).
///
/// Unacknowledged breaches stay pinned at the top as red banners until a
/// Manager or Operator acknowledges them. Below them the persistent audit
/// history is listed newest first.
///
/// Roles (BR-01) come from [AuthProvider]: Manager and Operator can
/// acknowledge and run AI diagnosis, the Auditor sees the same screen in
/// read-only mode (TC-18).
class AlertsLogScreen extends StatelessWidget {
  /// Opens UI-05 pre-loaded with the breached readings (TC-16). While this is
  /// null the "Run AI Diagnosis" button is hidden.
  final void Function(IncidentLog incident)? onRunAiDiagnosis;

  const AlertsLogScreen({super.key, this.onRunAiDiagnosis});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const _Header(),
          Expanded(
            child: Consumer2<IncidentProvider, AuthProvider>(
              builder: (context, incidents, auth, _) =>
                  _buildBody(context, incidents, auth),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    IncidentProvider provider,
    AuthProvider auth,
  ) {
    final user = auth.currentUser;
    final canAct = user != null && !user.isAuditor;
    final userId = user?.userId ?? '';
    final incidents = provider.incidents;

    if (provider.isLoading && incidents.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Loading incidents'),
      );
    }
    if (provider.errorMessage != null && incidents.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(provider.errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: provider.startListening,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (incidents.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No incidents recorded yet. All cold rooms are within limits.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final incident in provider.openIncidents)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BreachBanner(
              incident: incident,
              onAcknowledge: canAct
                  ? () => unawaited(
                      provider.acknowledgeIncident(incident.incidentId, userId),
                    )
                  : null,
              onRunAiDiagnosis: canAct && onRunAiDiagnosis != null
                  ? () => onRunAiDiagnosis!(incident)
                  : null,
            ),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                'INCIDENT AUDIT HISTORY',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryNavy,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Latest ${incidents.length} records',
              style: const TextStyle(
                color: AppTheme.secondaryText,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final incident in incidents) _IncidentTile(incident: incident),
      ],
    );
  }
}

/// Navy header with the screen title, the compliance subtitle and the
/// "N ACTIVE" counter (same style as the FEFO screen header).
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppTheme.primaryNavy,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Breach Alerts & Logs',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Persistent 12-Month Compliance Audit',
                    style: TextStyle(
                      color: AppTheme.headerSubtitle,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              Consumer<IncidentProvider>(
                builder: (context, provider, _) =>
                    _ActiveCount(count: provider.unresolvedCount),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveCount extends StatelessWidget {
  final int count;

  const _ActiveCount({required this.count});

  @override
  Widget build(BuildContext context) {
    final hasActive = count > 0;
    return Semantics(
      label: '$count active incidents',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: hasActive ? AppTheme.statusCriticalBorder : Colors.white24,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          '$count ACTIVE',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _IncidentTile extends StatelessWidget {
  final IncidentLog incident;

  const _IncidentTile({required this.incident});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      '${formatIncidentTime(incident.startTime)} · '
                      '${incident.displayCode}',
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(status: incident.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                incident.title,
                style: const TextStyle(
                  color: AppTheme.primaryNavy,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 2,
                children: [
                  Text(_leftLine(incident), style: _detailStyle),
                  Text(_rightLine(incident), style: _detailStyle),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const TextStyle _detailStyle = TextStyle(
    color: AppTheme.secondaryText,
    fontSize: 12.5,
  );

  /// Open incidents show the duration and the BR-03 FEFO penalty so far; closed
  /// ones show the peak value.
  static String _leftLine(IncidentLog incident) {
    if (incident.isOpen) {
      final penalty = incident.penaltyHours;
      final suffix = penalty > 0 ? ' (-${penalty}h FEFO penalty)' : '';
      return 'Duration: ${incident.durationMinutes} min$suffix';
    }
    final peak = '${incident.peakValue.toStringAsFixed(1)} ${incident.unit}';
    return 'Peak: ${peak.trim()} · ${incident.durationMinutes} min';
  }

  static String _rightLine(IncidentLog incident) {
    if (incident.status == IncidentStatus.acknowledged) {
      return 'By: ${_shortUser(incident.acknowledgedBy)} '
          '${formatClock(incident.acknowledgedAt)}';
    }
    if (incident.isResolved) {
      final when = formatClock(incident.resolvedAt);
      return incident.acknowledgedBy == null
          ? 'Auto-Resolved $when'
          : 'Resolved $when';
    }
    return 'Pending staff';
  }

  /// Firebase user ids are long; show the first eight characters.
  static String _shortUser(String? userId) {
    if (userId == null || userId.isEmpty) return 'unknown';
    return userId.length <= 8 ? userId : userId.substring(0, 8);
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    // Text label plus colour, so colour-blind users are not left guessing.
    final (Color background, Color foreground) = switch (status) {
      IncidentStatus.acknowledged => (
        AppTheme.statusWarningBadgeBg,
        AppTheme.statusWarning,
      ),
      IncidentStatus.resolved => (
        AppTheme.statusNormalBg,
        AppTheme.statusNormal,
      ),
      _ => (AppTheme.statusCriticalBadgeBg, AppTheme.statusCritical),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
