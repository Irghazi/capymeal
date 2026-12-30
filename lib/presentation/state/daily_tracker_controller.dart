import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/models.dart';
import '../../data/repositories/daily_tracker_repository.dart';
import '../../data/seed/master_seed_data.dart';
import '../../data/services/open_dataset_service.dart';
import '../../domain/domain.dart';

/// Manages daily calorie/macro tracking, optimistic meal check-off, Tukar Lauk,
/// and automatic Mode Penyeimbang (Cheat Recovery) recalculation.
class DailyTrackerController extends ChangeNotifier {
  static const _uuid = Uuid();

  final DailyTrackerRepository _repo;
  final CheatRecoveryCalculator _recoveryCalc;
  final RecipeNutritionCalculator _swapCalc;

  DailySummary? _summary;
  List<FoodLog> _logs = const [];
  CheatRecoveryPlan? _activeRecoveryPlan;
  bool _isLoading = false;
  String? _loadedUid;
  String? _loadedDateId;

  Map<String, FoodItem> get _catalog => OpenDatasetService.instance.foodCatalog;

  DailyTrackerController({
    DailyTrackerRepository? repo,
    this._recoveryCalc = const CheatRecoveryCalculator(),
    this._swapCalc = const RecipeNutritionCalculator(),
  }) : _repo = repo ?? DailyTrackerRepository();

  DailySummary? get summary => _summary;
  List<FoodLog> get logs => _logs;
  CheatRecoveryPlan? get activeRecoveryPlan => _activeRecoveryPlan;
  SyncState get syncState => _repo.syncState;
  bool get isLoading => _isLoading;
  Map<String, FoodItem> get foodCatalog => _catalog;

  static String formatDateId(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  MealSchedule? get nextPendingSchedule {
    final schedules = _summary?.mealSchedules ?? const <MealSchedule>[];
    for (final s in schedules) {
      if (s.status == MealScheduleStatus.pending) return s;
    }
    return null;
  }

  Future<void> loadForProfile(UserProfile profile, {DateTime? now}) async {
    final date = now ?? DateTime.now();
    final dateId = formatDateId(date);
    if (_loadedUid == profile.uid &&
        _loadedDateId == dateId &&
        _summary != null) {
      await _syncSummaryTargetsWithProfile(profile);
      return;
    }

    _isLoading = true;
    notifyListeners();
    try {
      _loadedUid = profile.uid;
      _loadedDateId = dateId;

      final existingLogs = await _repo.getFoodLogs(profile.uid, dateId);
      final activePlan = await _repo.getActiveRecoveryPlan(profile.uid);
      final existingSummary = await _repo.getDailySummary(profile.uid, dateId);

      _logs = existingLogs;
      _activeRecoveryPlan = activePlan;

      if (existingSummary != null) {
        _summary = existingSummary;
        await _syncSummaryTargetsWithProfile(profile);
      } else {
        final carryDeduction = _carryOverDeductionForDate(activePlan, dateId);
        final effectiveTarget = (profile.targetCalories - carryDeduction)
            .clamp(profile.bmr, profile.targetCalories);
        final fresh = DailySummary(
          dateId: dateId,
          uid: profile.uid,
          baseTargetCalories: profile.targetCalories,
          recoveryAdjustmentKcal: carryDeduction > 0 ? -carryDeduction : 0,
          effectiveTargetCalories: effectiveTarget,
          targetProteinG: profile.targetProteinG,
          targetCarbsG: profile.targetCarbsG,
          targetFatG: profile.targetFatG,
          consumedCalories: _sum(existingLogs, (l) => l.caloriesKcal),
          consumedProteinG: _sum(existingLogs, (l) => l.proteinG),
          consumedCarbsG: _sum(existingLogs, (l) => l.carbsG),
          consumedFatG: _sum(existingLogs, (l) => l.fatG),
          isRecoveryMode: carryDeduction > 0,
          mealSchedules: _buildSafeDefaultSchedules(profile),
          updatedAt: DateTime.now().toUtc(),
        );
        _summary = fresh;
        await _repo.saveDailySummary(fresh);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logs a manual food item with URT quantity, updating summary & recovery mode.
  Future<bool> logFoodItem({
    required UserProfile profile,
    required FoodItem food,
    required double urtQuantity,
    required MealSlot mealSlot,
    FoodLogSource sourceType = FoodLogSource.manual,
    DateTime? timestamp,
  }) async {
    await loadForProfile(profile, now: timestamp);
    final now = timestamp ?? DateTime.now();
    final dateId = _summary!.dateId;
    final prevConsumed = _summary!.consumedCalories;

    final log = FoodLog(
      id: 'log_${_uuid.v4().substring(0, 8)}',
      uid: profile.uid,
      logDate: dateId,
      mealSlot: mealSlot,
      loggedAt: now.toUtc(),
      sourceType: sourceType,
      foodItemId: food.id,
      foodName: food.name,
      urtQuantity: urtQuantity,
      urtLabel: food.urtLabel,
      weightG: _round1(food.urtWeightG * urtQuantity),
      caloriesKcal: _round1(food.caloriesKcal * urtQuantity),
      proteinG: _round1(food.proteinG * urtQuantity),
      carbsG: _round1(food.carbsG * urtQuantity),
      fatG: _round1(food.fatG * urtQuantity),
      isUserConfirmed: true,
      updatedAt: now.toUtc(),
    );

    _logs = [log, ..._logs];
    await _recomputeAndPersist(profile, now: now);
    await _repo.addFoodLog(log);

    final effective = _summary!.effectiveTargetCalories;
    return prevConsumed < effective && _summary!.consumedCalories >= effective;
  }

  /// Optimistic 1-tap check-off for the next scheduled meal on `04_Beranda`.
  Future<bool> checkOffSchedule({
    required UserProfile profile,
    required MealSchedule schedule,
    DateTime? timestamp,
  }) async {
    await loadForProfile(profile, now: timestamp);
    final now = timestamp ?? DateTime.now();
    final current = _summary!;
    final prevConsumed = current.consumedCalories;

    final updatedSchedules = current.mealSchedules
        .map(
          (s) => s.id == schedule.id
              ? MealSchedule(
                  id: s.id,
                  mealSlot: s.mealSlot,
                  scheduledTimeHm: s.scheduledTimeHm,
                  foodItemId: s.foodItemId,
                  recipeId: s.recipeId,
                  displayTitle: s.displayTitle,
                  plannedCalories: s.plannedCalories,
                  plannedProteinG: s.plannedProteinG,
                  status: MealScheduleStatus.eaten,
                )
              : s,
        )
        .toList();

    final linkedFood =
        schedule.foodItemId != null ? _catalog[schedule.foodItemId!] : null;
    final log = FoodLog(
      id: 'log_${_uuid.v4().substring(0, 8)}',
      uid: profile.uid,
      logDate: current.dateId,
      mealSlot: schedule.mealSlot,
      loggedAt: now.toUtc(),
      sourceType: FoodLogSource.manual,
      foodItemId: schedule.foodItemId,
      recipeId: schedule.recipeId,
      foodName: schedule.displayTitle,
      urtQuantity: 1.0,
      urtLabel: linkedFood?.urtLabel ?? '1 porsi',
      weightG: linkedFood?.urtWeightG ?? 200,
      caloriesKcal: schedule.plannedCalories.toDouble(),
      proteinG: schedule.plannedProteinG.toDouble(),
      carbsG: linkedFood?.carbsG ??
          ((schedule.plannedCalories * 0.48) / 4).roundToDouble(),
      fatG: linkedFood?.fatG ??
          ((schedule.plannedCalories * 0.25) / 9).roundToDouble(),
      isUserConfirmed: true,
      updatedAt: now.toUtc(),
    );

    _logs = [log, ..._logs];
    _summary = DailySummary(
      dateId: current.dateId,
      uid: current.uid,
      baseTargetCalories: current.baseTargetCalories,
      recoveryAdjustmentKcal: current.recoveryAdjustmentKcal,
      effectiveTargetCalories: current.effectiveTargetCalories,
      targetProteinG: current.targetProteinG,
      targetCarbsG: current.targetCarbsG,
      targetFatG: current.targetFatG,
      consumedCalories: current.consumedCalories,
      consumedProteinG: current.consumedProteinG,
      consumedCarbsG: current.consumedCarbsG,
      consumedFatG: current.consumedFatG,
      isRecoveryMode: current.isRecoveryMode,
      mealSchedules: updatedSchedules,
      updatedAt: now.toUtc(),
    );

    // Optimistic UI update before awaiting persistence.
    notifyListeners();
    await _recomputeAndPersist(profile, now: now);
    await _repo.addFoodLog(log);

    final effective = _summary!.effectiveTargetCalories;
    return prevConsumed < effective && _summary!.consumedCalories >= effective;
  }

  /// Returns allergy-safe swaps ("Tukar Lauk") for a scheduled meal.
  List<SafeSubstituteOption> getSafeSwapsForSchedule(
    MealSchedule schedule,
    List<String> userConstraints,
  ) {
    final source =
        schedule.foodItemId != null ? _catalog[schedule.foodItemId!] : null;
    if (source == null) return const [];
    final curated = _swapCalc.findSafeSubstitutes(
      source: source,
      foodCatalog: _catalog,
      userConstraints: userConstraints,
    );
    if (curated.isNotEmpty) return curated;

    // Fallback: safe same-category local/TKPI foods if curated list is empty.
    return OpenDatasetService.instance.allFoods
        .where(
          (f) =>
              f.id != source.id &&
              f.category == source.category &&
              f.isSafeFor(userConstraints),
        )
        .take(3)
        .map(
          (f) => SafeSubstituteOption(
            food: f,
            equivalenceRatio: 1.0,
            reason: 'Alternatif setara yang aman untuk kondisimu',
            priceDeltaIdr: f.estimatedPriceIdr - source.estimatedPriceIdr,
          ),
        )
        .toList();
  }

  Future<void> swapScheduleFood({
    required MealSchedule schedule,
    required SafeSubstituteOption option,
  }) async {
    final current = _summary;
    if (current == null) return;

    final swappedCalories =
        (option.food.caloriesKcal * option.equivalenceRatio).round() + 180;
    final swappedProtein =
        (option.food.proteinG * option.equivalenceRatio).round() + 4;

    final updatedSchedules = current.mealSchedules
        .map(
          (s) => s.id == schedule.id
              ? MealSchedule(
                  id: s.id,
                  mealSlot: s.mealSlot,
                  scheduledTimeHm: s.scheduledTimeHm,
                  foodItemId: option.food.id,
                  displayTitle: '${option.food.name} & Sayur',
                  plannedCalories: swappedCalories,
                  plannedProteinG: swappedProtein,
                  status: MealScheduleStatus.pending,
                )
              : s,
        )
        .toList();

    _summary = DailySummary(
      dateId: current.dateId,
      uid: current.uid,
      baseTargetCalories: current.baseTargetCalories,
      recoveryAdjustmentKcal: current.recoveryAdjustmentKcal,
      effectiveTargetCalories: current.effectiveTargetCalories,
      targetProteinG: current.targetProteinG,
      targetCarbsG: current.targetCarbsG,
      targetFatG: current.targetFatG,
      consumedCalories: current.consumedCalories,
      consumedProteinG: current.consumedProteinG,
      consumedCarbsG: current.consumedCarbsG,
      consumedFatG: current.consumedFatG,
      isRecoveryMode: current.isRecoveryMode,
      mealSchedules: updatedSchedules,
      updatedAt: DateTime.now().toUtc(),
    );
    notifyListeners();
    await _repo.saveDailySummary(_summary!);
  }

  Future<void> deleteFoodLog({
    required UserProfile profile,
    required String logId,
  }) async {
    final current = _summary;
    if (current == null) return;
    _logs = _logs.where((l) => l.id != logId).toList();
    await _recomputeAndPersist(profile);
    await _repo.deleteFoodLog(profile.uid, current.dateId, logId);
  }

  void clear() {
    _summary = null;
    _logs = const [];
    _activeRecoveryPlan = null;
    _loadedUid = null;
    _loadedDateId = null;
    notifyListeners();
  }

  Future<void> _syncSummaryTargetsWithProfile(UserProfile profile) async {
    final current = _summary;
    if (current == null) return;

    final hasUnsafePending = current.mealSchedules.any((s) {
      if (s.status != MealScheduleStatus.pending || s.foodItemId == null) {
        return false;
      }
      final food = _catalog[s.foodItemId!];
      return food != null && !food.isSafeFor(profile.healthConstraints);
    });

    final needsRefresh =
        hasUnsafePending ||
            current.baseTargetCalories != profile.targetCalories ||
            current.targetProteinG != profile.targetProteinG ||
            current.targetCarbsG != profile.targetCarbsG ||
            current.targetFatG != profile.targetFatG;
    if (!needsRefresh) return;

    if (hasUnsafePending) {
      final safeDefaults = _buildSafeDefaultSchedules(profile);
      final replaced = current.mealSchedules.map((s) {
        if (s.status != MealScheduleStatus.pending) return s;
        return safeDefaults.firstWhere(
          (d) => d.mealSlot == s.mealSlot,
          orElse: () => s,
        );
      }).toList();
      _summary = DailySummary(
        dateId: current.dateId,
        uid: current.uid,
        baseTargetCalories: current.baseTargetCalories,
        recoveryAdjustmentKcal: current.recoveryAdjustmentKcal,
        effectiveTargetCalories: current.effectiveTargetCalories,
        targetProteinG: current.targetProteinG,
        targetCarbsG: current.targetCarbsG,
        targetFatG: current.targetFatG,
        consumedCalories: current.consumedCalories,
        consumedProteinG: current.consumedProteinG,
        consumedCarbsG: current.consumedCarbsG,
        consumedFatG: current.consumedFatG,
        isRecoveryMode: current.isRecoveryMode,
        mealSchedules: replaced,
        updatedAt: DateTime.now().toUtc(),
      );
    }

    await _recomputeAndPersist(profile);
  }

  Future<void> _recomputeAndPersist(
    UserProfile profile, {
    DateTime? now,
  }) async {
    final current = _summary!;
    final ts = now ?? DateTime.now();

    final consumedKcal = _round1(_sum(_logs, (l) => l.caloriesKcal));
    final consumedP = _round1(_sum(_logs, (l) => l.proteinG));
    final consumedK = _round1(_sum(_logs, (l) => l.carbsG));
    final consumedL = _round1(_sum(_logs, (l) => l.fatG));

    // Evaluate Mode Penyeimbang (Cheat Recovery) against >200 kcal surplus.
    final recoveryEval = _recoveryCalc.evaluate(
      planId: 'rec_${current.dateId}',
      uid: profile.uid,
      triggerDate: current.dateId,
      baseTargetCalories: profile.targetCalories,
      bmr: profile.bmr,
      consumedCalories: consumedKcal,
      autoRecoveryEnabled: profile.settings.autoRecovery,
      timestamp: ts,
    );

    if (recoveryEval.triggered && recoveryEval.plan != null) {
      _activeRecoveryPlan = recoveryEval.plan;
      await _repo.saveRecoveryPlan(recoveryEval.plan!);
    } else if (_activeRecoveryPlan?.triggerDate == current.dateId) {
      final cancelled = CheatRecoveryPlan(
        id: _activeRecoveryPlan!.id,
        uid: _activeRecoveryPlan!.uid,
        triggerDate: _activeRecoveryPlan!.triggerDate,
        excessCalories: _activeRecoveryPlan!.excessCalories,
        redistributeDays: _activeRecoveryPlan!.redistributeDays,
        dailyDeductionKcal: _activeRecoveryPlan!.dailyDeductionKcal,
        status: RecoveryPlanStatus.cancelled,
        createdAt: _activeRecoveryPlan!.createdAt,
      );
      _activeRecoveryPlan = null;
      await _repo.saveRecoveryPlan(cancelled);
    }

    final activePlan = _activeRecoveryPlan;
    final carryDeduction = _carryOverDeductionForDate(activePlan, current.dateId);
    final isTodayTriggered =
        activePlan != null && activePlan.triggerDate == current.dateId;

    final effectiveTarget = (profile.targetCalories - carryDeduction)
        .clamp(profile.bmr, profile.targetCalories);
    final adjustmentDisplay = isTodayTriggered
        ? -activePlan.dailyDeductionKcal
        : (carryDeduction > 0 ? -carryDeduction : 0);

    _summary = DailySummary(
      dateId: current.dateId,
      uid: profile.uid,
      baseTargetCalories: profile.targetCalories,
      recoveryAdjustmentKcal: adjustmentDisplay,
      effectiveTargetCalories: effectiveTarget,
      targetProteinG: profile.targetProteinG,
      targetCarbsG: profile.targetCarbsG,
      targetFatG: profile.targetFatG,
      consumedCalories: consumedKcal,
      consumedProteinG: consumedP,
      consumedCarbsG: consumedK,
      consumedFatG: consumedL,
      isRecoveryMode: isTodayTriggered || carryDeduction > 0,
      mealSchedules: current.mealSchedules,
      updatedAt: ts.toUtc(),
    );
    notifyListeners();
    await _repo.saveDailySummary(_summary!);
  }

  int _carryOverDeductionForDate(CheatRecoveryPlan? plan, String dateId) {
    if (plan == null || plan.status != RecoveryPlanStatus.active) return 0;
    if (plan.triggerDate == dateId) return 0;
    final trigger = DateTime.tryParse(plan.triggerDate);
    final target = DateTime.tryParse(dateId);
    if (trigger == null || target == null) return 0;
    final diffDays = target.difference(trigger).inDays;
    if (diffDays >= 1 && diffDays <= plan.redistributeDays) {
      return plan.dailyDeductionKcal;
    }
    return 0;
  }

  List<MealSchedule> _buildSafeDefaultSchedules(UserProfile profile) {
    final constraints = profile.healthConstraints;
    FoodItem pickSafe(List<String> preferredIds, FoodCategory fallbackCat) {
      for (final id in preferredIds) {
        final f = _catalog[id];
        if (f != null && f.isSafeFor(constraints)) return f;
      }
      return MasterSeedData.foodItems.firstWhere(
        (f) => f.category == fallbackCat && f.isSafeFor(constraints),
        orElse: () => MasterSeedData.foodItems.first,
      );
    }

    final breakfastFood = pickSafe(
      const ['telur_rebus', 'tempe_kukus', 'oatmeal'],
      FoodCategory.protein,
    );
    final lunchFood = pickSafe(
      const ['dada_ayam_panggang', 'tempe_kukus', 'ikan_kembung_bakar'],
      FoodCategory.protein,
    );
    final dinnerFood = pickSafe(
      const ['ikan_kembung_bakar', 'dada_ayam_panggang', 'tempe_kukus'],
      FoodCategory.protein,
    );

    String timeFor(String slot, String fallback) {
      for (final r in profile.settings.reminders) {
        if (r.mealSlot == slot) return r.timeHm;
      }
      return fallback;
    }

    return [
      MealSchedule(
        id: 'sched_breakfast',
        mealSlot: MealSlot.breakfast,
        scheduledTimeHm: timeFor('breakfast', '07:30'),
        foodItemId: breakfastFood.id,
        displayTitle: '${breakfastFood.name} & Roti',
        plannedCalories: (breakfastFood.caloriesKcal + 185).round(),
        plannedProteinG: (breakfastFood.proteinG + 5).round(),
      ),
      MealSchedule(
        id: 'sched_lunch',
        mealSlot: MealSlot.lunch,
        scheduledTimeHm: timeFor('lunch', '12:30'),
        foodItemId: lunchFood.id,
        displayTitle: '${lunchFood.name} & Nasi',
        plannedCalories: (lunchFood.caloriesKcal + 230).round(),
        plannedProteinG: (lunchFood.proteinG + 6).round(),
      ),
      MealSchedule(
        id: 'sched_dinner',
        mealSlot: MealSlot.dinner,
        scheduledTimeHm: timeFor('dinner', '18:30'),
        foodItemId: dinnerFood.id,
        displayTitle: '${dinnerFood.name} & Sayur',
        plannedCalories: (dinnerFood.caloriesKcal + 210).round(),
        plannedProteinG: (dinnerFood.proteinG + 5).round(),
      ),
    ];
  }

  double _sum(List<FoodLog> list, double Function(FoodLog) pick) =>
      list.fold(0.0, (acc, item) => acc + pick(item));

  double _round1(double v) => (v * 10).round() / 10;
}
