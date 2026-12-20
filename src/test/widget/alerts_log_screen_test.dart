// Requirements: FR-07, FR-08, FR-09 | BR-01 | UI-04 widget tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/models/app_user.dart';
import 'package:fresh_guard/models/incident_log.dart';
import 'package:fresh_guard/providers/auth_provider.dart';
import 'package:fresh_guard/providers/incident_provider.dart';
import 'package:fresh_guard/repositories/auth_repository.dart';
import 'package:fresh_guard/screens/alerts_log_screen.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import '../helpers/incident_fakes.dart';

class MockAuthRepository extends Mock implements IAuthRepository {}

AppUser _user(String id, String role) => AppUser(
  userId: id,
  fullName: 'Test $role',
  email: '$role@freshguard.com',
  role: role,
  createdAt: DateTime(2026, 10, 1),
);

Future<void> _pumpScreen(
  WidgetTester tester,
  FakeIncidentRepository repo, {
  required String role,
  void Function(IncidentLog incident)? onRunAiDiagnosis,
}) async {
  final authRepo = MockAuthRepository();
  when(
    () => authRepo.signIn(any(), any()),
  ).thenAnswer((_) async => _user('operator-104', role));
  final auth = AuthProvider(authRepo);
  await auth.login('$role@freshguard.com', 'FreshGuard123!');

  final incidents = IncidentProvider(
    repository: repo,
    notificationService: FakeNotificationService(),
    clock: () => t0,
  )..startListening();
  addTearDown(incidents.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<IncidentProvider>.value(value: incidents),
      ],
      child: MaterialApp(
        home: AlertsLogScreen(onRunAiDiagnosis: onRunAiDiagnosis),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('shows an empty state when there are no incidents', (
    tester,
  ) async {
    await _pumpScreen(tester, FakeIncidentRepository(), role: 'operator');

    expect(find.textContaining('No incidents recorded'), findsOneWidget);
    expect(find.text('0 ACTIVE'), findsOneWidget);
  });

  testWidgets('pins an open breach and lists the history', (tester) async {
    final repo = FakeIncidentRepository()
      ..store.addAll([
        makeIncident(parameter: 'Temperature', peak: 6.8),
        makeIncident(
          id: 'INC-0',
          status: IncidentStatus.acknowledged,
          roomId: 'room-b',
          roomName: 'Room B',
          parameter: 'Ammonia',
          peak: 7.1,
          start: t0.subtract(const Duration(days: 1)),
          acknowledgedBy: 'operator-104',
        ),
      ]);
    await _pumpScreen(tester, repo, role: 'operator');

    expect(find.text('CRITICAL: Room A Temperature 6.8 °C'), findsOneWidget);
    expect(find.text('INCIDENT AUDIT HISTORY'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('ACKNOWLEDGED'), findsOneWidget);
    expect(find.text('2 ACTIVE'), findsOneWidget);
  });

  testWidgets('TC-17: Operator taps Acknowledge and the log records it', (
    tester,
  ) async {
    final repo = FakeIncidentRepository()..store.add(makeIncident());
    await _pumpScreen(tester, repo, role: 'operator');

    await tester.tap(find.text('Acknowledge'));
    await tester.pump();

    expect(repo.store.single.status, IncidentStatus.acknowledged);
    expect(repo.store.single.acknowledgedBy, 'operator-104');
  });

  testWidgets('TC-18: Auditor sees every log but cannot acknowledge', (
    tester,
  ) async {
    final repo = FakeIncidentRepository()
      ..store.addAll([
        makeIncident(),
        makeIncident(
          id: 'INC-0',
          status: IncidentStatus.resolved,
          roomId: 'room-b',
          roomName: 'Room B',
          start: t0.subtract(const Duration(days: 2)),
        ),
      ]);
    await _pumpScreen(
      tester,
      repo,
      role: 'auditor',
      onRunAiDiagnosis: (_) {},
    );

    expect(find.textContaining('Room A'), findsWidgets);
    expect(find.textContaining('Room B'), findsWidgets);
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Acknowledge'),
    );
    expect(button.onPressed, isNull);
    expect(find.text('Run AI Diagnosis'), findsNothing);
  });

  testWidgets('TC-16: Run AI Diagnosis passes the incident on', (tester) async {
    IncidentLog? opened;
    final repo = FakeIncidentRepository()
      ..store.add(makeIncident(parameter: 'Ethylene', peak: 12.4));
    await _pumpScreen(
      tester,
      repo,
      role: 'manager',
      onRunAiDiagnosis: (incident) => opened = incident,
    );

    await tester.tap(find.text('Run AI Diagnosis'));

    expect(opened?.roomId, 'room-a');
    expect(opened?.peakValue, 12.4);
  });

  test('formatIncidentTime labels today, yesterday and older dates', () {
    final now = DateTime(2026, 12, 20, 12, 0);
    expect(
      formatIncidentTime(DateTime(2026, 12, 20, 6, 5), now: now),
      'Today, 06:05',
    );
    expect(
      formatIncidentTime(DateTime(2026, 12, 19, 18, 15), now: now),
      'Yesterday, 18:15',
    );
    expect(
      formatIncidentTime(DateTime(2026, 10, 22, 6, 19), now: now),
      '22 Oct, 06:19',
    );
    expect(formatIncidentTime(null, now: now), '--');
  });
}
