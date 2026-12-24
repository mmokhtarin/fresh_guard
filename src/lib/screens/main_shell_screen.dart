import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cold_room.dart';
import '../models/incident_log.dart';
import '../providers/diagnostic_provider.dart';
import '../providers/facility_provider.dart';
import '../providers/incident_provider.dart';
import '../providers/telemetry_provider.dart';
import 'ai_diagnostic_screen.dart';
import 'alerts_log_screen.dart';
import 'dashboard_screen.dart';
import 'fefo_queue_screen.dart';

/// Persistent 4-tab Bottom Navigation Bar wrapper matching Figma Hi-Fi design.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  T? _tryWatch<T>(BuildContext context) {
    try {
      return context.watch<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _handleRunAiDiagnosis(IncidentLog incident) {
    setState(() => _selectedIndex = 2);

    try {
      final facility = context.read<FacilityProvider>();
      final telemetry = context.read<TelemetryProvider>();
      final diagnostic = context.read<DiagnosticProvider>();

      ColdRoom? room;
      for (final r in facility.rooms) {
        if (r.roomId == incident.roomId) {
          room = r;
          break;
        }
      }
      room ??= facility.selectedRoom;

      final reading = telemetry.latestReading;
      if (room != null && reading != null) {
        final mins = incident.durationMinutes > 0
            ? incident.durationMinutes
            : 15;
        unawaited(diagnostic.runDiagnosis(reading, room, mins));
      }
    } on ProviderNotFoundException {
      // Safe no-op in isolated widget tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeAlerts =
        _tryWatch<IncidentProvider>(context)?.unresolvedCount ?? 0;

    final pages = [
      const DashboardScreen(),
      AlertsLogScreen(onRunAiDiagnosis: _handleRunAiDiagnosis),
      const AiDiagnosticScreen(),
      const FefoQueueScreen(),
    ];

    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view),
            label: 'Telemetry',
          ),
          NavigationDestination(
            icon: Badge.count(
              count: activeAlerts,
              isLabelVisible: activeAlerts > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon: Badge.count(
              count: activeAlerts,
              isLabelVisible: activeAlerts > 0,
              child: const Icon(Icons.notifications),
            ),
            label: 'Alerts',
          ),
          const NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'AI Diag',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'FEFO',
          ),
        ],
      ),
    );
  }
}
