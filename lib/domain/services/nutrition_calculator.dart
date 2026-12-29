import '../../data/models/models.dart';

class NutritionTargetResult {
  final int bmr;
  final int tdee;
  final int targetCalories;
  final int targetProteinG;
  final int targetCarbsG;
  final int targetFatG;
  final bool hitSafetyFloor;
  final String? safetyWarning;

  const NutritionTargetResult({
    required this.bmr,
    required this.tdee,
    required this.targetCalories,
    required this.targetProteinG,
    required this.targetCarbsG,
    required this.targetFatG,
    this.hitSafetyFloor = false,
    this.safetyWarning,
  });
}

/// Pure Mifflin-St Jeor BMR, TDEE, and Macro target calculator with medical guardrails.
class NutritionCalculator {
  const NutritionCalculator();

  static const double maxSafeWeeklyLossKg = 1.0;

  int calculateBmr({
    required Gender gender,
    required double weightKg,
    required double heightCm,
    required int ageYears,
  }) {
    if (weightKg <= 0 || heightCm <= 0 || ageYears <= 0) {
      throw ArgumentError('Weight, height, and age must be positive values.');
    }
    final base = (10 * weightKg) + (6.25 * heightCm) - (5 * ageYears);
    final adjusted = gender == Gender.male ? base + 5 : base - 161;
    return adjusted.round();
  }

  double activityMultiplier(ActivityLevel level) => switch (level) {
        ActivityLevel.sedentary => 1.20,
        ActivityLevel.light => 1.375,
        ActivityLevel.moderate => 1.55,
        ActivityLevel.active => 1.725,
      };

  int calculateTdee({
    required int bmr,
    required ActivityLevel activityLevel,
  }) {
    return (bmr * activityMultiplier(activityLevel)).round();
  }

  NutritionTargetResult calculateTargets({
    required Gender gender,
    required double currentWeightKg,
    required double targetWeightKg,
    required double heightCm,
    required int ageYears,
    required ActivityLevel activityLevel,
    required GoalType goalType,
    MacroRatios macroRatios =
        const MacroRatios(carbsPct: 50, proteinPct: 25, fatPct: 25),
    double? requestedWeeklyLossKg,
  }) {
    final bmr = calculateBmr(
      gender: gender,
      weightKg: currentWeightKg,
      heightCm: heightCm,
      ageYears: ageYears,
    );
    final tdee = calculateTdee(bmr: bmr, activityLevel: activityLevel);

    String? warning;
    var hitFloor = false;
    int rawTarget;

    switch (goalType) {
      case GoalType.loseWeight:
        var pace = requestedWeeklyLossKg ?? 0.35;
        if (pace > maxSafeWeeklyLossKg) {
          warning =
              'Target turun ${pace.toStringAsFixed(1)} kg/minggu terlalu ekstrem. '
              'Disesuaikan ke batas aman maksimal 1.0 kg/minggu.';
          pace = maxSafeWeeklyLossKg;
        }
        // ~7700 kcal per kg body weight -> daily deficit capped gently at 500 kcal
        final dailyDeficit = ((pace * 7700) / 7).round().clamp(250, 500);
        rawTarget = tdee - dailyDeficit;
        if (rawTarget < bmr) {
          rawTarget = bmr;
          hitFloor = true;
          warning ??=
              'Target kalori dijaga minimal setara BMR ($bmr kkal) agar aman untuk metabolisme.';
        }
      case GoalType.gainMuscle:
        rawTarget = tdee + 300;
      case GoalType.maintain:
      case GoalType.medical:
        rawTarget = tdee;
    }

    final proteinG = ((rawTarget * (macroRatios.proteinPct / 100)) / 4).round();
    final carbsG = ((rawTarget * (macroRatios.carbsPct / 100)) / 4).round();
    final fatG = ((rawTarget * (macroRatios.fatPct / 100)) / 9).round();

    return NutritionTargetResult(
      bmr: bmr,
      tdee: tdee,
      targetCalories: rawTarget,
      targetProteinG: proteinG,
      targetCarbsG: carbsG,
      targetFatG: fatG,
      hitSafetyFloor: hitFloor,
      safetyWarning: warning,
    );
  }
}
