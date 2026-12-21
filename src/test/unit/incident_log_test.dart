// Requirements: FR-07, FR-08, FR-09 | Unit tests (no live Firebase).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/models/incident_log.dart';
import 'package:fresh_guard/repositories/incident_repository.dart';

import '../helpers/incident_fakes.dart';

void main() {
  group('IncidentLog model', () {
    test('headline matches the FR-08 alert text (TC-15)', () {
      expect(
        breachHeadline('Room A', 'Ethylene', 12.4, 'ppm'),
        'CRITICAL: Room A Ethylene 12.4 ppm',
      );
      final log = makeIncident(parameter: 'Ethylene, Temperature', peak: 12.4);
      expect(log.headline, 'CRITICAL: Room A Ethylene 12.4 ppm');
    });

    test('toJson then fromJson keeps every field', () {
      final original = IncidentLog(
        incidentId: 'INC-9',
        roomId: 'room-a',
        roomName: 'Room A',
        breachedParameter: 'Temperature, Ethylene',
        peakValue: 6.8,
        breachSummary: 'Temp 6.8°C (Max 4.0°C)',
        durationMinutes: 15,
        status: IncidentStatus.acknowledged,
        startTime: t0,
        acknowledgedBy: 'operator-104',
        acknowledgedAt: t0.add(const Duration(minutes: 3)),
        resolvedAt: t0.add(const Duration(minutes: 20)),
        aiRootCause: 'Compressor stall',
        aiRiskLevel: 'Critical',
        aiContainmentSteps: const ['Check relay', 'Vent room'],
        aiFeedbackRating: 'helpful',
      );
      final copy = IncidentLog.fromJson(original.toJson(), 'INC-9');
      expect(copy.roomName, 'Room A');
      expect(copy.breachedParameter, 'Temperature, Ethylene');
      expect(copy.peakValue, 6.8);
      expect(copy.breachSummary, 'Temp 6.8°C (Max 4.0°C)');
      expect(copy.durationMinutes, 15);
      expect(copy.status, IncidentStatus.acknowledged);
      expect(copy.startTime, t0);
      expect(copy.acknowledgedBy, 'operator-104');
      expect(copy.acknowledgedAt, t0.add(const Duration(minutes: 3)));
      expect(copy.resolvedAt, t0.add(const Duration(minutes: 20)));
      expect(copy.aiContainmentSteps, ['Check relay', 'Vent room']);
      expect(copy.aiFeedbackRating, 'helpful');
    });

    test('fromJson survives missing and malformed fields', () {
      final log = IncidentLog.fromJson({
        'peakValue': 'abc',
        'durationMinutes': null,
      }, 'INC-X');
      expect(log.status, IncidentStatus.open);
      expect(log.peakValue, 0.0);
      expect(log.durationMinutes, 0);
      expect(log.aiContainmentSteps, isEmpty);
    });

    test('displayCode keeps INC- ids and shortens Firestore ids', () {
      expect(makeIncident(id: 'INC-8').displayCode, '#INC-8');
      expect(makeIncident(id: 'aB3xK9pQ7z').displayCode, '#INC-PQ7Z');
      expect(makeIncident(id: 'ab').displayCode, '#INC-AB');
    });

    test('title lists short sensor names, primary first', () {
      expect(
        makeIncident(parameter: 'Temperature, Ethylene').title,
        'Room A: Temp & C2H4 Breach',
      );
      expect(makeIncident(parameter: 'Ammonia').title, 'Room A: NH3 Breach');
    });

    test('penaltyHours follows BR-03: 6 h per full 15 minutes', () {
      expect(makeIncident(minutes: 14).penaltyHours, 0);
      expect(makeIncident(minutes: 15).penaltyHours, 6);
      expect(makeIncident(minutes: 31).penaltyHours, 12);
    });

    test('detailLine uses the summary, or the peak for old incidents', () {
      expect(
        makeIncident(summary: 'Temp 6.8°C (Max 4.0°C)').detailLine,
        'Temp 6.8°C (Max 4.0°C)',
      );
      expect(makeIncident(peak: 6.8).detailLine, 'Temp 6.8 °C');
    });

    test('summarizeBreaches formats upper and lower limits', () {
      const high = BreachedParameter(
        name: 'Temperature',
        value: 6.8,
        limit: 4.0,
        isUpperLimit: true,
      );
      const low = BreachedParameter(
        name: 'Humidity',
        value: 70.0,
        limit: 85.0,
        isUpperLimit: false,
      );
      expect(high.summary, 'Temp 6.8°C (Max 4.0°C)');
      expect(low.summary, 'Humidity 70.0%RH (Min 85.0%RH)');
      expect(
        summarizeBreaches([high, low]),
        '${high.summary} · ${low.summary}',
      );
    });

    test('copyWith changes only the requested fields', () {
      final log = makeIncident(peak: 6.5);
      final updated = log.copyWith(
        peakValue: 7.2,
        status: IncidentStatus.acknowledged,
      );
      expect(updated.peakValue, 7.2);
      expect(updated.status, IncidentStatus.acknowledged);
      expect(updated.incidentId, log.incidentId);
      expect(updated.roomName, log.roomName);
      expect(updated.startTime, log.startTime);
    });
  });

  group('buildIncidentPayload (Firestore write map)', () {
    test('drops null and empty fields so AI results are never erased', () {
      final data = buildIncidentPayload(makeIncident());
      expect(data.containsKey('aiRootCause'), isFalse);
      expect(data.containsKey('aiContainmentSteps'), isFalse);
      expect(data.containsKey('acknowledgedBy'), isFalse);
      expect(data['status'], 'Open');
    });

    test('stores dates as Firestore Timestamps', () {
      final data = buildIncidentPayload(
        makeIncident(
          status: IncidentStatus.acknowledged,
          acknowledgedBy: 'u1',
        ).copyWith(acknowledgedAt: t0),
      );
      expect(data['startTime'], isA<Timestamp>());
      expect(data['acknowledgedAt'], isA<Timestamp>());
    });
  });
}
