import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    required this._authService,
    required this._firestoreService,
  }) {
    _sub = _authService.authStateChanges().listen(_onAuthChanged);
  }

  final AuthService _authService;
  final FirestoreService _firestoreService;
  StreamSubscription<User?>? _sub;

  User? _user;
  bool _isInitializing = true;
  bool _isBusy = false;
  String? _errorMessage;
  String? _pendingDisplayName;

  User? get user => _user;
  bool get isInitializing => _isInitializing;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  bool get isSignedIn => _user != null;

  void _onAuthChanged(User? user) {
    _user = user;
    _isInitializing = false;
    notifyListeners();
    if (user != null) {
      final resolvedName = (_pendingDisplayName?.trim().isNotEmpty ?? false)
          ? _pendingDisplayName!.trim()
          : (user.displayName ?? '');
      _firestoreService
          .ensureUserProfile(
            uid: user.uid,
            email: user.email ?? '',
            displayName: resolvedName,
          )
          .catchError((_) {});
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final user = await _authService.signIn(email: email, password: password);
      await _firestoreService.ensureUserProfile(
        uid: user.uid,
        email: user.email ?? email,
        displayName: user.displayName ?? '',
      );
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not sign in. Check your connection and retry.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedName = name.trim();
    _pendingDisplayName = trimmedName;
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final user = await _authService.register(
        name: trimmedName,
        email: email,
        password: password,
      );
      await user.reload();
      _user = _authService.currentUser ?? user;
      await _firestoreService.ensureUserProfile(
        uid: user.uid,
        email: user.email ?? email,
        displayName: trimmedName,
      );
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not create account. Check your connection and retry.';
      return false;
    } finally {
      _pendingDisplayName = null;
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _errorMessage = null;
    await _authService.signOut();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
