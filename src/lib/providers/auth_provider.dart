import 'package:flutter/foundation.dart';

import '../core/errors/app_exceptions.dart';
import '../models/app_user.dart';
import '../repositories/auth_repository.dart';

/// Manages authentication state and Role-Based Access Control (FR-01, BR-01).
class AuthProvider extends ChangeNotifier {
  final IAuthRepository _repo;

  AppUser? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider(this._repo);

  AppUser? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// BR-01: Only Facility Managers can create rooms or edit safety thresholds.
  bool get canEditThresholds => _currentUser?.isManager ?? false;

  /// Validates inputs and signs in via [IAuthRepository].
  Future<bool> login(String email, String password) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      _errorMessage = 'Please enter a valid email address.';
      notifyListeners();
      return false;
    }
    if (password.isEmpty) {
      _errorMessage = 'Password cannot be empty.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _repo.signIn(trimmedEmail, password);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unexpected error during sign in. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Signs out the current user and clears local role state.
  Future<void> logout() async {
    await _repo.signOut();
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }
}
