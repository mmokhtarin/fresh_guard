import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/errors/app_exceptions.dart';
import '../models/cold_room.dart';
import '../repositories/room_repository.dart';

/// Manages cold room profiles and safety threshold validation (FR-02, FR-03).
class FacilityProvider extends ChangeNotifier {
  final IRoomRepository _repo;

  List<ColdRoom> _rooms = const [];
  ColdRoom? _selectedRoom;
  bool _isLoading = false;
  String? _errorMessage;
  StreamSubscription<List<ColdRoom>>? _subscription;

  FacilityProvider(this._repo);

  List<ColdRoom> get rooms => _rooms;
  ColdRoom? get selectedRoom => _selectedRoom;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Subscribes to the live list of cold rooms from Cloud Firestore.
  void startListening() {
    _subscription?.cancel();
    _subscription = _repo.watchRooms().listen(
      (roomList) {
        _rooms = roomList;
        if (_selectedRoom == null && roomList.isNotEmpty) {
          _selectedRoom = roomList.first;
        } else if (_selectedRoom != null) {
          final match = roomList.where(
            (r) => r.roomId == _selectedRoom!.roomId,
          );
          if (match.isNotEmpty) {
            _selectedRoom = match.first;
          }
        }
        notifyListeners();
      },
      onError: (_) {
        _errorMessage = 'Unable to load cold rooms.';
        notifyListeners();
      },
    );
  }

  /// Selects an active cold room for editing on UI-02.
  void selectRoom(ColdRoom room) {
    _selectedRoom = room;
    _errorMessage = null;
    notifyListeners();
  }

  /// Validates and persists a new or updated cold room profile (FR-02).
  Future<bool> saveRoom(ColdRoom room) async {
    if (room.roomName.trim().isEmpty || room.targetStorageType.trim().isEmpty) {
      _errorMessage = 'Required field';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repo.saveRoom(room);
      return true;
    } catch (_) {
      _errorMessage = 'Failed to save cold room. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Validates min/max safety thresholds and expected duty cycle (FR-03, NFR-SUS-01).
  Future<bool> validateAndUpdateThresholds(ColdRoom room) async {
    try {
      if (room.minTempCelsius >= room.maxTempCelsius) {
        throw const ValidationException(
          'Minimum value must be less than Maximum value.',
        );
      }
      if (room.minHumidityRh >= room.maxHumidityRh) {
        throw const ValidationException(
          'Minimum value must be less than Maximum value.',
        );
      }
      if (room.maxEthylenePpm <= 0 || room.maxAmmoniaPpm <= 0) {
        throw const ValidationException(
          'Gas limits must be greater than zero.',
        );
      }
      if (room.expectedDutyCyclePct <= 0 || room.expectedDutyCyclePct > 100) {
        throw const ValidationException(
          'Expected duty cycle must be between 1 and 100%.',
        );
      }

      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _repo.updateThresholds(room.roomId, {
        'minTempCelsius': room.minTempCelsius,
        'maxTempCelsius': room.maxTempCelsius,
        'minHumidityRh': room.minHumidityRh,
        'maxHumidityRh': room.maxHumidityRh,
        'maxEthylenePpm': room.maxEthylenePpm,
        'maxAmmoniaPpm': room.maxAmmoniaPpm,
        'expectedDutyCyclePct': room.expectedDutyCyclePct,
        'updatedBy': room.updatedBy,
      });
      return true;
    } on ValidationException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Failed to update safety thresholds.';
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
