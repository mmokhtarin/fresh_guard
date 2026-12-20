// Requirements: FR-07, FR-08, FR-09 | BR-01 | NFR-SUS-02
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/incident_log.dart';
import '../providers/auth_provider.dart';
import '../providers/incident_provider.dart';
import '../widgets/breach_banner.dart';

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
      appBar: AppBar(
        title: const Text('Breach Alerts & Logs'),
        actions: [
          Consumer<IncidentProvider>(
            builder: (context, provider, _) =>
                _ActiveCount(count: provider.unresolvedCount),
          ),
        ],
      ),
      body: Consumer2<IncidentProvider, AuthProvider>(
        builder: (context, incidents, auth, _) =>
            _buildBody(context, incidents, auth),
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
        Text(
          'INCIDENT AUDIT HISTORY',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        for (final incident in incidents) _IncidentTile(incident: incident),
      ],
    );
  }
}

class _ActiveCount extends StatelessWidget {
  final int count;

  const _ActiveCount({required this.count});

  @override
  Widget build(BuildContext context) {
    final hasActive = count > 0;
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Semantics(
        label: '$count active incidents',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: hasActive ? AppTheme.statusCriticalBadgeBg : Colors.white24,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count ACTIVE',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: hasActive ? AppTheme.statusCritical : Colors.white,
            ),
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
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      '${incident.roomName}: ${incident.breachedParameter}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(status: incident.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${formatIncidentTime(incident.startTime)} · '
                'Duration: ${incident.durationMinutes} min',
              ),
              Text(
                _auditLine(incident),
                style: const TextStyle(color: AppTheme.secondaryText),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _auditLine(IncidentLog incident) {
    if (incident.status == IncidentStatus.acknowledged) {
      return 'Acknowledged by ${incident.acknowledgedBy ?? 'unknown'}'
          ' · ${formatIncidentTime(incident.acknowledgedAt)}';
    }
    if (incident.isResolved) {
      final when = formatIncidentTime(incident.resolvedAt);
      return incident.acknowledgedBy == null
          ? 'Auto-resolved (returned to normal) · $when'
          : 'Resolved · $when';
    }
    return 'Awaiting acknowledgement';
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

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `Today, 06:05`, `Yesterday, 18:15` or `22 Oct, 06:19` (24-hour clock).
String formatIncidentTime(DateTime? time, {DateTime? now}) {
  if (time == null) return '--';
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(time.year, time.month, time.day);
  final hh = time.hour.toString().padLeft(2, '0');
  final mm = time.minute.toString().padLeft(2, '0');
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Today, $hh:$mm';
  if (difference == 1) return 'Yesterday, $hh:$mm';
  return '${time.day} ${_months[time.month - 1]}, $hh:$mm';
}
