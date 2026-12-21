import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/models/app_user.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/providers/auth_provider.dart';
import 'package:fresh_guard/providers/facility_provider.dart';
import 'package:fresh_guard/repositories/auth_repository.dart';
import 'package:fresh_guard/repositories/room_repository.dart';
import 'package:fresh_guard/screens/login_screen.dart';
import 'package:fresh_guard/screens/room_setup_screen.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockAuthRepository extends Mock implements IAuthRepository {}

class MockRoomRepository extends Mock implements IRoomRepository {}

void main() {
  late MockAuthRepository mockAuthRepo;
  late MockRoomRepository mockRoomRepo;

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    mockRoomRepo = MockRoomRepository();
  });

  testWidgets('UI-01 renders Facility Sign In and validates empty email', (
    WidgetTester tester,
  ) async {
    final authProvider = AuthProvider(mockAuthRepo);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: authProvider,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Facility Sign In'), findsOneWidget);
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pump();

    expect(find.byKey(const Key('login_error_text')), findsOneWidget);
  });

  testWidgets('UI-02 hides edit buttons for Warehouse Operator (BR-01)', (
    WidgetTester tester,
  ) async {
    final operatorUser = AppUser(
      userId: 'u-op',
      fullName: 'Operator',
      email: 'operator@freshguard.com',
      role: 'operator',
      createdAt: DateTime(2026, 10, 1),
    );
    when(() => mockAuthRepo.signIn(any(), any()))
        .thenAnswer((_) async => operatorUser);
    when(() => mockRoomRepo.watchRooms()).thenAnswer(
      (_) => Stream.value(const [
        ColdRoom(
          roomId: 'room-a',
          roomName: 'Chiller Room A',
          targetStorageType: 'Leafy Greens',
        ),
      ]),
    );

    final authProvider = AuthProvider(mockAuthRepo);
    await authProvider.login('operator@freshguard.com', 'FreshGuard123!');
    final facilityProvider = FacilityProvider(mockRoomRepo)..startListening();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: facilityProvider),
        ],
        child: const MaterialApp(home: RoomSetupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add_room_button')), findsNothing);
    expect(find.byKey(const Key('update_thresholds_button')), findsNothing);
    expect(find.textContaining('View-only mode'), findsOneWidget);
  });

  testWidgets(
    'UI-02 shows New Room and Update Thresholds for Facility Manager',
    (WidgetTester tester) async {
      final managerUser = AppUser(
        userId: 'u-mgr',
        fullName: 'Manager',
        email: 'manager@freshguard.com',
        role: 'manager',
        createdAt: DateTime(2026, 10, 1),
      );
      when(() => mockAuthRepo.signIn(any(), any()))
          .thenAnswer((_) async => managerUser);
      when(() => mockRoomRepo.watchRooms()).thenAnswer(
        (_) => Stream.value(const [
          ColdRoom(
            roomId: 'room-a',
            roomName: 'Chiller Room A',
            targetStorageType: 'Leafy Greens',
          ),
        ]),
      );

      final authProvider = AuthProvider(mockAuthRepo);
      await authProvider.login('manager@freshguard.com', 'FreshGuard123!');
      final facilityProvider = FacilityProvider(mockRoomRepo)..startListening();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: facilityProvider),
          ],
          child: const MaterialApp(home: RoomSetupScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('add_room_button')), findsOneWidget);
      expect(find.byKey(const Key('update_thresholds_button')), findsOneWidget);
    },
  );
}
