import 'dart:math' as math;

import '../../data/models/models.dart';

class CheatRecoveryResult {
  final CheatRecoveryPlan? plan;
  final bool triggered;
  final bool cappedByBmrFloor;
  final String message;

  const CheatRecoveryResult({
    this.plan,
    required this.triggered,
    this.cappedByBmrFloor = false,
    required this.message,
  });
}

/// Computes gentle multi-day calorie redistribution ("Mode Penyeimbang")
/// whenever daily intake exceeds target by > 200 kcal, without ever dipping below BMR.
class CheatRecoveryCalculator {
  const CheatRecoveryCalculator();

  static const int surplusThresholdKcal = 200;

  CheatRecoveryResult evaluate({
    required String planId,
    required String uid,
    required String triggerDate,
    required int baseTargetCalories,
    required int bmr,
    required double consumedCalories,
    required bool autoRecoveryEnabled,
    DateTime? timestamp,
  }) {
    final excess = (consumedCalories - baseTargetCalories).round();
    if (!autoRecoveryEnabled || excess <= surplusThresholdKcal) {
      return const CheatRecoveryResult(
        triggered: false,
        message: 'Asupan masih dalam batas normal, tidak perlu penyeimbang.',
      );
    }

    final maxSafeDeduction = math.max(0, baseTargetCalories - bmr);
    if (maxSafeDeduction == 0) {
      return const CheatRecoveryResult(
        triggered: false,
        cappedByBmrFloor: true,
        message:
            'Target harian sudah setara BMR. Lanjutkan pola normal besok tanpa pemotongan kalori.',
      );
    }

    final days = excess > 500 ? 3 : 2;
    final rawDeduction = (excess / days).ceil();
    final safeDeduction = math.min(rawDeduction, maxSafeDeduction);
    final wasCapped = safeDeduction < rawDeduction;

    final plan = CheatRecoveryPlan(
      id: planId,
      uid: uid,
      triggerDate: triggerDate,
      excessCalories: excess,
      redistributeDays: days,
      dailyDeductionKcal: safeDeduction,
      status: RecoveryPlanStatus.active,
      createdAt: (timestamp ?? DateTime.now()).toUtc(),
    );

    return CheatRecoveryResult(
      plan: plan,
      triggered: true,
      cappedByBmrFloor: wasCapped,
      message:
          'Surplus $excess kkal dibagi ringan -$safeDeduction kkal/hari selama $days hari.',
    );
  }
}
