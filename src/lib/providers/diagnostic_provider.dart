import 'package:flutter/material.dart';
import '../models/cold_room.dart';
import '../models/diagnostic_report.dart';
import '../models/telemetry_reading.dart';
import '../services/diagnostic_service.dart';

/// Provider state notifier controlling AI diagnostic loading, caching,
/// offline fallback status, and operator accuracy feedback.
/// Associated Requirements: FR-AI-01 to FR-AI-04
class DiagnosticProvider extends ChangeNotifier {
  final IDiagnosticService _diagnosticService;

  DiagnosticProvider({IDiagnosticService? diagnosticService})
      : _diagnosticService = diagnosticService ?? DiagnosticService();

  DiagnosticReport? _currentReport;
  bool _isLoading = false;
  String? _errorMessage;
  String? _submittedFeedback; // 'helpful' or 'flagged'

  DiagnosticReport? get currentReport => _currentReport;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get submittedFeedback => _submittedFeedback;

  Future<void> runDiagnosis(
    TelemetryReading reading,
    ColdRoom room,
    int breachMinutes,
  ) async {
    _isLoading = true;
    _errorMessage = null;
    _submittedFeedback = null;
    notifyListeners();

    try {
      _currentReport = await _diagnosticService.requestDiagnosis(
        reading,
        room,
        breachMinutes,
      );
    } catch (_) {
      _errorMessage = 'Unable to generate diagnostic report. Please retry.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Records operator accuracy feedback ('helpful' or 'flagged') - FR-AI-04.
  Future<void> submitFeedback(String incidentId, String rating) async {
    _submittedFeedback = rating;
    notifyListeners();
  }

  void clearReport() {
    _currentReport = null;
    _errorMessage = null;
    _submittedFeedback = null;
    notifyListeners();
  }
}
