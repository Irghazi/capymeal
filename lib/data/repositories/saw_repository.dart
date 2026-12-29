import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Persists SAW audit trails (`users/{uid}/saw_evaluations/{evalId}`).
abstract interface class SawRepository {
  Future<void> saveEvaluation(SawEvaluation evaluation);
  Future<List<SawEvaluation>> getEvaluations(String uid, {int limit = 20});
  Future<SawEvaluation?> getLatestEvaluation(String uid);
}

class LocalSawRepository implements SawRepository {
  final Map<String, List<SawEvaluation>> _cache = {};

  String _key(String uid) => 'capy_saw_evals_$uid';

  @override
  Future<void> saveEvaluation(SawEvaluation evaluation) async {
    final list = List<SawEvaluation>.from(
      await getEvaluations(evaluation.uid, limit: 50),
    );
    list.removeWhere((e) => e.id == evaluation.id);
    list.insert(0, evaluation);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _cache[evaluation.uid] = list;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(evaluation.uid),
        jsonEncode(list.map((e) => e.toMap()).toList()),
      );
    } catch (_) {
      // In-memory store stays active in headless tests.
    }
  }

  @override
  Future<List<SawEvaluation>> getEvaluations(
    String uid, {
    int limit = 20,
  }) async {
    if (_cache.containsKey(uid)) {
      return _cache[uid]!.take(limit).toList();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(uid));
      if (raw == null) return const [];
      final decoded = (jsonDecode(raw) as List<dynamic>)
          .map((e) => SawEvaluation.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _cache[uid] = decoded;
      return decoded.take(limit).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<SawEvaluation?> getLatestEvaluation(String uid) async {
    final list = await getEvaluations(uid, limit: 1);
    return list.isEmpty ? null : list.first;
  }
}

class FirestoreSawRepository implements SawRepository {
  final FirebaseFirestore _firestore;
  final LocalSawRepository _localCache;

  FirestoreSawRepository({
    FirebaseFirestore? firestore,
    LocalSawRepository? localCache,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _localCache = localCache ?? LocalSawRepository();

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _firestore.collection('users').doc(uid).collection('saw_evaluations');

  @override
  Future<void> saveEvaluation(SawEvaluation evaluation) async {
    await _localCache.saveEvaluation(evaluation);
    await _col(evaluation.uid).doc(evaluation.id).set(evaluation.toMap());
  }

  @override
  Future<List<SawEvaluation>> getEvaluations(
    String uid, {
    int limit = 20,
  }) async {
    try {
      final query = await _col(uid)
          .orderBy('created_at', descending: true)
          .limit(limit)
          .get();
      final list =
          query.docs.map((doc) => SawEvaluation.fromMap(doc.data())).toList();
      if (list.isEmpty) {
        return await _localCache.getEvaluations(uid, limit: limit);
      }
      return list;
    } catch (_) {
      return _localCache.getEvaluations(uid, limit: limit);
    }
  }

  @override
  Future<SawEvaluation?> getLatestEvaluation(String uid) async {
    final list = await getEvaluations(uid, limit: 1);
    return list.isEmpty ? null : list.first;
  }
}
