import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

abstract interface class UserProfileRepository {
  Future<UserProfile?> getProfile(String uid);
  Future<void> saveProfile(UserProfile profile);
  Future<void> updateActivePattern(String uid, String patternId);
}

class LocalUserProfileRepository implements UserProfileRepository {
  final Map<String, UserProfile> _cache = {};

  String _key(String uid) => 'capy_user_profile_$uid';

  @override
  Future<UserProfile?> getProfile(String uid) async {
    if (_cache.containsKey(uid)) return _cache[uid];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(uid));
      if (raw == null) return null;
      final profile = UserProfile.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      _cache[uid] = profile;
      return profile;
    } catch (_) {
      return _cache[uid];
    }
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    _cache[profile.uid] = profile;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(profile.uid), jsonEncode(profile.toMap()));
    } catch (_) {
      // In-memory cache remains authoritative in headless tests.
    }
  }

  @override
  Future<void> updateActivePattern(String uid, String patternId) async {
    final current = await getProfile(uid);
    if (current == null) return;
    await saveProfile(
      current.copyWith(
        activePatternId: patternId,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }
}

class FirestoreUserProfileRepository implements UserProfileRepository {
  final FirebaseFirestore _firestore;
  final LocalUserProfileRepository _localCache;

  FirestoreUserProfileRepository({
    FirebaseFirestore? firestore,
    LocalUserProfileRepository? localCache,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _localCache = localCache ?? LocalUserProfileRepository();

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.collection('users').doc(uid);

  @override
  Future<UserProfile?> getProfile(String uid) async {
    try {
      final snap = await _doc(uid).get();
      if (!snap.exists || snap.data() == null) {
        return await _localCache.getProfile(uid);
      }
      final profile = UserProfile.fromMap(snap.data()!);
      await _localCache.saveProfile(profile);
      return profile;
    } catch (_) {
      return _localCache.getProfile(uid);
    }
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await _localCache.saveProfile(profile);
    await _doc(profile.uid).set(profile.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> updateActivePattern(String uid, String patternId) async {
    await _localCache.updateActivePattern(uid, patternId);
    await _doc(uid).set(
      {
        'active_pattern_id': patternId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      SetOptions(merge: true),
    );
  }
}
