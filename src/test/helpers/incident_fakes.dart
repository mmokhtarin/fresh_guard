import 'dart:async';

import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/models/incident_log.dart';
import 'package:fresh_guard/models/telemetry_reading.dart';
import 'package:fresh_guard/repositories/incident_repository.dart';
import 'package:fresh_guard/services/notification_service.dart';

/// In-memory [IIncidentRepository] with call counters for assertions.
class FakeIncidentRepository implements IIncidentRepository {
  final List<IncidentLog> store = <IncidentLog>[];
  final List<IncidentLog> updates = <IncidentLog>[];
  final List<StreamController<List<IncidentLog>>> _listeners =
      <StreamController<List<IncidentLog>>>[];

  /// Makes the next `watchIncidents()` listener fail, like Firestore refusing
  /// the stream before login.
  bool failOnListen = false;
  int listenCount = 0;

  int createCalls = 0;
  int updateCalls = 0;
  int findCalls = 0;
  int _idCounter = 0;

  /// Makes `createIncident` slow so tests can provoke a race.
  Duration createDelay = Duration.zero;

  List<IncidentLog> _snapshot() {
    final sorted = List<IncidentLog>.of(store)
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    return List<IncidentLog>.unmodifiable(sorted);
  }

  void _emit() {
    for (final controller in List<StreamController<List<IncidentLog>>>.of(
      _listeners,
    )) {
      controller.add(_snapshot());
    }
  }

  @override
  Stream<List<IncidentLog>> watchIncidents() {
    late StreamController<List<IncidentLog>> controller;
    controller = StreamController<List<IncidentLog>>(
      onListen: () {
        listenCount++;
        _listeners.add(controller);
        if (failOnListen) {
          controller.addError(StateError('permission-denied'));
        } else {
          controller.add(_snapshot());
        }
      },
      onCancel: () {
        _listeners.remove(controller);
      },
    );
    return controller.stream;
  }

  @override
  Future<IncidentLog?> findActiveIncident(String roomId) async {
    findCalls++;
    for (final incident in store) {
      if (incident.roomId == roomId && !incident.isResolved) {
        return incident;
      }
    }
    return null;
  }

  @override
  String newIncidentId() => 'INC-${++_idCounter}';

  @override
  Future<void> createIncident(IncidentLog log) async {
    createCalls++;
    if (createDelay > Duration.zero) {
      await Future<void>.delayed(createDelay);
    }
    store.add(log);
    _emit();
  }

  @override
  Future<void> updateIncident(IncidentLog log) async {
    updateCalls++;
    updates.add(log);
    final index = store.indexWhere((i) => i.incidentId == log.incidentId);
    if (index >= 0) {
      store[index] = log;
    } else {
      store.add(log);
    }
    _emit();
  }
}

class ShownNotification {
  const ShownNotification(this.roomName, this.parameter, this.value, this.unit);

  final String roomName;
  final String parameter;
  final double value;
  final String unit;
}

/// Records alerts instead of touching the Android plugin.
class FakeNotificationService implements INotificationService {
  final List<ShownNotification> shown = <ShownNotification>[];
  bool shouldFail = false;

  @override
  Future<void> init() async {}

  @override
  Future<void> showBreachNotification({
    required String roomName,
    required String parameter,
    required double value,
    String unit = '',
  }) async {
    if (shouldFail) {
      throw StateError('notifications disabled');
    }
    shown.add(ShownNotification(roomName, parameter, value, unit));
  }
}

const ColdRoom roomA = ColdRoom(
  roomId: 'room-a',
  roomName: 'Room A',
  targetStorageType: 'Leafy Greens',
);

const ColdRoom roomB = ColdRoom(
  roomId: 'room-b',
  roomName: 'Room B',
  targetStorageType: 'Meat',
);

final DateTime t0 = DateTime(2026, 12, 20, 6, 0);

/// Builds a reading; the defaults are all inside the default safe limits.
TelemetryReading makeReading({
  String roomId = 'room-a',
  double? temp = 2.5,
  double? humidity = 90.0,
  double? ethylene = 1.0,
  double? ammonia = 1.0,
  DateTime? at,
}) {
  return TelemetryReading(
    readingId: 'r-${(at ?? t0).millisecondsSinceEpoch}',
    roomId: roomId,
    temperatureCelsius: temp,
    humidityRh: humidity,
    ethylenePpm: ethylene,
    ammoniaPpm: ammonia,
    timestamp: at ?? t0,
  );
}

IncidentLog makeIncident({
  String id = 'INC-1',
  String status = IncidentStatus.open,
  String roomId = 'room-a',
  String roomName = 'Room A',
  String parameter = 'Temperature',
  double peak = 6.5,
  String? summary,
  int minutes = 0,
  DateTime? start,
  String? acknowledgedBy,
}) {
  return IncidentLog(
    incidentId: id,
    roomId: roomId,
    roomName: roomName,
    breachedParameter: parameter,
    peakValue: peak,
    breachSummary: summary,
    durationMinutes: minutes,
    status: status,
    startTime: start ?? t0,
    acknowledgedBy: acknowledgedBy,
  );
}
