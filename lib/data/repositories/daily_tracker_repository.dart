import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../../core/services/home_widget_bridge.dart';
import '../models/models.dart';

enum SyncState { synced, pendingSync, localOnly }

/// Compact snapshot persisted to SharedPreferences for <100ms Home Widget 4x2 reads.
class WidgetSnapshot {
  static const String storageKey = 'capy_widget_v1_snapshot';

  final String dateId;
  final int remainingCalories;
  final int effectiveTargetCalories;
  final int consumedCalories;
  final int proteinG;
  final int targetProteinG;
  final int carbsG;
  final int targetCarbsG;
  final int fatG;
  final int targetFatG;
  final bool isRecoveryMode;
  final String nextMealSlotLabel;
  final String nextMealTimeHm;
  final String nextMealTitle;

  const WidgetSnapshot({
    required this.dateId,
    required this.remainingCalories,
    required this.effectiveTargetCalories,
    required this.consumedCalories,
    required this.proteinG,
    required this.targetProteinG,
    required this.carbsG,
    required this.targetCarbsG,
    required this.fatG,
    required this.targetFatG,
    required this.isRecoveryMode,
    required this.nextMealSlotLabel,
    required this.nextMealTimeHm,
    required this.nextMealTitle,
  });

  Map<String, dynamic> toMap() => {
        'date_id': dateId,
        'remaining_calories': remainingCalories,
        'effective_target_calories': effectiveTargetCalories,
        'consumed_calories': consumedCalories,
        'protein_g': proteinG,
        'target_protein_g': targetProteinG,
        'carbs_g': carbsG,
        'target_carbs_g': targetCarbsG,
        'fat_g': fatG,
        'target_fat_g': targetFatG,
        'is_recovery_mode': isRecoveryMode,
        'next_meal_slot_label': nextMealSlotLabel,
        'next_meal_time_hm': nextMealTimeHm,
        'next_meal_title': nextMealTitle,
      };

  factory WidgetSnapshot.fromMap(Map<String, dynamic> map) => WidgetSnapshot(
        dateId: map['date_id'] as String,
        remainingCalories: (map['remaining_calories'] as num).toInt(),
        effectiveTargetCalories:
            (map['effective_target_calories'] as num).toInt(),
        consumedCalories: (map['consumed_calories'] as num).toInt(),
        proteinG: (map['protein_g'] as num).toInt(),
        targetProteinG: (map['target_protein_g'] as num).toInt(),
        carbsG: (map['carbs_g'] as num).toInt(),
        targetCarbsG: (map['target_carbs_g'] as num).toInt(),
        fatG: (map['fat_g'] as num).toInt(),
        targetFatG: (map['target_fat_g'] as num).toInt(),
        isRecoveryMode: map['is_recovery_mode'] as bool? ?? false,
        nextMealSlotLabel: map['next_meal_slot_label'] as String? ?? '',
        nextMealTimeHm: map['next_meal_time_hm'] as String? ?? '',
        nextMealTitle: map['next_meal_title'] as String? ?? '',
      );
}

/// Offline-first repository for `daily_summaries`, `food_logs`, `cheat_recovery_plans`,
/// and the shared JSON cache consumed by Home Screen Widget `4x2`.
class DailyTrackerRepository {
  final FirebaseFirestore? _firestore;
  final bool _useFirestore;
  final HomeWidgetBridge _widgetBridge;

  final Map<String, DailySummary> _summaryMem = {};
  final Map<String, List<FoodLog>> _logsMem = {};
  final Map<String, CheatRecoveryPlan> _recoveryMem = {};
  SyncState _syncState;

  DailyTrackerRepository({
    FirebaseFirestore? firestore,
    bool? useFirestore,
    HomeWidgetBridge? widgetBridge,
  })  : _useFirestore = useFirestore ?? FirebaseBootstrap.isReady,
        _firestore =
            (useFirestore ?? FirebaseBootstrap.isReady)
                ? (firestore ?? FirebaseFirestore.instance)
                : null,
        _widgetBridge = widgetBridge ?? HomeWidgetBridge.instance,
        _syncState = (useFirestore ?? FirebaseBootstrap.isReady)
            ? SyncState.synced
            : SyncState.localOnly;

  SyncState get syncState => _syncState;

  String _summaryKey(String uid, String dateId) =>
      'capy_summary_${uid}_$dateId';
  String _logsKey(String uid, String dateId) => 'capy_logs_${uid}_$dateId';
  String _recoveryKey(String uid) => 'capy_recovery_active_$uid';

  Future<DailySummary?> getDailySummary(String uid, String dateId) async {
    final memKey = '$uid|$dateId';
    if (_useFirestore && _firestore != null) {
      try {
        final snap = await _firestore
            .collection('users')
            .doc(uid)
            .collection('daily_summaries')
            .doc(dateId)
            .get();
        _syncState = snap.metadata.hasPendingWrites
            ? SyncState.pendingSync
            : SyncState.synced;
        if (snap.exists && snap.data() != null) {
          final summary = DailySummary.fromMap(snap.data()!);
          _summaryMem[memKey] = summary;
          await _writeLocalString(
            _summaryKey(uid, dateId),
            jsonEncode(summary.toMap()),
          );
          return summary;
        }
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }

    if (_summaryMem.containsKey(memKey)) return _summaryMem[memKey];
    final raw = await _readLocalString(_summaryKey(uid, dateId));
    if (raw == null) return null;
    final decoded = DailySummary.fromMap(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
    _summaryMem[memKey] = decoded;
    return decoded;
  }

  Future<void> saveDailySummary(DailySummary summary) async {
    final memKey = '${summary.uid}|${summary.dateId}';
    _summaryMem[memKey] = summary;
    await _writeLocalString(
      _summaryKey(summary.uid, summary.dateId),
      jsonEncode(summary.toMap()),
    );
    await _saveWidgetSnapshot(summary);

    if (_useFirestore && _firestore != null) {
      try {
        await _firestore
            .collection('users')
            .doc(summary.uid)
            .collection('daily_summaries')
            .doc(summary.dateId)
            .set(summary.toMap(), SetOptions(merge: true));
        _syncState = SyncState.synced;
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }
  }

  Future<List<FoodLog>> getFoodLogs(String uid, String dateId) async {
    final memKey = '$uid|$dateId';
    if (_useFirestore && _firestore != null) {
      try {
        final snap = await _firestore
            .collection('users')
            .doc(uid)
            .collection('food_logs')
            .where('log_date', isEqualTo: dateId)
            .orderBy('logged_at', descending: true)
            .get();
        _syncState = snap.metadata.hasPendingWrites
            ? SyncState.pendingSync
            : SyncState.synced;
        final list =
            snap.docs.map((d) => FoodLog.fromMap(d.data())).toList();
        if (list.isNotEmpty) {
          _logsMem[memKey] = list;
          await _writeLocalString(
            _logsKey(uid, dateId),
            jsonEncode(list.map((e) => e.toMap()).toList()),
          );
          return list;
        }
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }

    if (_logsMem.containsKey(memKey)) return List.of(_logsMem[memKey]!);
    final raw = await _readLocalString(_logsKey(uid, dateId));
    if (raw == null) return const [];
    final list = (jsonDecode(raw) as List<dynamic>)
        .map((e) => FoodLog.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    _logsMem[memKey] = list;
    return list;
  }

  Future<void> addFoodLog(FoodLog log) async {
    final memKey = '${log.uid}|${log.logDate}';
    final current = List<FoodLog>.from(await getFoodLogs(log.uid, log.logDate));
    current.removeWhere((e) => e.id == log.id);
    current.insert(0, log);
    current.sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    _logsMem[memKey] = current;
    await _writeLocalString(
      _logsKey(log.uid, log.logDate),
      jsonEncode(current.map((e) => e.toMap()).toList()),
    );

    if (_useFirestore && _firestore != null) {
      try {
        await _firestore
            .collection('users')
            .doc(log.uid)
            .collection('food_logs')
            .doc(log.id)
            .set(log.toMap());
        _syncState = SyncState.synced;
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }
  }

  Future<void> deleteFoodLog(String uid, String dateId, String logId) async {
    final memKey = '$uid|$dateId';
    final current = List<FoodLog>.from(await getFoodLogs(uid, dateId));
    current.removeWhere((e) => e.id == logId);
    _logsMem[memKey] = current;
    await _writeLocalString(
      _logsKey(uid, dateId),
      jsonEncode(current.map((e) => e.toMap()).toList()),
    );

    if (_useFirestore && _firestore != null) {
      try {
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('food_logs')
            .doc(logId)
            .delete();
        _syncState = SyncState.synced;
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }
  }

  Future<CheatRecoveryPlan?> getActiveRecoveryPlan(String uid) async {
    if (_useFirestore && _firestore != null) {
      try {
        final snap = await _firestore
            .collection('users')
            .doc(uid)
            .collection('cheat_recovery_plans')
            .where('status', isEqualTo: RecoveryPlanStatus.active.name)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final plan = CheatRecoveryPlan.fromMap(snap.docs.first.data());
          _recoveryMem[uid] = plan;
          await _writeLocalString(_recoveryKey(uid), jsonEncode(plan.toMap()));
          return plan;
        }
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }

    if (_recoveryMem.containsKey(uid)) return _recoveryMem[uid];
    final raw = await _readLocalString(_recoveryKey(uid));
    if (raw == null) return null;
    final plan = CheatRecoveryPlan.fromMap(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
    if (plan.status != RecoveryPlanStatus.active) return null;
    _recoveryMem[uid] = plan;
    return plan;
  }

  Future<void> saveRecoveryPlan(CheatRecoveryPlan plan) async {
    if (plan.status == RecoveryPlanStatus.active) {
      _recoveryMem[plan.uid] = plan;
      await _writeLocalString(_recoveryKey(plan.uid), jsonEncode(plan.toMap()));
    } else {
      _recoveryMem.remove(plan.uid);
      await _removeLocalKey(_recoveryKey(plan.uid));
    }

    if (_useFirestore && _firestore != null) {
      try {
        await _firestore
            .collection('users')
            .doc(plan.uid)
            .collection('cheat_recovery_plans')
            .doc(plan.id)
            .set(plan.toMap(), SetOptions(merge: true));
        _syncState = SyncState.synced;
      } catch (_) {
        _syncState = SyncState.pendingSync;
      }
    }
  }

  Future<WidgetSnapshot?> readWidgetSnapshot() async {
    final raw = await _readLocalString(WidgetSnapshot.storageKey);
    if (raw == null) return null;
    return WidgetSnapshot.fromMap(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> _saveWidgetSnapshot(DailySummary summary) async {
    final nextPending = summary.mealSchedules.cast<MealSchedule?>().firstWhere(
          (s) => s!.status == MealScheduleStatus.pending,
          orElse: () => null,
        );
    final slotLabel = switch (nextPending?.mealSlot) {
      MealSlot.breakfast => 'Sarapan',
      MealSlot.lunch => 'Makan Siang',
      MealSlot.dinner => 'Makan Malam',
      MealSlot.snack => 'Cemilan',
      null => 'Semua selesai',
    };

    final snapshot = WidgetSnapshot(
      dateId: summary.dateId,
      remainingCalories: summary.remainingCalories,
      effectiveTargetCalories: summary.effectiveTargetCalories,
      consumedCalories: summary.consumedCalories.round(),
      proteinG: summary.consumedProteinG.round(),
      targetProteinG: summary.targetProteinG,
      carbsG: summary.consumedCarbsG.round(),
      targetCarbsG: summary.targetCarbsG,
      fatG: summary.consumedFatG.round(),
      targetFatG: summary.targetFatG,
      isRecoveryMode: summary.isRecoveryMode,
      nextMealSlotLabel: slotLabel,
      nextMealTimeHm: nextPending?.scheduledTimeHm ?? '',
      nextMealTitle: nextPending?.displayTitle ?? 'Target hari ini tuntas',
    );
    await _writeLocalString(
      WidgetSnapshot.storageKey,
      jsonEncode(snapshot.toMap()),
    );
    await _widgetBridge.pushSnapshot(snapshot);
  }

  Future<String?> _readLocalString(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeLocalString(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {
      // Headless tests without SharedPreferences mock fall back to memory cache.
    }
  }

  Future<void> _removeLocalKey(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } catch (_) {
      // Non-fatal in headless tests.
    }
  }
}
