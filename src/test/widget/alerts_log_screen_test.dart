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
  when(() => authRepo.signIn(any(), any()))
      .thenAnswer((_) async => _user('operator-104', role));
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

    expect(find.text('Breach Alerts & Logs'), findsOneWidget);
    expect(find.text('Persistent 12-Month Compliance Audit'), findsOneWidget);
    expect(find.textContaining('No incidents recorded'), findsOneWidget);
    expect(find.text('0 ACTIVE'), findsOneWidget);
  });

  testWidgets('pins an open breach and lists the history', (tester) async {
    final repo = FakeIncidentRepository()
      ..store.addAll([
        makeIncident(
          parameter: 'Temperature',
          peak: 6.8,
          minutes: 15,
          summary: 'Temp 6.8°C (Max 4.0°C)',
        ),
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

    // Pinned banner (Hi-Fi UI-04) plus the same incident in the history.
    expect(find.text('CRITICAL BREACH · #INC-1'), findsOneWidget);
    expect(find.text('Room A: Temp Breach'), findsNWidgets(2));
    expect(find.text('Temp 6.8°C (Max 4.0°C)'), findsOneWidget);
    expect(find.text('Duration: 15 min (-6h FEFO penalty)'), findsOneWidget);
    expect(find.text('Pending staff'), findsOneWidget);
    expect(find.text('INCIDENT AUDIT HISTORY'), findsOneWidget);
    expect(find.text('Latest 2 records'), findsOneWidget);
    expect(find.text('Peak: 7.1 ppm · 0 min'), findsOneWidget);
    expect(find.text('By: operator --'), findsOneWidget);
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
    await _pumpScreen(tester, repo, role: 'auditor', onRunAiDiagnosis: (_) {});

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
}
