// [AI-assisted] Generated with Gemini for FG-ICSD FEFO module.
// Requirements: FR-12, FR-SUS-01, NFR-SUS-02 (WCAG 2.2 AA)
// Widget test for UI-06 FefoQueueScreen at 200% textScaleFactor.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:fresh_guard/models/inventory_batch.dart';
import 'package:fresh_guard/providers/fefo_provider.dart';
import 'package:fresh_guard/repositories/batch_repository.dart';
import 'package:fresh_guard/screens/fefo_queue_screen.dart';

class MockBatchRepository extends Mock implements IBatchRepository {}

void main() {
  testWidgets(
    'UI-06: renders rank badge, stress chip, CratesSavedBanner, disables auditor controls, zero overflow at 2.0 text scale',
    (WidgetTester tester) async {
      final mockRepo = MockBatchRepository();
      final activeCtrl = StreamController<List<InventoryBatch>>.broadcast();
      final historyCtrl = StreamController<List<InventoryBatch>>.broadcast();

      when(() => mockRepo.watchActiveBatches())
          .thenAnswer((_) => activeCtrl.stream);
      when(() => mockRepo.watchDispatchedHistory())
          .thenAnswer((_) => historyCtrl.stream);

      final provider = FefoProvider(
        repo: mockRepo,
        getCurrentUserId: () => 'auditor-001',
        getCurrentUserRole: () => 'auditor',
      );
      provider.startListening();

      activeCtrl.add([
        InventoryBatch(
          batchId: 'b-104',
          batchCode: '#B-104',
          produceName: 'Spinach',
          quantityCrates: 20,
          roomId: 'room-a',
          arrivalDate: DateTime.now().subtract(const Duration(days: 1)),
          initialExpiryDate: DateTime.now().add(const Duration(hours: 20)),
          effectiveExpiryDate: DateTime.now().add(const Duration(hours: 14)),
          stressPenaltyHours: 6,
          isStressed: true,
        ),
      ]);
      historyCtrl.add([
        InventoryBatch(
          batchId: 'b-saved',
          batchCode: '#B-099',
          produceName: 'Kale',
          quantityCrates: 142,
          roomId: 'room-a',
          arrivalDate: DateTime.now().subtract(const Duration(days: 4)),
          initialExpiryDate: DateTime.now().add(const Duration(hours: 10)),
          effectiveExpiryDate: DateTime.now().add(const Duration(hours: 4)),
          stressPenaltyHours: 6,
          isStressed: true,
          savedFromBreach: true,
          dispatchStatus: 'Dispatched',
          dispatchedBy: 'staff-001',
          dispatchedAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
      ]);

      await tester.pumpWidget(
        ChangeNotifierProvider<FefoProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: FefoQueueScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify banner, rank badge, and BR-03 stress chip
      expect(find.text('142 Crates Saved'), findsOneWidget);
      expect(find.text('SDG 12.3'), findsOneWidget);
      expect(find.text('PRIORITY #1 - DISPATCH NEXT'), findsOneWidget);
      expect(find.text('STRESS PENALTY: -6h (BR-03)'), findsOneWidget);

      // Verify Register and Dispatch buttons are disabled for auditor
      final dispatchBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'DISPATCH #B-104 BATCH →'),
      );
      expect(dispatchBtn.onPressed, isNull);

      final registerBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Register'),
      );
      expect(registerBtn.onPressed, isNull);

      // Verify zero layout overflow errors at 200% text scaling
      expect(tester.takeException(), isNull);

      provider.dispose();
      await activeCtrl.close();
      await historyCtrl.close();
    },
  );
}
