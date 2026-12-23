// Requirements: FR-04, FR-05, FR-06, NFR-04, NFR-SUS-01, NFR-SUS-02, NFR-SUS-04
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_routes.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/incident_time_format.dart';
import '../models/cold_room.dart';
import '../models/telemetry_reading.dart';
import '../providers/auth_provider.dart';
import '../providers/facility_provider.dart';
import '../providers/telemetry_provider.dart';
import '../widgets/duty_cycle_banner.dart';
import '../widgets/sensor_card.dart';

/// UI-03: Live Telemetry Dashboard & Simulator (FR-04 to FR-06, NFR-SUS-01).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const List<_SimulatorPreset> _simulatorPresets = [
    _SimulatorPreset(
      id: 'normal',
      label: 'Normal',
      icon: Icons.check_circle_outline,
    ),
    _SimulatorPreset(
      id: 'warning',
      label: 'Warning',
      icon: Icons.warning_amber_rounded,
    ),
    _SimulatorPreset(
      id: 'high_temp',
      label: 'High Temp',
      icon: Icons.thermostat,
      isAlert: true,
    ),
    _SimulatorPreset(
      id: 'high_ethylene',
      label: 'High Ethylene',
      icon: Icons.eco_outlined,
      isAlert: true,
    ),
    _SimulatorPreset(
      id: 'high_ammonia',
      label: 'High Ammonia',
      icon: Icons.science_outlined,
      isAlert: true,
    ),
    _SimulatorPreset(
      id: 'compressor_anomaly',
      label: 'Compressor Anomaly',
      icon: Icons.bolt_rounded,
    ),
    _SimulatorPreset(
      id: 'compound_breach',
      label: 'Compound Breach',
      icon: Icons.error_outline,
      isAlert: true,
    ),
  ];

  bool _syncScheduled = false;
  String? _injectingPresetId;

  T? _tryWatch<T>(BuildContext context) {
    try {
      return context.watch<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final facility = context.watch<FacilityProvider>();
    final telemetry = context.watch<TelemetryProvider>();
    final auth = _tryWatch<AuthProvider>(context);
    final selectedRoom = facility.selectedRoom;
    final reading = telemetry.latestReading;

    _scheduleRoomSync(selectedRoom, telemetry);

    final roleRaw = auth?.currentUser?.role ?? 'operator';
    final roleLabel = roleRaw[0].toUpperCase() + roleRaw.substring(1);
    final updatedLabel = reading == null
        ? 'Waiting for data'
        : 'Updated ${formatClock(reading.timestamp)}';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Telemetry Dashboard',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppTheme.accentAqua,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '$roleLabel · $updatedLabel',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.headerSubtitle,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (selectedRoom != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accentAqua,
                  side: const BorderSide(color: AppTheme.accentAqua),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _openSimulatorSheet(context, selectedRoom),
                child: const Text(
                  'Simulate',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ),
                    IconButton(
            tooltip: 'Cold Room Setup',
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.pushNamed(context, AppRoutes.roomSetup);
            },
          ),
          IconButton(
            tooltip: 'Log Out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final navigator = Navigator.of(context);
              try {
                await context.read<AuthProvider>().logout();
              } on ProviderNotFoundException {
                // Safe no-op in isolated widget tests.
              }
              navigator.pushNamedAndRemoveUntil(
                AppRoutes.login,
                (_) => false,
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: _buildBody(context, facility, telemetry, selectedRoom),
      ),
    );
  }

    void _openSimulatorSheet(BuildContext context, ColdRoom room) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: _buildSimulatorCard(ctx, room, closeOnTap: true),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    FacilityProvider facility,
    TelemetryProvider telemetry,
    ColdRoom? selectedRoom,
  ) {
    if (facility.rooms.isEmpty) {
      if (facility.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      return _buildNoRoomsState(context, facility.errorMessage);
    }

    final activeRoom = selectedRoom ?? facility.rooms.first;
    final reading = telemetry.latestReading;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildRoomSelector(facility, activeRoom),
          if (telemetry.isOfflineMode) ...[
            const SizedBox(height: 12),
            _buildNoticeBanner(
              icon: Icons.wifi_off_rounded,
              message:
                  telemetry.errorMessage ??
                  'Offline - Showing Last Known Reading',
              bgColor: AppTheme.statusWarningBg,
              borderColor: AppTheme.statusWarningBorder,
              fgColor: AppTheme.statusWarning,
              liveRegion: true,
            ),
          ] else if (telemetry.errorMessage != null) ...[
            const SizedBox(height: 12),
            _buildNoticeBanner(
              icon: Icons.error_outline,
              message: telemetry.errorMessage!,
              bgColor: AppTheme.statusCriticalBg,
              borderColor: AppTheme.statusCriticalBorder,
              fgColor: AppTheme.statusCritical,
              liveRegion: true,
            ),
          ],
          const SizedBox(height: 12),
          _buildZoneStatusCard(activeRoom, telemetry, reading),
          const SizedBox(height: 12),
          DutyCycleBanner(
            dutyCyclePct: reading?.compressorDutyCyclePct,
            expectedDutyCyclePct: activeRoom.expectedDutyCyclePct,
            hasAnomaly: telemetry.hasCompressorAnomaly,
            sustainedHighDutyMinutes: telemetry.sustainedHighDutyMinutes,
            onReviewBaseline: () {
              Navigator.pushNamed(context, AppRoutes.roomSetup);
            },
          ),
          if (telemetry.isLoading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              minHeight: 4,
              color: AppTheme.accentAqua,
              backgroundColor: AppTheme.tabTrack,
              semanticsLabel: 'Loading latest telemetry reading',
            ),
          ] else if (reading == null) ...[
            const SizedBox(height: 12),
            _buildNoticeBanner(
              icon: Icons.info_outline,
              message:
                  'No sensor readings received for ${activeRoom.roomName} yet. '
                  'Use the simulator below to inject a test scenario.',
              bgColor: AppTheme.infoSurface,
              borderColor: AppTheme.cardBorder,
              fgColor: AppTheme.secondaryText,
              liveRegion: false,
            ),
          ],
          const SizedBox(height: 14),
          _buildSensorGrid(context, activeRoom, telemetry, reading),
          const SizedBox(height: 16),
          _buildSimulatorCard(context, activeRoom),
        ],
      ),
    );
  }

  Widget _buildNoRoomsState(BuildContext context, String? errorMessage) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.cardSurface,
            border: Border.all(color: AppTheme.cardBorder),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.sensors, size: 40, color: AppTheme.accentAqua),
              const SizedBox(height: 12),
              const Text(
                'No Cold Rooms Configured',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.primaryNavy,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                errorMessage ??
                    'Create a cold room profile to begin streaming live telemetry.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, AppRoutes.roomSetup);
                },
                icon: const Icon(Icons.settings, size: 18),
                label: const Text('Configure Cold Room'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomSelector(FacilityProvider facility, ColdRoom activeRoom) {
    final rooms = facility.rooms;

    return Semantics(
      label: 'Select cold room',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: rooms.map((room) {
            final isSelected = room.roomId == activeRoom.roomId;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(room.roomName),
                selected: isSelected,
                showCheckmark: false,
                selectedColor: AppTheme.primaryNavy,
                backgroundColor: AppTheme.cardSurface,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppTheme.primaryNavy,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: isSelected
                      ? AppTheme.primaryNavy
                      : AppTheme.cardBorder,
                ),
                shape: const StadiumBorder(),
                onSelected: (_) => facility.selectRoom(room),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildZoneStatusCard(
    ColdRoom room,
    TelemetryProvider telemetry,
    TelemetryReading? reading,
  ) {
    final statusStyle = _resolveZoneBadge(
      telemetry.zoneStatus,
      reading != null,
    );
    final isCritical =
        reading != null && telemetry.zoneStatus == ZoneStatus.critical;
    final isWarning =
        reading != null && telemetry.zoneStatus == ZoneStatus.warning;

    final cardBg = isCritical
        ? AppTheme.statusCriticalBg
        : (isWarning ? AppTheme.statusWarningBg : AppTheme.cardSurface);
    final cardBorder = isCritical
        ? AppTheme.statusCriticalBorder
        : (isWarning ? AppTheme.statusWarningBorder : AppTheme.cardBorder);
    final iconBg = isCritical
        ? AppTheme.statusCritical
        : (isWarning ? AppTheme.statusWarning : AppTheme.accentAqua);

    return Semantics(
      container: true,
      liveRegion: telemetry.zoneStatus != ZoneStatus.normal && reading != null,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardBorder, width: isCritical ? 1.5 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(statusStyle.icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ZONE STATUS · ${room.roomName.toUpperCase()}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCritical
                          ? AppTheme.statusCritical
                          : AppTheme.secondaryText,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    statusStyle.label,
                    style: TextStyle(
                      color: isCritical
                          ? AppTheme.statusCritical
                          : AppTheme.primaryNavy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (reading?.isSimulated == true)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.deepTeal,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'SIMULATED',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSensorGrid(
    BuildContext context,
    ColdRoom room,
    TelemetryProvider telemetry,
    TelemetryReading? reading,
  ) {
    final cards = <Widget>[
      SensorCard(
        label: 'Temperature',
        value: reading?.temperatureCelsius,
        unit: '°C',
        thresholdLabel:
            'Target: ${room.minTempCelsius.toStringAsFixed(1)}–'
            '${room.maxTempCelsius.toStringAsFixed(1)} °C',
        status: telemetry.evaluateMetricStatus(
          reading?.temperatureCelsius,
          min: room.minTempCelsius,
          max: room.maxTempCelsius,
        ),
        icon: Icons.thermostat,
      ),
      SensorCard(
        label: 'Humidity',
        value: reading?.humidityRh,
        unit: '% RH',
        thresholdLabel:
            'Target: ${room.minHumidityRh.toStringAsFixed(0)}–'
            '${room.maxHumidityRh.toStringAsFixed(0)}%',
        status: telemetry.evaluateMetricStatus(
          reading?.humidityRh,
          min: room.minHumidityRh,
          max: room.maxHumidityRh,
        ),
        icon: Icons.water_drop_outlined,
      ),
      SensorCard(
        label: 'Ethylene',
        formulaLabel: 'C₂H₄',
        value: reading?.ethylenePpm,
        unit: 'ppm',
        thresholdLabel:
            'Limit: ≤ ${room.maxEthylenePpm.toStringAsFixed(1)} ppm',
        status: telemetry.evaluateMetricStatus(
          reading?.ethylenePpm,
          max: room.maxEthylenePpm,
        ),
        icon: Icons.eco_outlined,
      ),
      SensorCard(
        label: 'Ammonia',
        formulaLabel: 'NH₃',
        value: reading?.ammoniaPpm,
        unit: 'ppm',
        thresholdLabel: 'Limit: ≤ ${room.maxAmmoniaPpm.toStringAsFixed(1)} ppm',
        status: telemetry.evaluateMetricStatus(
          reading?.ammoniaPpm,
          max: room.maxAmmoniaPpm,
        ),
        icon: Icons.science_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final useTwoColumns = constraints.maxWidth >= 300 && textScale <= 1.3;

        if (!useTwoColumns) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cards[0],
              const SizedBox(height: 12),
              cards[1],
              const SizedBox(height: 12),
              cards[2],
              const SizedBox(height: 12),
              cards[3],
            ],
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSimulatorCard(
    BuildContext context,
    ColdRoom room, {
    bool closeOnTap = false,
  }) {
    final isBusy = _injectingPresetId != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface,
        border: Border.all(color: AppTheme.cardBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.play_arrow, color: AppTheme.accentAqua, size: 22),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Sensor Scenario Simulator',
                  style: TextStyle(
                    color: AppTheme.primaryNavy,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Inject a simulated reading into ${room.roomName} to verify '
            'thresholds and anomaly alerts.',
            style: const TextStyle(color: AppTheme.secondaryText, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _simulatorPresets.map((preset) {
              final isThisRunning = _injectingPresetId == preset.id;
              final fgColor = preset.isAlert
                  ? AppTheme.statusCritical
                  : AppTheme.primaryNavy;
              final borderColor = preset.isAlert
                  ? AppTheme.statusCriticalBorder
                  : AppTheme.cardBorder;

              return OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: fgColor,
                  side: BorderSide(color: borderColor),
                  minimumSize: const Size(48, 48),
                ),
                onPressed: isBusy
                    ? null
                    : () {
                        if (closeOnTap) Navigator.pop(context);
                        _injectScenario(room, preset);
                      },
                icon: isThisRunning
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fgColor,
                        ),
                      )
                    : Icon(preset.icon, size: 18),
                label: Text(preset.label),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNoticeBanner({
    required IconData icon,
    required String message,
    required Color bgColor,
    required Color borderColor,
    required Color fgColor,
    required bool liveRegion,
  }) {
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: fgColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _scheduleRoomSync(ColdRoom? selectedRoom, TelemetryProvider telemetry) {
    if (selectedRoom == null) return;
    final needsSelect = telemetry.activeRoomId != selectedRoom.roomId;
    final needsConfigUpdate =
        !needsSelect && _roomConfigChanged(telemetry.activeRoom, selectedRoom);
    if (!needsSelect && !needsConfigUpdate) return;
    if (_syncScheduled) return;

    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      final currentRoom = context.read<FacilityProvider>().selectedRoom;
      final currentTelemetry = context.read<TelemetryProvider>();
      if (currentRoom == null) return;

      if (currentTelemetry.activeRoomId != currentRoom.roomId) {
        currentTelemetry.selectRoom(currentRoom.roomId, room: currentRoom);
      } else if (_roomConfigChanged(currentTelemetry.activeRoom, currentRoom)) {
        currentTelemetry.updateActiveRoomConfig(currentRoom);
      }
    });
  }

  bool _roomConfigChanged(ColdRoom? previous, ColdRoom current) {
    if (previous == null) return true;
    return previous.roomName != current.roomName ||
        previous.targetStorageType != current.targetStorageType ||
        previous.minTempCelsius != current.minTempCelsius ||
        previous.maxTempCelsius != current.maxTempCelsius ||
        previous.minHumidityRh != current.minHumidityRh ||
        previous.maxHumidityRh != current.maxHumidityRh ||
        previous.maxEthylenePpm != current.maxEthylenePpm ||
        previous.maxAmmoniaPpm != current.maxAmmoniaPpm ||
        previous.expectedDutyCyclePct != current.expectedDutyCyclePct;
  }

  Future<void> _injectScenario(ColdRoom room, _SimulatorPreset preset) async {
    setState(() => _injectingPresetId = preset.id);
    final ok = await context.read<TelemetryProvider>().injectSimulatedScenario(
      room.roomId,
      preset.id,
      room: room,
    );
    if (!mounted) return;
    setState(() => _injectingPresetId = null);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Injected "${preset.label}" scenario into ${room.roomName}.'
                : 'Failed to inject "${preset.label}" scenario.',
          ),
        ),
      );
  }

  _ZoneBadgeStyle _resolveZoneBadge(ZoneStatus status, bool hasReading) {
    if (!hasReading) {
      return const _ZoneBadgeStyle(
        label: 'AWAITING DATA',
        bg: AppTheme.tabTrack,
        fg: AppTheme.secondaryText,
        icon: Icons.sensors,
      );
    }
    switch (status) {
      case ZoneStatus.normal:
        return const _ZoneBadgeStyle(
          label: 'ZONE NORMAL',
          bg: AppTheme.statusNormalBg,
          fg: AppTheme.statusNormal,
          icon: Icons.check_circle_outline,
        );
      case ZoneStatus.warning:
        return const _ZoneBadgeStyle(
          label: 'ZONE WARNING',
          bg: AppTheme.statusWarningBadgeBg,
          fg: AppTheme.statusWarning,
          icon: Icons.warning_amber_rounded,
        );
      case ZoneStatus.critical:
        return const _ZoneBadgeStyle(
          label: 'ZONE CRITICAL',
          bg: AppTheme.statusCriticalBadgeBg,
          fg: AppTheme.statusCritical,
          icon: Icons.error_outline,
        );
    }
  }
}

class _SimulatorPreset {
  final String id;
  final String label;
  final IconData icon;
  final bool isAlert;

  const _SimulatorPreset({
    required this.id,
    required this.label,
    required this.icon,
    this.isAlert = false,
  });
}

class _ZoneBadgeStyle {
  final String label;
  final Color bg;
  final Color fg;
  final IconData icon;

  const _ZoneBadgeStyle({
    required this.label,
    required this.bg,
    required this.fg,
    required this.icon,
  });
}
