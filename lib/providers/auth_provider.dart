import 'dart:async';

import 'package:clothing_pos/model/user_model.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  UserModel? _user;
  bool _isLoading = false;
  String? _errorMessage;

  StreamSubscription<User?>? _authSubscription;

  // Getters
  UserModel? get user => _user;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get isLoggedIn => _user != null;

  AuthProvider() {
    _authSubscription = _authService.authStateChanges.listen((firebaseUser) {
      _user = firebaseUser != null
          ? UserModel.fromFirebase(firebaseUser)
          : null;

      notifyListeners();
    });
  }

  // Login
  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = await _authService.login(
        email: email,
        password: password,
      );

      final firebaseUser = credential.user;

      if (firebaseUser == null) {
        throw Exception('Login failed. User not found.');
      }

      _user = UserModel.fromFirebase(firebaseUser);

      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _getFirebaseError(e.code);
      return false;
    } catch (e) {
      _errorMessage = 'Something went wrong: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Logout
  Future<void> logout() async {
    try {
      await _authService.logout();
      _user = null;
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Logout failed: $e';
      notifyListeners();
    }
  }

  // Firebase Error Messages
  String _getFirebaseError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Invalid email address.';

      case 'user-not-found':
        return 'User account not found.';

      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';

      case 'user-disabled':
        return 'This account has been disabled.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'network-request-failed':
        return 'Please check your internet connection.';

      default:
        return 'Login failed. Please try again. ($code)';
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  // Auth State Stream
  Stream<User?> get authStateChanges {
    return _authService.authStateChanges;
  }
}
