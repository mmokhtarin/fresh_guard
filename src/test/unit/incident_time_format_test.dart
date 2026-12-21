// Requirements: FR-09 | UI-04 time labels
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/core/utils/incident_time_format.dart';

void main() {
  group('formatClock', () {
    test('uses a 12-hour clock with AM and PM', () {
      expect(formatClock(DateTime(2026, 12, 20, 6, 5)), '06:05 AM');
      expect(formatClock(DateTime(2026, 12, 20, 18, 17)), '06:17 PM');
    });

    test('handles midnight and noon', () {
      expect(formatClock(DateTime(2026, 12, 20, 0, 0)), '12:00 AM');
      expect(formatClock(DateTime(2026, 12, 20, 12, 30)), '12:30 PM');
    });

    test('returns -- for a missing time', () {
      expect(formatClock(null), '--');
    });
  });

  group('formatIncidentTime', () {
    final now = DateTime(2026, 12, 20, 12, 0);

    test('labels today, yesterday and older dates', () {
      expect(
        formatIncidentTime(DateTime(2026, 12, 20, 6, 5), now: now),
        'Today, 06:05 AM',
      );
      expect(
        formatIncidentTime(DateTime(2026, 12, 19, 18, 15), now: now),
        'Yesterday, 06:15 PM',
      );
      expect(
        formatIncidentTime(DateTime(2026, 10, 22, 6, 10), now: now),
        '22 Oct, 06:10 AM',
      );
    });

    test('returns -- for a missing time', () {
      expect(formatIncidentTime(null, now: now), '--');
    });
  });
}
