// Requirements: FR-07, FR-08, FR-09 | Business Rules: BR-01, BR-02
// Unit tests for IncidentProvider (no live Firebase): TC-13 to TC-18 plus
// de-duplication and auto-resolve.
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/models/incident_log.dart';
import 'package:fresh_guard/providers/incident_provider.dart';

import '../helpers/incident_fakes.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeIncidentRepository repo;
  late FakeNotificationService notifier;
  late IncidentProvider provider;

  setUp(() {
    repo = FakeIncidentRepository();
    notifier = FakeNotificationService();
    provider = IncidentProvider(
      repository: repo,
      notificationService: notifier,
      clock: () => t0,
    )..startListening();
  });

  tearDown(() => provider.dispose());

  group('detectBreaches (FR-07)', () {
    test('returns nothing when every sensor is inside its limits', () {
      expect(detectBreaches(makeReading(), roomA), isEmpty);
    });

    test('flags temperature above max and below min', () {
      final high = detectBreaches(makeReading(temp: 6.5), roomA);
      expect(high.single.name, 'Temperature');
      expect(high.single.isUpperLimit, isTrue);

      final low = detectBreaches(makeReading(temp: -3.0), roomA);
      expect(low.single.isUpperLimit, isFalse);
      expect(low.single.limit, 0.0);
    });

    test('reports several breached sensors, temperature first', () {
      final result = detectBreaches(
        makeReading(temp: 6.8, ethylene: 12.4),
        roomA,
      );
      expect(result.map((b) => b.name), ['Temperature', 'Ethylene']);
    });

    test('ignores a missing sensor value instead of crashing (TC-08)', () {
      expect(detectBreaches(makeReading(ammonia: null), roomA), isEmpty);
    });
  });

  group('TC-13 to TC-15: breach detection and alert dispatch', () {
    test('TC-13: maxTemp 4.0 C and a 6.5 C reading flags a Critical breach in under 1.5 s', () async {
      final stopwatch = Stopwatch()..start();
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      stopwatch.stop();
      await settle();

      expect(stopwatch.elapsedMilliseconds, lessThan(1500));
      expect(repo.createCalls, 1);
      final incident = repo.store.single;
      expect(incident.status, IncidentStatus.open);
      expect(incident.breachedParameter, 'Temperature');
      expect(incident.peakValue, 6.5);
      expect(provider.activeCriticalAlert?.incidentId, incident.incidentId);
      expect(provider.openCount, 1);
    });

    test('TC-14: a second reading of 6.6 C updates the open incident, no duplicate log', () async {
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await provider.evaluateBreach(
        makeReading(temp: 6.6, at: t0.add(const Duration(seconds: 10))),
        roomA,
      );

      expect(repo.createCalls, 1);
      expect(repo.updateCalls, 1);
      expect(repo.store, hasLength(1));
      expect(repo.store.single.peakValue, 6.6);
      expect(notifier.shown, hasLength(1));
    });

    test('TC-15: ethylene 12.4 ppm raises one push alert with the CRITICAL headline', () async {
      await provider.evaluateBreach(makeReading(ethylene: 12.4), roomA);
      await settle();

      expect(notifier.shown, hasLength(1));
      final alert = notifier.shown.single;
      expect(alert.roomName, 'Room A');
      expect(alert.parameter, 'Ethylene');
      expect(alert.value, 12.4);
      expect(alert.unit, 'ppm');
      expect(
        provider.activeCriticalAlert?.headline,
        'CRITICAL: Room A Ethylene 12.4 ppm',
      );
    });

    test('the incident stores every breached sensor with its limit', () async {
      await provider.evaluateBreach(
        makeReading(temp: 6.8, ethylene: 12.4),
        roomA,
      );

      final incident = repo.store.single;
      expect(incident.breachedParameter, 'Temperature, Ethylene');
      expect(
        incident.breachSummary,
        'Temp 6.8°C (Max 4.0°C) · C2H4 12.4 ppm (Max 5.0 ppm)',
      );
    });

    test('FR-08 exception: the incident is still created when OS notifications fail', () async {
      notifier.shouldFail = true;
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      expect(repo.createCalls, 1);
    });

    test('no breach means no incident and no alert', () async {
      await provider.evaluateBreach(makeReading(), roomA);
      expect(repo.createCalls, 0);
      expect(notifier.shown, isEmpty);
    });
  });

  group('Dedup: no duplicate incidents or alerts (FR-07 step 3)', () {
    test(
      'Dedup-01: two readings in quick succession create only one incident',
      () async {
        repo.createDelay = const Duration(milliseconds: 20);
        final first = provider.evaluateBreach(makeReading(temp: 6.5), roomA);
        final second = provider.evaluateBreach(
          makeReading(temp: 6.7, at: t0.add(const Duration(seconds: 1))),
          roomA,
        );
        await Future.wait([first, second]);

        expect(repo.createCalls, 1);
        expect(repo.store, hasLength(1));
        expect(repo.store.single.peakValue, 6.7);
        expect(notifier.shown, hasLength(1));
      },
    );

    test(
      'Dedup-02: an acknowledged incident is not duplicated by new readings',
      () async {
        await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
        await settle();
        await provider.acknowledgeIncident(
          repo.store.single.incidentId,
          'op-1',
        );
        await provider.evaluateBreach(
          makeReading(temp: 6.9, at: t0.add(const Duration(minutes: 2))),
          roomA,
        );

        expect(repo.createCalls, 1);
        expect(repo.store.single.status, IncidentStatus.acknowledged);
        expect(notifier.shown, hasLength(1));
      },
    );

    test('Dedup-03: different rooms get separate incidents', () async {
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await provider.evaluateBreach(
        makeReading(roomId: 'room-b', temp: 7.0),
        roomB,
      );
      expect(repo.createCalls, 2);
    });

    test(
      'Dedup-04: an unchanged breached reading does not write again',
      () async {
        await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
        await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
        expect(repo.updateCalls, 0);
      },
    );

    test('Dedup-05: the server is asked about a room only once', () async {
      await provider.evaluateBreach(makeReading(), roomA);
      await provider.evaluateBreach(makeReading(), roomA);
      expect(repo.findCalls, 1);
    });
  });

  group('TC-17: acknowledgement audit log (FR-09)', () {
    test('TC-17: acknowledging stores operator id and timestamp', () async {
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await settle();

      await provider.acknowledgeIncident(
        repo.store.single.incidentId,
        'operator-104',
      );

      final incident = repo.store.single;
      expect(incident.status, IncidentStatus.acknowledged);
      expect(incident.acknowledgedBy, 'operator-104');
      expect(incident.acknowledgedAt, t0);
    });

    test('a second acknowledgement cannot overwrite the first', () async {
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await settle();
      final id = repo.store.single.incidentId;

      await provider.acknowledgeIncident(id, 'operator-104');
      await provider.acknowledgeIncident(id, 'manager-1');

      expect(repo.store.single.acknowledgedBy, 'operator-104');
    });

    test('acknowledging an unknown incident does nothing', () async {
      await provider.acknowledgeIncident('does-not-exist', 'operator-104');
      expect(repo.updateCalls, 0);
    });
  });

  group('FR-07 exception: auto-resolve when readings return to normal', () {
    test(
      'a normal reading resolves the incident and keeps the audit record',
      () async {
        await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
        final recovery = t0.add(const Duration(minutes: 20));
        await provider.evaluateBreach(makeReading(at: recovery), roomA);

        expect(repo.store, hasLength(1));
        final incident = repo.store.single;
        expect(incident.status, IncidentStatus.resolved);
        expect(incident.resolvedAt, recovery);
        expect(incident.durationMinutes, 20);
      },
    );

    test('a new breach after recovery opens a fresh incident', () async {
      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await provider.evaluateBreach(
        makeReading(at: t0.add(const Duration(minutes: 5))),
        roomA,
      );
      await provider.evaluateBreach(
        makeReading(temp: 6.5, at: t0.add(const Duration(minutes: 30))),
        roomA,
      );
      expect(repo.createCalls, 2);
    });
  });

  group('FEFO hook (FR-11)', () {
    test('reports the breach duration as it grows', () async {
      final reported = <String>[];
      provider.onBreachDurationUpdated = (roomId, minutes) {
        reported.add('$roomId:$minutes');
      };

      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await provider.evaluateBreach(
        makeReading(temp: 6.5, at: t0.add(const Duration(minutes: 16))),
        roomA,
      );

      expect(reported, ['room-a:16']);
    });

    test('a failing FEFO callback does not break incident handling', () async {
      provider.onBreachDurationUpdated = (roomId, minutes) {
        throw StateError('fefo offline');
      };

      await provider.evaluateBreach(makeReading(temp: 6.5), roomA);
      await provider.evaluateBreach(
        makeReading(temp: 6.5, at: t0.add(const Duration(minutes: 16))),
        roomA,
      );

      expect(repo.store.single.durationMinutes, 16);
    });
  });

  group('audit log stream (FR-09)', () {
    test('startListening is idempotent and recovers after an error', () async {
      final failing = FakeIncidentRepository()..failOnListen = true;
      final other = IncidentProvider(
        repository: failing,
        notificationService: FakeNotificationService(),
      )..startListening();
      addTearDown(other.dispose);
      await settle();
      expect(other.errorMessage, isNotNull);

      failing.failOnListen = false;
      other.startListening();
      await settle();
      expect(other.errorMessage, isNull);
      expect(failing.listenCount, 2);

      other.startListening();
      await settle();
      expect(failing.listenCount, 2);
    });

    test('unresolvedCount counts Open and Acknowledged incidents', () async {
      repo.store.addAll([
        makeIncident(id: 'A'),
        makeIncident(id: 'B', status: IncidentStatus.acknowledged),
        makeIncident(id: 'C', status: IncidentStatus.resolved),
      ]);
      final fresh = IncidentProvider(
        repository: repo,
        notificationService: notifier,
      )..startListening();
      addTearDown(fresh.dispose);
      await settle();

      expect(fresh.unresolvedCount, 2);
      expect(fresh.openCount, 1);
    });
  });
}
