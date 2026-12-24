import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/models/diagnostic_report.dart';
import 'package:fresh_guard/models/telemetry_reading.dart';
import 'package:fresh_guard/providers/diagnostic_provider.dart';
import 'package:fresh_guard/screens/ai_diagnostic_screen.dart';
import 'package:fresh_guard/services/diagnostic_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockDiagnosticService extends Mock implements IDiagnosticService {}

void main() {
  late ColdRoom testRoom;
  late TelemetryReading ethyleneBreachReading;
  late TelemetryReading nominalReading;
  late MockDiagnosticService mockService;

  setUp(() {
    mockService = MockDiagnosticService();

    testRoom = const ColdRoom(
      roomId: 'room-01',
      roomName: 'Chiller A',
      targetStorageType: 'Leafy Greens',
      minTempCelsius: 0.0,
      maxTempCelsius: 4.0,
      minHumidityRh: 85.0,
      maxHumidityRh: 95.0,
      maxEthylenePpm: 5.0,
      maxAmmoniaPpm: 2.0,
      expectedDutyCyclePct: 65.0,
      currentStatus: 'Critical',
    );

    ethyleneBreachReading = TelemetryReading(
      readingId: 'r1',
      roomId: 'room-01',
      temperatureCelsius: 2.5,
      humidityRh: 90.0,
      ethylenePpm: 8.5,
      ammoniaPpm: 0.5,
      compressorDutyCyclePct: 60.0,
      timestamp: DateTime(2026, 12, 23),
    );

    nominalReading = TelemetryReading(
      readingId: 'r4',
      roomId: 'room-01',
      temperatureCelsius: 2.0,
      humidityRh: 90.0,
      ethylenePpm: 1.0,
      ammoniaPpm: 0.2,
      compressorDutyCyclePct: 55.0,
      timestamp: DateTime(2026, 12, 23),
    );
  });

  group('DiagnosticProvider & AiDiagnosticScreen UI-05 (TC-33a to TC-33c)', () {
    test('Provider updates report and handles feedback state', () async {
      const sampleReport = DiagnosticReport(
        rootCause: 'Sample root cause',
        spoilageRiskLevel: 'Moderate',
        correctiveSteps: ['Step 1', 'Step 2', 'Step 3'],
        fefoRecommendation: 'Dispatch Batch A first.',
      );

      when(
        () => mockService.requestDiagnosis(ethyleneBreachReading, testRoom, 12),
      ).thenAnswer((_) async => sampleReport);

      final provider = DiagnosticProvider(diagnosticService: mockService);
      await provider.runDiagnosis(ethyleneBreachReading, testRoom, 12);

      expect(provider.isLoading, isFalse);
      expect(provider.currentReport?.rootCause, 'Sample root cause');

      await provider.submitFeedback('inc-01', 'helpful');
      expect(provider.submittedFeedback, 'helpful');
    });

    testWidgets('TC-33a: Renders 4 cards and mandatory safety disclaimer', (
      tester,
    ) async {
      const sampleReport = DiagnosticReport(
        rootCause: 'Trapped ethylene gas detected.',
        spoilageRiskLevel: 'Critical',
        correctiveSteps: ['Run scrubber', 'Ventilate', 'Segregate produce'],
        fefoRecommendation: 'Promote to Priority #1.',
      );

      when(
        () => mockService.requestDiagnosis(ethyleneBreachReading, testRoom, 10),
      ).thenAnswer((_) async => sampleReport);

      final provider = DiagnosticProvider(diagnosticService: mockService);
      await provider.runDiagnosis(ethyleneBreachReading, testRoom, 10);

      await tester.pumpWidget(
        ChangeNotifierProvider<DiagnosticProvider>.value(
          value: provider,
          child: const MaterialApp(home: AiDiagnosticScreen()),
        ),
      );

      expect(find.text('ROOT CAUSE HYPOTHESIS'), findsOneWidget);
      expect(find.text('RECOMMENDED CONTAINMENT STEPS'), findsOneWidget);
      expect(find.text('FEFO DISPATCH RECOMMENDATION'), findsOneWidget);
      expect(
        find.text(
          'AI-generated advisory. Verify equipment and stock physically before disposal.',
        ),
        findsOneWidget,
      );
      expect(find.text('CRITICAL'), findsOneWidget);
    });

    testWidgets(
      'TC-33b: Displays Offline Mode badge when report is from fallback',
      (tester) async {
        const fallbackReport = DiagnosticReport(
          rootCause: 'Offline rule triggered.',
          spoilageRiskLevel: 'Moderate',
          correctiveSteps: ['Check seals'],
          fefoRecommendation: 'Expedite dispatch.',
          isFromFallback: true,
        );

        when(
          () =>
              mockService.requestDiagnosis(ethyleneBreachReading, testRoom, 5),
        ).thenAnswer((_) async => fallbackReport);

        final provider = DiagnosticProvider(diagnosticService: mockService);
        await provider.runDiagnosis(ethyleneBreachReading, testRoom, 5);

        await tester.pumpWidget(
          ChangeNotifierProvider<DiagnosticProvider>.value(
            value: provider,
            child: const MaterialApp(home: AiDiagnosticScreen()),
          ),
        );

        expect(find.text('Offline Local Engine'), findsOneWidget);
        expect(find.text('Offline Mode'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-33c: Operator can tap Helpful and Flag Inaccurate buttons',
      (tester) async {
        const sampleReport = DiagnosticReport(
          rootCause: 'Minor thermal drift.',
          spoilageRiskLevel: 'Low',
          correctiveSteps: ['Verify thermostat'],
          fefoRecommendation: 'Maintain nominal FEFO order.',
        );

        when(() => mockService.requestDiagnosis(nominalReading, testRoom, 5))
            .thenAnswer((_) async => sampleReport);

        final provider = DiagnosticProvider(diagnosticService: mockService);
        await provider.runDiagnosis(nominalReading, testRoom, 5);

        await tester.pumpWidget(
          ChangeNotifierProvider<DiagnosticProvider>.value(
            value: provider,
            child: const MaterialApp(home: AiDiagnosticScreen()),
          ),
        );

        await tester.ensureVisible(find.text('Helpful'));
        await tester.tap(find.text('Helpful'));
        await tester.pump();
        expect(find.text('Thank you! Marked as helpful.'), findsOneWidget);

        await tester.tap(find.text('Flag Inaccurate'));
        await tester.pump();
        expect(
          find.text('Thank you! Flagged for diagnostic review.'),
          findsOneWidget,
        );
      },
    );
  });
}
