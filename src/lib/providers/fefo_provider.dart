// Requirements: FR-10, FR-11, FR-12, FR-SUS-01 | Business Rules: BR-01, BR-03, BR-04
// Single integration entry point for breach stress penalty: applyStressPenalty(roomId, breachMinutes).
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/inventory_batch.dart';
import '../repositories/batch_repository.dart';

/// Thrown when batch registration inputs violate FR-10 validation rules.
class ValidationException implements Exception {
  final String message;
  const ValidationException(this.message);

  @override
  String toString() => 'ValidationException: $message';
}

/// Thrown when a read-only user (e.g. `auditor`) attempts a restricted action (BR-01).
class PermissionException implements Exception {
  final String message;
  const PermissionException(this.message);

  @override
  String toString() => 'PermissionException: $message';
}

/// State and business-rule controller for UI-06 (FEFO Inventory Queue &
/// Sustainability Reporting).
///
/// Decoupled from `AuthProvider` via callbacks so unit tests can mock
/// `IBatchRepository` and user roles cleanly with `mocktail`.
class FefoProvider extends ChangeNotifier {
  /// BR-03: Number of critical breach minutes required per penalty block.
  static const int breachMinutesPerBlock = 15;

  /// BR-03: Hours deducted from `effectiveExpiryDate` per penalty block.
  static const int penaltyHoursPerBlock = 6;

  final IBatchRepository _repo;
  final String Function() _getCurrentUserId;
  final String Function() _getCurrentUserRole;

  StreamSubscription<List<InventoryBatch>>? _activeSub;
  StreamSubscription<List<InventoryBatch>>? _historySub;

  List<InventoryBatch> _activeBatches = [];
  List<InventoryBatch> _dispatchedHistory = [];

  /// Tracks the number of BR-03 penalty blocks already applied per `roomId`
  /// for the current breach incident so repeated duration updates only apply
  /// the **delta** (`newBlocks - appliedBlocks`) and never double-penalise.
  final Map<String, int> _appliedPenaltyBlocks = {};

  bool _isLoading = false;
  String? _errorMessage;

  /// Creates a [FefoProvider] backed by [_repo] and lightweight user callbacks.
  FefoProvider({
    required this._repo,
    required this._getCurrentUserId,
    required this._getCurrentUserRole,
  });

  /// Whether the provider is currently waiting for stream data or writes.
  bool get isLoading => _isLoading;

  /// Latest user-facing error message, or `null` if no error is active.
  String? get errorMessage => _errorMessage;

  /// True when the active queue stream has loaded with zero batches.
  bool get isEmpty => !_isLoading && _activeBatches.isEmpty;

  /// True if the current user (`manager` or `operator`) can register/dispatch (BR-01).
  bool get canModify {
    final role = _getCurrentUserRole().toLowerCase();
    return role == 'manager' || role == 'operator';
  }

  /// Active batches sorted ascending by `effectiveExpiryDate` (BR-04).
  ///
  /// Client-side Dart sort keeps UI-06 responsive (< 5 ms), works offline,
  /// and avoids extra Firestore composite indexes.
  List<InventoryBatch> get sortedActiveQueue {
    final sorted = List<InventoryBatch>.from(_activeBatches);
    sorted.sort(
      (a, b) => a.effectiveExpiryDate.compareTo(b.effectiveExpiryDate),
    );
    return sorted;
  }

  /// Dispatched batches within the 90-day history window.
  List<InventoryBatch> get dispatchedHistory =>
      List.unmodifiable(_dispatchedHistory);

  /// Total crates saved from breach spoilage across dispatched history (FR-SUS-01, SDG 12.3).
  int get totalCratesSaved => _dispatchedHistory
      .where((batch) => batch.savedFromBreach)
      .fold<int>(0, (sum, batch) => sum + batch.quantityCrates);

  /// True when a batch has zero or negative remaining shelf-life (BR-03).
  bool isCriticalExpired(InventoryBatch batch) =>
      batch.effectiveExpiryDate.difference(DateTime.now()).inSeconds <= 0;

  /// Subscribes to active and dispatched Firestore streams.
  void startListening() {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    _activeSub?.cancel();
    _activeSub = _repo.watchActiveBatches().listen(
      (batches) {
        _activeBatches = batches;
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isLoading = false;
        _errorMessage = 'Failed to load active FEFO queue: $error';
        notifyListeners();
      },
    );

    _historySub?.cancel();
    _historySub = _repo.watchDispatchedHistory().listen(
      (batches) {
        _dispatchedHistory = batches;
        notifyListeners();
      },
      onError: (Object error) {
        _errorMessage = 'Failed to load dispatched history: $error';
        notifyListeners();
      },
    );
  }

  /// Registers a new perishable [batch] after FR-10 validation and BR-01 RBAC check.
  /// Throws [PermissionException] if the current user is an `auditor`.
  /// Throws [ValidationException] if required fields are empty or
  /// `initialExpiryDate` is not in the future.
  Future<void> registerBatch(InventoryBatch batch) async {
    _requireWritePermission();

    if (batch.batchCode.trim().isEmpty ||
        batch.produceName.trim().isEmpty ||
        batch.roomId.trim().isEmpty ||
        batch.quantityCrates <= 0) {
      throw const ValidationException(
        'All fields are required and crates must be greater than zero.',
      );
    }

    if (!batch.initialExpiryDate.isAfter(DateTime.now())) {
      throw const ValidationException('Expiration date must be in the future.');
    }

    final normalised = InventoryBatch(
      batchId: batch.batchId,
      batchCode: batch.batchCode.trim(),
      produceName: batch.produceName.trim(),
      quantityCrates: batch.quantityCrates,
      roomId: batch.roomId.trim(),
      arrivalDate: batch.arrivalDate,
      initialExpiryDate: batch.initialExpiryDate,
      effectiveExpiryDate: batch.initialExpiryDate,
      stressPenaltyHours: 0,
      isStressed: false,
      savedFromBreach: false,
      dispatchStatus: 'Active',
    );

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repo.addBatch(normalised);
      if (!_activeBatches.any((b) => b.batchId == normalised.batchId)) {
        _activeBatches = [..._activeBatches, normalised];
      }
    } catch (e) {
      _errorMessage = 'Failed to register batch: $e';
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Dispatches an active batch and records FR-SUS-01 saved-stock status.
  /// Throws [PermissionException] if the current user is an `auditor` (BR-01).
  Future<void> dispatchBatch(String batchId, String staffId) async {
    _requireWritePermission();

    final index = _activeBatches.indexWhere((b) => b.batchId == batchId);
    if (index == -1) return;

    final batch = _activeBatches[index];
    final now = DateTime.now();
    final effectiveStaffId = staffId.trim().isEmpty
        ? _getCurrentUserId()
        : staffId.trim();

    // FR-SUS-01 (SDG 12.3): only stressed batches dispatched before expiry count as saved.
    final saved = batch.isStressed && batch.effectiveExpiryDate.isAfter(now);

    await _repo.markDispatched(
      batchId: batch.batchId,
      dispatchedBy: effectiveStaffId,
      dispatchedAt: now,
      savedFromBreach: saved,
    );

    final dispatched = InventoryBatch(
      batchId: batch.batchId,
      batchCode: batch.batchCode,
      produceName: batch.produceName,
      quantityCrates: batch.quantityCrates,
      roomId: batch.roomId,
      arrivalDate: batch.arrivalDate,
      initialExpiryDate: batch.initialExpiryDate,
      effectiveExpiryDate: batch.effectiveExpiryDate,
      stressPenaltyHours: batch.stressPenaltyHours,
      isStressed: batch.isStressed,
      savedFromBreach: saved,
      dispatchStatus: 'Dispatched',
      dispatchedBy: effectiveStaffId,
      dispatchedAt: now,
    );

    _activeBatches = _activeBatches.where((b) => b.batchId != batchId).toList();
    if (!_dispatchedHistory.any((b) => b.batchId == dispatched.batchId)) {
      _dispatchedHistory = [dispatched, ..._dispatchedHistory];
    }
    notifyListeners();
  }

  void _requireWritePermission() {
    if (!canModify) {
      throw const PermissionException(
        'Auditor role has read-only access and cannot modify batches.',
      );
    }
  }

  /// Applies BR-03 storage-stress penalties to all active batches in [roomId].
  ///
  /// For every full 15 minutes of critical breach, deducts 6 hours from
  /// `effectiveExpiryDate`, increments `stressPenaltyHours`, and sets
  /// `isStressed = true`. Batches in other rooms remain untouched.
  ///
  /// **Idempotency design choice:** Because breach duration updates repeatedly
  /// while an incident remains open, this method tracks applied blocks per room
  /// in [_appliedPenaltyBlocks] and applies only the delta
  /// (`newBlocks - appliedBlocks`) so repeated calls never double-penalise.
  Future<void> applyStressPenalty(String roomId, int breachMinutes) async {
    if (breachMinutes < breachMinutesPerBlock) return;

    final newBlocks = breachMinutes ~/ breachMinutesPerBlock;
    final alreadyApplied = _appliedPenaltyBlocks[roomId] ?? 0;
    final deltaBlocks = newBlocks - alreadyApplied;

    if (deltaBlocks <= 0) return;

    final deltaHours = deltaBlocks * penaltyHoursPerBlock;
    final updatedList = <InventoryBatch>[];

    for (final batch in _activeBatches) {
      if (batch.roomId != roomId) {
        updatedList.add(batch);
        continue;
      }

      // BR-03: deduct 6 h per newly completed 15-min critical breach block.
      final updated = InventoryBatch(
        batchId: batch.batchId,
        batchCode: batch.batchCode,
        produceName: batch.produceName,
        quantityCrates: batch.quantityCrates,
        roomId: batch.roomId,
        arrivalDate: batch.arrivalDate,
        initialExpiryDate: batch.initialExpiryDate,
        effectiveExpiryDate: batch.effectiveExpiryDate.subtract(
          Duration(hours: deltaHours),
        ),
        stressPenaltyHours: batch.stressPenaltyHours + deltaHours,
        isStressed: true,
        savedFromBreach: batch.savedFromBreach,
        dispatchStatus: batch.dispatchStatus,
        dispatchedBy: batch.dispatchedBy,
        dispatchedAt: batch.dispatchedAt,
      );

      await _repo.updateBatch(updated);
      updatedList.add(updated);
    }

    _appliedPenaltyBlocks[roomId] = newBlocks;
    _activeBatches = updatedList;
    notifyListeners();
  }

  /// Resets the applied BR-03 penalty-block counter for [roomId] when an
  /// incident auto-resolves so a future breach starts fresh.
  void resetRoomBreachCounter(String roomId) {
    _appliedPenaltyBlocks.remove(roomId);
  }

  @override
  void dispose() {
    _activeSub?.cancel();
    _historySub?.cancel();
    super.dispose();
  }
}
