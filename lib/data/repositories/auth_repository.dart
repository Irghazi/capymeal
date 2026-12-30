import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class AuthUser {
  final String uid;
  final String email;
  final String displayName;
  final bool isNewUser;

  const AuthUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.isNewUser = false,
  });

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'email': email,
        'display_name': displayName,
      };

  factory AuthUser.fromMap(Map<String, dynamic> map) => AuthUser(
        uid: map['uid'] as String,
        email: map['email'] as String,
        displayName: map['display_name'] as String? ?? 'Pengguna CapyMeal',
      );
}

class AuthFailure implements Exception {
  final String message;

  const AuthFailure(this.message);

  @override
  String toString() => message;
}

abstract interface class AuthRepository {
  Future<AuthUser?> getCurrentUser();

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  });

  Future<AuthUser> signInWithGoogle();

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

/// Offline / local-demo Auth implementation backed by SharedPreferences.
/// Used automatically when Firebase is not yet configured or during tests.
class LocalAuthRepository implements AuthRepository {
  static const _accountsKey = 'capy_local_auth_accounts';
  static const _sessionKey = 'capy_local_auth_session';
  static const _uuid = Uuid();

  final Map<String, Map<String, dynamic>> _memoryAccounts = {};
  AuthUser? _memorySession;

  @override
  Future<AuthUser?> getCurrentUser() async {
    if (_memorySession != null) return _memorySession;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw == null) return null;
      _memorySession = AuthUser.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      return _memorySession;
    } catch (_) {
      return _memorySession;
    }
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    _validateEmailAndPassword(normalized, password);

    final accounts = await _loadAccounts();
    final record = accounts[normalized];
    if (record == null) {
      throw const AuthFailure('Akun belum terdaftar. Silakan buat akun baru.');
    }
    if (record['password'] != password) {
      throw const AuthFailure('Kata sandi tidak sesuai. Coba periksa kembali.');
    }

    final user = AuthUser(
      uid: record['uid'] as String,
      email: normalized,
      displayName: record['display_name'] as String,
      isNewUser: false,
    );
    await _saveSession(user);
    return user;
  }

  @override
  Future<AuthUser> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final cleanName = fullName.trim();
    final normalized = email.trim().toLowerCase();
    if (cleanName.length < 2) {
      throw const AuthFailure('Nama minimal 2 karakter.');
    }
    _validateEmailAndPassword(normalized, password);

    final accounts = await _loadAccounts();
    if (accounts.containsKey(normalized)) {
      throw const AuthFailure('Email sudah terdaftar. Silakan masuk.');
    }

    final uid = 'local_${_uuid.v4().substring(0, 8)}';
    accounts[normalized] = {
      'uid': uid,
      'email': normalized,
      'display_name': cleanName,
      'password': password,
    };
    await _saveAccounts(accounts);

    final user = AuthUser(
      uid: uid,
      email: normalized,
      displayName: cleanName,
      isNewUser: true,
    );
    await _saveSession(user);
    return user;
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    const demoEmail = 'kapi.demo@capymeal.id';
    final accounts = await _loadAccounts();
    final existing = accounts[demoEmail];
    if (existing != null) {
      final user = AuthUser(
        uid: existing['uid'] as String,
        email: demoEmail,
        displayName: existing['display_name'] as String,
        isNewUser: false,
      );
      await _saveSession(user);
      return user;
    }

    const uid = 'local_google_demo';
    accounts[demoEmail] = {
      'uid': uid,
      'email': demoEmail,
      'display_name': 'Pengguna Google',
      'password': '',
    };
    await _saveAccounts(accounts);
    final user = const AuthUser(
      uid: uid,
      email: demoEmail,
      displayName: 'Pengguna Google',
      isNewUser: true,
    );
    await _saveSession(user);
    return user;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!normalized.contains('@') || !normalized.contains('.')) {
      throw const AuthFailure('Masukkan alamat email yang valid.');
    }
  }

  @override
  Future<void> signOut() async {
    _memorySession = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (_) {
      // Safe fallback in headless tests.
    }
  }

  void _validateEmailAndPassword(String email, String password) {
    if (!email.contains('@') || !email.contains('.')) {
      throw const AuthFailure('Format email belum valid.');
    }
    if (password.length < 8) {
      throw const AuthFailure('Kata sandi minimal 8 karakter.');
    }
  }

  Future<Map<String, Map<String, dynamic>>> _loadAccounts() async {
    if (_memoryAccounts.isNotEmpty) return _memoryAccounts;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_accountsKey);
      if (raw != null) {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        for (final e in decoded.entries) {
          _memoryAccounts[e.key] = Map<String, dynamic>.from(e.value as Map);
        }
      }
    } catch (_) {
      // Keep in-memory map.
    }
    return _memoryAccounts;
  }

  Future<void> _saveAccounts(Map<String, Map<String, dynamic>> accounts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accountsKey, jsonEncode(accounts));
    } catch (_) {
      // Keep in-memory map.
    }
  }

  Future<void> _saveSession(AuthUser user) async {
    _memorySession = user;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionKey, jsonEncode(user.toMap()));
    } catch (_) {
      // Keep in-memory session.
    }
  }
}

/// Production Firebase Authentication repository (Email/Password + Native Google Sign-In).
class FirebaseAuthRepository implements AuthRepository {
  static const String _envServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  final fb.FirebaseAuth _auth;
  bool _googleInitialized = false;

  FirebaseAuthRepository({fb.FirebaseAuth? auth})
      : _auth = auth ?? fb.FirebaseAuth.instance;

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId:
          _envServerClientId.isNotEmpty ? _envServerClientId : null,
    );
    _googleInitialized = true;
  }

  @override
  Future<AuthUser?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? 'Pengguna CapyMeal',
      isNewUser: false,
    );
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      return AuthUser(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: user.displayName ?? 'Pengguna CapyMeal',
        isNewUser: cred.additionalUserInfo?.isNewUser ?? false,
      );
    } on fb.FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseError(e.code));
    }
  }

  @override
  Future<AuthUser> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      await user.updateDisplayName(fullName.trim());
      return AuthUser(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: fullName.trim(),
        isNewUser: true,
      );
    } on fb.FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseError(e.code));
    }
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    try {
      await _ensureGoogleInitialized();
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure(
          'Token Google tidak diterima. Pastikan SHA-1 sudah terdaftar di Firebase.',
        );
      }

      final credential = fb.GoogleAuthProvider.credential(idToken: idToken);
      final cred = await _auth.signInWithCredential(credential);
      final user = cred.user!;
      return AuthUser(
        uid: user.uid,
        email: user.email ?? googleUser.email,
        displayName: user.displayName ?? googleUser.displayName ?? 'Pengguna CapyMeal',
        isNewUser: cred.additionalUserInfo?.isNewUser ?? false,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const AuthFailure('Proses masuk dengan Google dibatalkan.');
      }
      debugPrint('Native GoogleSignIn error (${e.code}): ${e.description}');
      throw AuthFailure(
        'Gagal masuk dengan Google (${e.code.name}). Pastikan koneksi internet aktif & SHA-1 terdaftar di Firebase.',
      );
    } on fb.FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseError(e.code));
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on fb.FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseError(e.code));
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
  }

  String _mapFirebaseError(String code) => switch (code) {
        'invalid-email' => 'Format email belum valid.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'Email atau kata sandi tidak sesuai.',
        'email-already-in-use' => 'Email sudah terdaftar. Silakan masuk.',
        'weak-password' => 'Kata sandi terlalu lemah. Gunakan minimal 8 karakter.',
        'network-request-failed' =>
          'Koneksi internet bermasalah. Coba lagi sebentar.',
        'too-many-requests' => 'Terlalu banyak percobaan. Tunggu sebentar ya.',
        _ => 'Gagal memproses akun. Silakan coba lagi.',
      };
}
