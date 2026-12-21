// Requirements: FR-07, FR-08, FR-09 | Business Rules: BR-01, BR-02 | NFR-04, NFR-SUS-04
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/cold_room.dart';
import '../models/incident_log.dart';
import '../models/telemetry_reading.dart';
import '../repositories/incident_repository.dart';
import '../services/notification_service.dart';

/// Called whenever a breach has lasted longer than the last reported time, so
/// the FEFO module can apply the BR-03 stress penalty (FR-11).
typedef BreachDurationCallback = FutureOr<void> Function(
  String roomId,
  int breachMinutes,
);

/// Returns every sensor of [reading] that is outside the limits of [room]
/// (FR-07). A missing sensor value is skipped, never treated as a breach.
List<BreachedParameter> detectBreaches(
  TelemetryReading reading,
  ColdRoom room,
) {
  final breaches = <BreachedParameter>[];

  void check(String name, double? value, {double? min, double? max}) {
    if (value == null) {
      return;
    }
    if (max != null && value > max) {
      breaches.add(
        BreachedParameter(
          name: name,
          value: value,
          limit: max,
          isUpperLimit: true,
        ),
      );
    } else if (min != null && value < min) {
      breaches.add(
        BreachedParameter(
          name: name,
          value: value,
          limit: min,
          isUpperLimit: false,
        ),
      );
    }
  }

  check(
    'Temperature',
    reading.temperatureCelsius,
    min: room.minTempCelsius,
    max: room.maxTempCelsius,
  );
  check(
    'Humidity',
    reading.humidityRh,
    min: room.minHumidityRh,
    max: room.maxHumidityRh,
  );
  check('Ethylene', reading.ethylenePpm, max: room.maxEthylenePpm);
  check('Ammonia', reading.ammoniaPpm, max: room.maxAmmoniaPpm);
  return breaches;
}

/// State for breach detection, alert dispatch and the audit log
/// (FR-07, FR-08, FR-09, BR-01).
///
/// A room has at most one active (Open or Acknowledged) incident. Further
/// breached readings update that incident instead of creating duplicates and
/// the alert is only dispatched once, when the incident is created.
class IncidentProvider extends ChangeNotifier {
  IncidentProvider({
    required this._repository,
    required INotificationService notificationService,
    this.onBreachDurationUpdated,
    DateTime Function()? clock,
  }) : _notifications = notificationService,
       _clock = clock ?? DateTime.now;

  final IIncidentRepository _repository;
  final INotificationService _notifications;
  final DateTime Function() _clock;

  /// Hook for the FEFO module: `incident.onBreachDurationUpdated =
  /// fefo.applyStressPenalty`. Optional so this module works on its own.
  BreachDurationCallback? onBreachDurationUpdated;

  List<IncidentLog> _incidents = const <IncidentLog>[];
  bool _isLoading = true;
  String? _errorMessage;
  bool _disposed = false;
  StreamSubscription<List<IncidentLog>>? _subscription;

  /// Active incident per room. Avoids a Firestore read for every telemetry
  /// reading (NFR-SUS-04 data budget).
  final Map<String, IncidentLog> _activeByRoom = <String, IncidentLog>{};
  final Set<String> _roomsChecked = <String>{};

  /// Serialises evaluations per room so two quick readings can never both
  /// create an incident.
  final Map<String, Future<void>> _roomQueues = <String, Future<void>>{};

  /// Newest-first incident list for UI-04.
  List<IncidentLog> get incidents => List<IncidentLog>.unmodifiable(_incidents);

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  /// Incidents nobody has acknowledged yet (pinned red banners, FR-08).
  List<IncidentLog> get openIncidents =>
      _incidents.where((incident) => incident.isOpen).toList();

  /// Newest unacknowledged incident, or `null`.
  IncidentLog? get activeCriticalAlert {
    final open = openIncidents;
    return open.isEmpty ? null : open.first;
  }

  /// Number for the Alerts tab badge.
  int get openCount => openIncidents.length;

  /// Open plus Acknowledged incidents ("N ACTIVE" on UI-04).
  int get unresolvedCount =>
      _incidents.where((incident) => !incident.isResolved).length;

  /// Starts the live audit-log stream.
  ///
  /// Safe to call repeatedly: it does nothing while the stream is healthy and
  /// restarts it after an error, for example when it was opened before login
  /// and Firestore refused it (also used by the Retry button).
  void startListening() {
    if (_subscription != null && _errorMessage == null) {
      return;
    }
    unawaited(_subscription?.cancel());
    _errorMessage = null;
    _subscription = _repository.watchIncidents().listen(
      _onIncidents,
      onError: (Object error) {
        _isLoading = false;
        _errorMessage = 'Unable to load the incident log. Please retry.';
        _safeNotify();
      },
    );
  }

  void _onIncidents(List<IncidentLog> incidents) {
    _incidents = incidents;
    _isLoading = false;
    _errorMessage = null;

    // Keep the active-incident cache in step with changes from other devices.
    for (final roomId in _activeByRoom.keys.toList()) {
      final cached = _activeByRoom[roomId]!;
      for (final fresh in incidents) {
        if (fresh.incidentId != cached.incidentId) {
          continue;
        }
        if (fresh.isResolved) {
          _activeByRoom.remove(roomId);
        } else {
          _activeByRoom[roomId] = fresh;
        }
        break;
      }
    }
    _safeNotify();
  }

  /// Checks one telemetry reading against the room limits (FR-07).
  ///
  /// Creates an incident and dispatches the alert (FR-08) on the first
  /// breach, updates the open incident on later breached readings and
  /// auto-resolves it when the readings return to normal.
  Future<void> evaluateBreach(TelemetryReading reading, ColdRoom room) {
    final previous = _roomQueues[room.roomId] ?? Future<void>.value();
    final next = previous
        .then<void>((_) => _evaluate(reading, room))
        .catchError((Object error) {
          debugPrint('Breach evaluation failed for ${room.roomId}: $error');
          _errorMessage = 'Breach evaluation failed. Check your connection.';
          _safeNotify();
        });
    _roomQueues[room.roomId] = next;
    return next;
  }

  Future<void> _evaluate(TelemetryReading reading, ColdRoom room) async {
    final breaches = detectBreaches(reading, room);

    var active = _activeByRoom[room.roomId];
    if (active == null && !_roomsChecked.contains(room.roomId)) {
      // First look at this room since the app started: ask the server once.
      active = await _repository.findActiveIncident(room.roomId);
      _roomsChecked.add(room.roomId);
      if (active != null) {
        _activeByRoom[room.roomId] = active;
      }
    }

    if (breaches.isEmpty) {
      if (active != null) {
        await _resolve(active, reading);
      }
      return;
    }
    if (active == null) {
      await _openIncident(breaches, reading, room);
    } else {
      await _updateActive(active, breaches, reading);
    }
  }

  Future<void> _openIncident(
    List<BreachedParameter> breaches,
    TelemetryReading reading,
    ColdRoom room,
  ) async {
    final primary = breaches.first;
    final incident = IncidentLog(
      incidentId: _repository.newIncidentId(),
      roomId: room.roomId,
      roomName: room.roomName,
      breachedParameter: breaches.map((breach) => breach.name).join(', '),
      peakValue: primary.value,
      breachSummary: summarizeBreaches(breaches),
      durationMinutes: 0,
      status: IncidentStatus.open,
      startTime: reading.timestamp,
    );
    _activeByRoom[room.roomId] = incident;

    // Alert first: the operator must hear about it even if the write is slow.
    try {
      await _notifications.showBreachNotification(
        roomName: room.roomName,
        parameter: primary.name,
        value: primary.value,
        unit: primary.unit,
      );
    } catch (error) {
      // Notifications disabled or failed: the in-app banner still appears.
      debugPrint('Breach notification failed: $error');
    }
    await _repository.createIncident(incident);
  }

  Future<void> _updateActive(
    IncidentLog active,
    List<BreachedParameter> breaches,
    TelemetryReading reading,
  ) async {
    final knownNames = active.breachedParameter.split(', ');
    final names = <String>[...knownNames];
    for (final breach in breaches) {
      if (!names.contains(breach.name)) {
        names.add(breach.name);
      }
    }

    var peak = active.peakValue;
    for (final breach in breaches) {
      if (breach.name == active.primaryParameter &&
          breach.excessFor(breach.value) > breach.excessFor(peak)) {
        peak = breach.value;
      }
    }

    final minutes = math.max(
      active.durationMinutes,
      _minutesBetween(active.startTime, reading.timestamp),
    );
    final changed =
        peak != active.peakValue ||
        minutes != active.durationMinutes ||
        names.length != knownNames.length;
    if (!changed) {
      return; // Nothing new: skip the write (saves quota and mobile data).
    }

    final updated = active.copyWith(
      breachedParameter: names.join(', '),
      peakValue: peak,
      breachSummary: summarizeBreaches(breaches),
      durationMinutes: minutes,
    );
    _activeByRoom[active.roomId] = updated;
    await _repository.updateIncident(updated);
    if (minutes > active.durationMinutes) {
      await _reportDuration(active.roomId, minutes);
    }
  }

  Future<void> _resolve(IncidentLog active, TelemetryReading reading) async {
    final minutes = math.max(
      active.durationMinutes,
      _minutesBetween(active.startTime, reading.timestamp),
    );
    final resolved = active.copyWith(
      status: IncidentStatus.resolved,
      resolvedAt: reading.timestamp,
      durationMinutes: minutes,
    );
    _activeByRoom.remove(active.roomId);
    await _repository.updateIncident(resolved);
    if (minutes > active.durationMinutes) {
      await _reportDuration(active.roomId, minutes);
    }
  }

  /// Records that [staffId] has seen the incident (FR-09).
  ///
  /// Only Open incidents can be acknowledged, so a double tap or a second
  /// device cannot overwrite the first acknowledgement.
  Future<void> acknowledgeIncident(String incidentId, String staffId) async {
    final current = _findIncident(incidentId);
    if (current == null || !current.isOpen) {
      return;
    }
    final updated = current.copyWith(
      status: IncidentStatus.acknowledged,
      acknowledgedBy: staffId,
      acknowledgedAt: _clock(),
    );
    if (_activeByRoom[current.roomId]?.incidentId == incidentId) {
      _activeByRoom[current.roomId] = updated;
    }
    await _repository.updateIncident(updated);
  }

  IncidentLog? _findIncident(String incidentId) {
    // The cache is always at least as fresh as the stream list.
    for (final cached in _activeByRoom.values) {
      if (cached.incidentId == incidentId) {
        return cached;
      }
    }
    for (final incident in _incidents) {
      if (incident.incidentId == incidentId) {
        return incident;
      }
    }
    return null;
  }

  Future<void> _reportDuration(String roomId, int minutes) async {
    final callback = onBreachDurationUpdated;
    if (callback == null) {
      return;
    }
    try {
      await callback(roomId, minutes);
    } catch (error) {
      debugPrint('Breach duration callback failed: $error');
    }
  }

  int _minutesBetween(DateTime start, DateTime end) =>
      math.max(0, end.difference(start).inMinutes);

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
