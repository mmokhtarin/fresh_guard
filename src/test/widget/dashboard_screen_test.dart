// Requirements: FR-04, FR-05, FR-06, NFR-SUS-01, NFR-SUS-02 | Test Cases: TC-07 to TC-12, SUS-T02, SUS-T03
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:fresh_guard/core/theme/app_theme.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/models/telemetry_reading.dart';
import 'package:fresh_guard/providers/facility_provider.dart';
import 'package:fresh_guard/providers/telemetry_provider.dart';
import 'package:fresh_guard/repositories/room_repository.dart';
import 'package:fresh_guard/repositories/telemetry_repository.dart';
import 'package:fresh_guard/screens/dashboard_screen.dart';

class MockRoomRepository extends Mock implements IRoomRepository {}

class MockTelemetryRepository extends Mock implements ITelemetryRepository {}

void main() {
  late MockRoomRepository mockRoomRepo;
  late MockTelemetryRepository mockTelemetryRepo;
  late StreamController<List<ColdRoom>> roomsController;
  late StreamController<TelemetryReading?> roomAController;
  late StreamController<TelemetryReading?> roomBController;

  const roomA = ColdRoom(
    roomId: 'room_a',
    roomName: 'Room A',
    targetStorageType: 'Leafy Greens',
    minTempCelsius: 0.5,
    maxTempCelsius: 4.0,
    minHumidityRh: 85.0,
    maxHumidityRh: 95.0,
    maxEthylenePpm: 5.0,
    maxAmmoniaPpm: 2.0,
    expectedDutyCyclePct: 65.0,
  );

  const roomB = ColdRoom(
    roomId: 'room_b',
    roomName: 'Room B',
    targetStorageType: 'Apples',
    minTempCelsius: 0.5,
    maxTempCelsius: 4.0,
    minHumidityRh: 85.0,
    maxHumidityRh: 95.0,
    maxEthylenePpm: 5.0,
    maxAmmoniaPpm: 2.0,
    expectedDutyCyclePct: 60.0,
  );

  setUp(() {
    mockRoomRepo = MockRoomRepository();
    mockTelemetryRepo = MockTelemetryRepository();
    roomsController = StreamController<List<ColdRoom>>.broadcast();
    roomAController = StreamController<TelemetryReading?>.broadcast();
    roomBController = StreamController<TelemetryReading?>.broadcast();

    when(() => mockRoomRepo.watchRooms())
        .thenAnswer((_) => roomsController.stream);
    when(() => mockTelemetryRepo.watchLatestReading('room_a'))
        .thenAnswer((_) => roomAController.stream);
    when(() => mockTelemetryRepo.watchLatestReading('room_b'))
        .thenAnswer((_) => roomBController.stream);
  });

  tearDown(() async {
    await roomsController.close();
    await roomAController.close();
    await roomBController.close();
  });

  Widget buildTestApp({double textScale = 1.0}) {
    final facilityProvider = FacilityProvider(mockRoomRepo)..startListening();
    final telemetryProvider = TelemetryProvider(mockTelemetryRepo);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: facilityProvider),
        ChangeNotifierProvider.value(value: telemetryProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const DashboardScreen(),
      ),
    );
  }

  group(
    'UI-03 DashboardScreen Widget Tests (FR-04 to FR-06, SUS-T02, SUS-T03)',
    () {
      testWidgets(
        'Renders all 4 sensor cards and switches to ZONE CRITICAL on breach',
        (tester) async {
          await tester.pumpWidget(buildTestApp());
          roomsController.add([roomA, roomB]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          roomAController.add(
            TelemetryReading(
              readingId: 't1',
              roomId: 'room_a',
              temperatureCelsius: 6.8,
              humidityRh: 88.0,
              ethylenePpm: 12.4,
              ammoniaPpm: 0.8,
              compressorDutyCyclePct: 65.0,
              timestamp: DateTime(2026, 12, 15, 10, 0),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.text('Telemetry Dashboard'), findsOneWidget);
          expect(find.text('ZONE CRITICAL'), findsOneWidget);
          expect(find.text('Temperature'), findsOneWidget);
          expect(find.text('Humidity'), findsOneWidget);
          expect(find.text('Ethylene (C₂H₄)'), findsOneWidget);
          expect(find.textContaining('Ammonia'), findsWidgets);
        },
      );

      testWidgets(
        'Tapping Room B chip switches active room filter (FR-06 / TC-11)',
        (tester) async {
          await tester.pumpWidget(buildTestApp());
          roomsController.add([roomA, roomB]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          await tester.tap(find.text('Room B'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.text('ZONE STATUS · ROOM B'), findsOneWidget);
        },
      );

      testWidgets(
        'SUS-T03: Holds layout at 200% text scaling with zero overflow',
        (tester) async {
          await tester.pumpWidget(buildTestApp(textScale: 2.0));
          roomsController.add([roomA, roomB]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          roomAController.add(
            TelemetryReading(
              readingId: 't2',
              roomId: 'room_a',
              temperatureCelsius: 2.5,
              humidityRh: 90.0,
              ethylenePpm: 1.0,
              ammoniaPpm: 0.4,
              compressorDutyCyclePct: 65.0,
              timestamp: DateTime(2026, 12, 15, 10, 5),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
