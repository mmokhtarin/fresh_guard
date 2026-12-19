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

  /// Creates a [FefoProvider] backed by [repo] and lightweight user callbacks.
  FefoProvider({
    required IBatchRepository repo,
    required String Function() getCurrentUserId,
    required String Function() getCurrentUserRole,
  })  : _repo = repo,
        _getCurrentUserId = getCurrentUserId,
        _getCurrentUserRole = getCurrentUserRole;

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

  @override
  void dispose() {
    _activeSub?.cancel();
    _historySub?.cancel();
    super.dispose();
  }
}