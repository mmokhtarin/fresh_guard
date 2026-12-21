import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/core/errors/app_exceptions.dart';
import 'package:fresh_guard/models/app_user.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/providers/auth_provider.dart';
import 'package:fresh_guard/providers/facility_provider.dart';
import 'package:fresh_guard/repositories/auth_repository.dart';
import 'package:fresh_guard/repositories/room_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements IAuthRepository {}

class MockRoomRepository extends Mock implements IRoomRepository {}

void main() {
  late MockAuthRepository mockAuthRepo;
  late MockRoomRepository mockRoomRepo;
  late AuthProvider authProvider;
  late FacilityProvider facilityProvider;

  setUpAll(() {
    registerFallbackValue(
      const ColdRoom(
        roomId: 'r1',
        roomName: 'Chiller Room A',
        targetStorageType: 'Vegetables',
      ),
    );
  });

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    mockRoomRepo = MockRoomRepository();
    authProvider = AuthProvider(mockAuthRepo);
    facilityProvider = FacilityProvider(mockRoomRepo);
  });

  group('FR-01 AuthProvider Tests', () {
    test(
      'TC-01: Valid Operator login succeeds and restricts threshold edits',
      () async {
        final operatorUser = AppUser(
          userId: 'u-op',
          fullName: 'Floor Operator',
          email: 'operator@freshguard.com',
          role: 'operator',
          createdAt: DateTime(2026, 10, 1),
        );
        when(
          () =>
              mockAuthRepo.signIn('operator@freshguard.com', 'FreshGuard123!'),
        ).thenAnswer((_) async => operatorUser);

        final result = await authProvider.login(
          'operator@freshguard.com',
          'FreshGuard123!',
        );

        expect(result, isTrue);
        expect(authProvider.currentUser?.role, 'operator');
        expect(authProvider.canEditThresholds, isFalse);
      },
    );

    test(
      'TC-02: Wrong password rejects login and sets error message',
      () async {
        when(() => mockAuthRepo.signIn('operator@freshguard.com', 'wrong'))
            .thenThrow(const AuthException('Invalid email or password.'));

        final result = await authProvider.login(
          'operator@freshguard.com',
          'wrong',
        );

        expect(result, isFalse);
        expect(authProvider.errorMessage, 'Invalid email or password.');
        expect(authProvider.currentUser, isNull);
      },
    );

    test('BR-01: Facility Manager login enables threshold editing', () async {
      final managerUser = AppUser(
        userId: 'u-mgr',
        fullName: 'Facility Manager',
        email: 'manager@freshguard.com',
        role: 'manager',
        createdAt: DateTime(2026, 10, 1),
      );
      when(
        () => mockAuthRepo.signIn('manager@freshguard.com', 'FreshGuard123!'),
      ).thenAnswer((_) async => managerUser);

      final result = await authProvider.login(
        'manager@freshguard.com',
        'FreshGuard123!',
      );

      expect(result, isTrue);
      expect(authProvider.canEditThresholds, isTrue);
    });
  });

  group('FR-02 & FR-03 FacilityProvider Tests', () {
    test('TC-03: Valid cold room saves cleanly to repository', () async {
      when(() => mockRoomRepo.saveRoom(any())).thenAnswer((_) async {});

      const room = ColdRoom(
        roomId: '',
        roomName: 'Chiller Room A',
        targetStorageType: 'Vegetables',
      );
      final saved = await facilityProvider.saveRoom(room);

      expect(saved, isTrue);
      verify(() => mockRoomRepo.saveRoom(room)).called(1);
    });

    test(
      'TC-04: Blank room name blocks submission with validation warning',
      () async {
        const room = ColdRoom(
          roomId: '',
          roomName: '   ',
          targetStorageType: 'Vegetables',
        );
        final saved = await facilityProvider.saveRoom(room);

        expect(saved, isFalse);
        expect(facilityProvider.errorMessage, 'Required field');
        verifyNever(() => mockRoomRepo.saveRoom(any()));
      },
    );

    test(
      'TC-05: Valid safety thresholds update Firestore immediately',
      () async {
        when(() => mockRoomRepo.updateThresholds('room-a', any()))
            .thenAnswer((_) async {});

        const room = ColdRoom(
          roomId: 'room-a',
          roomName: 'Chiller Room A',
          targetStorageType: 'Leafy Greens',
          minTempCelsius: 0.5,
          maxTempCelsius: 4.0,
          minHumidityRh: 85.0,
          maxHumidityRh: 95.0,
          maxEthylenePpm: 5.0,
          maxAmmoniaPpm: 2.0,
          expectedDutyCyclePct: 65.0,
        );
        final ok = await facilityProvider.validateAndUpdateThresholds(room);

        expect(ok, isTrue);
        verify(() => mockRoomRepo.updateThresholds('room-a', any())).called(1);
      },
    );

    test('TC-06: minTemp >= maxTemp rejects input with range error', () async {
      const invalidRoom = ColdRoom(
        roomId: 'room-a',
        roomName: 'Chiller Room A',
        targetStorageType: 'Leafy Greens',
        minTempCelsius: 8.0,
        maxTempCelsius: 2.0,
      );
      final ok = await facilityProvider.validateAndUpdateThresholds(
        invalidRoom,
      );

      expect(ok, isFalse);
      expect(
        facilityProvider.errorMessage,
        'Minimum value must be less than Maximum value.',
      );
      verifyNever(() => mockRoomRepo.updateThresholds(any(), any()));
    });
  });
}
