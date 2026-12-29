enum FoodCategory { staple, protein, vegetable, fruit, snack, drink, condiment }

enum MealSlot { breakfast, lunch, dinner, snack }

enum MealScheduleStatus { pending, eaten, swapped, skipped }

enum FoodLogSource { manual, widgetQuick, aiCamera, aiRecipe }

enum RecoveryPlanStatus { active, completed, cancelled }

class FoodSubstitute {
  final String substituteFoodId;
  final double equivalenceRatio;
  final String reason;

  const FoodSubstitute({
    required this.substituteFoodId,
    required this.equivalenceRatio,
    required this.reason,
  });

  Map<String, dynamic> toMap() => {
        'substitute_food_id': substituteFoodId,
        'equivalence_ratio': equivalenceRatio,
        'reason': reason,
      };

  factory FoodSubstitute.fromMap(Map<String, dynamic> map) => FoodSubstitute(
        substituteFoodId: map['substitute_food_id'] as String,
        equivalenceRatio: (map['equivalence_ratio'] as num).toDouble(),
        reason: map['reason'] as String,
      );
}

class FoodItem {
  final String id;
  final String name;
  final FoodCategory category;
  final bool isRawIngredient;
  final String urtLabel;
  final double urtWeightG;
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sodiumMg;
  final double sugarG;
  final int estimatedPriceIdr;
  final List<String> excludedConstraints;
  final List<FoodSubstitute> substitutes;

  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    this.isRawIngredient = false,
    required this.urtLabel,
    required this.urtWeightG,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.fiberG = 0,
    this.sodiumMg = 0,
    this.sugarG = 0,
    required this.estimatedPriceIdr,
    this.excludedConstraints = const [],
    this.substitutes = const [],
  });

  bool isSafeFor(Iterable<String> userConstraints) {
    final userSet = userConstraints.toSet();
    return !excludedConstraints.any(userSet.contains);
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category.name,
        'is_raw_ingredient': isRawIngredient,
        'urt_label': urtLabel,
        'urt_weight_g': urtWeightG,
        'calories_kcal': caloriesKcal,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'fiber_g': fiberG,
        'sodium_mg': sodiumMg,
        'sugar_g': sugarG,
        'estimated_price_idr': estimatedPriceIdr,
        'excluded_constraints': excludedConstraints,
        'substitutes': substitutes.map((s) => s.toMap()).toList(),
      };

  factory FoodItem.fromMap(Map<String, dynamic> map) => FoodItem(
        id: map['id'] as String,
        name: map['name'] as String,
        category: FoodCategory.values.byName(map['category'] as String),
        isRawIngredient: map['is_raw_ingredient'] as bool? ?? false,
        urtLabel: map['urt_label'] as String,
        urtWeightG: (map['urt_weight_g'] as num).toDouble(),
        caloriesKcal: (map['calories_kcal'] as num).toDouble(),
        proteinG: (map['protein_g'] as num).toDouble(),
        carbsG: (map['carbs_g'] as num).toDouble(),
        fatG: (map['fat_g'] as num).toDouble(),
        fiberG: (map['fiber_g'] as num? ?? 0).toDouble(),
        sodiumMg: (map['sodium_mg'] as num? ?? 0).toDouble(),
        sugarG: (map['sugar_g'] as num? ?? 0).toDouble(),
        estimatedPriceIdr: (map['estimated_price_idr'] as num).toInt(),
        excludedConstraints:
            List<String>.from(map['excluded_constraints'] as List? ?? const []),
        substitutes: (map['substitutes'] as List<dynamic>? ?? const [])
            .map((e) => FoodSubstitute.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class MealSchedule {
  final String id;
  final MealSlot mealSlot;
  final String scheduledTimeHm;
  final String? foodItemId;
  final String? recipeId;
  final String displayTitle;
  final int plannedCalories;
  final int plannedProteinG;
  final MealScheduleStatus status;

  const MealSchedule({
    required this.id,
    required this.mealSlot,
    required this.scheduledTimeHm,
    this.foodItemId,
    this.recipeId,
    required this.displayTitle,
    required this.plannedCalories,
    required this.plannedProteinG,
    this.status = MealScheduleStatus.pending,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'meal_slot': mealSlot.name,
        'scheduled_time_hm': scheduledTimeHm,
        'food_item_id': foodItemId,
        'recipe_id': recipeId,
        'display_title': displayTitle,
        'planned_calories': plannedCalories,
        'planned_protein_g': plannedProteinG,
        'status': status.name,
      };

  factory MealSchedule.fromMap(Map<String, dynamic> map) => MealSchedule(
        id: map['id'] as String,
        mealSlot: MealSlot.values.byName(map['meal_slot'] as String),
        scheduledTimeHm: map['scheduled_time_hm'] as String,
        foodItemId: map['food_item_id'] as String?,
        recipeId: map['recipe_id'] as String?,
        displayTitle: map['display_title'] as String,
        plannedCalories: (map['planned_calories'] as num).toInt(),
        plannedProteinG: (map['planned_protein_g'] as num).toInt(),
        status: MealScheduleStatus.values.byName(map['status'] as String),
      );
}

class FoodLog {
  final String id;
  final String uid;
  final String logDate;
  final MealSlot mealSlot;
  final DateTime loggedAt;
  final FoodLogSource sourceType;
  final String? foodItemId;
  final String? recipeId;
  final String foodName;
  final double urtQuantity;
  final String urtLabel;
  final double weightG;
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String? photoUrl;
  final double? aiConfidence;
  final bool isUserConfirmed;
  final DateTime updatedAt;

  const FoodLog({
    required this.id,
    required this.uid,
    required this.logDate,
    required this.mealSlot,
    required this.loggedAt,
    required this.sourceType,
    this.foodItemId,
    this.recipeId,
    required this.foodName,
    required this.urtQuantity,
    required this.urtLabel,
    required this.weightG,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.photoUrl,
    this.aiConfidence,
    required this.isUserConfirmed,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'log_date': logDate,
        'meal_slot': mealSlot.name,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        'source_type': sourceType.name,
        'food_item_id': foodItemId,
        'recipe_id': recipeId,
        'food_name': foodName,
        'urt_quantity': urtQuantity,
        'urt_label': urtLabel,
        'weight_g': weightG,
        'calories_kcal': caloriesKcal,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'photo_url': photoUrl,
        'ai_confidence': aiConfidence,
        'is_user_confirmed': isUserConfirmed,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory FoodLog.fromMap(Map<String, dynamic> map) => FoodLog(
        id: map['id'] as String,
        uid: map['uid'] as String,
        logDate: map['log_date'] as String,
        mealSlot: MealSlot.values.byName(map['meal_slot'] as String),
        loggedAt: DateTime.parse(map['logged_at'] as String),
        sourceType: FoodLogSource.values.byName(map['source_type'] as String),
        foodItemId: map['food_item_id'] as String?,
        recipeId: map['recipe_id'] as String?,
        foodName: map['food_name'] as String,
        urtQuantity: (map['urt_quantity'] as num).toDouble(),
        urtLabel: map['urt_label'] as String,
        weightG: (map['weight_g'] as num).toDouble(),
        caloriesKcal: (map['calories_kcal'] as num).toDouble(),
        proteinG: (map['protein_g'] as num).toDouble(),
        carbsG: (map['carbs_g'] as num).toDouble(),
        fatG: (map['fat_g'] as num).toDouble(),
        photoUrl: map['photo_url'] as String?,
        aiConfidence: (map['ai_confidence'] as num?)?.toDouble(),
        isUserConfirmed: map['is_user_confirmed'] as bool,
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}

class DailySummary {
  final String dateId;
  final String uid;
  final int baseTargetCalories;
  final int recoveryAdjustmentKcal;
  final int effectiveTargetCalories;
  final int targetProteinG;
  final int targetCarbsG;
  final int targetFatG;
  final double consumedCalories;
  final double consumedProteinG;
  final double consumedCarbsG;
  final double consumedFatG;
  final bool isRecoveryMode;
  final List<MealSchedule> mealSchedules;
  final DateTime updatedAt;

  const DailySummary({
    required this.dateId,
    required this.uid,
    required this.baseTargetCalories,
    this.recoveryAdjustmentKcal = 0,
    required this.effectiveTargetCalories,
    required this.targetProteinG,
    required this.targetCarbsG,
    required this.targetFatG,
    required this.consumedCalories,
    required this.consumedProteinG,
    required this.consumedCarbsG,
    required this.consumedFatG,
    this.isRecoveryMode = false,
    this.mealSchedules = const [],
    required this.updatedAt,
  });

  int get remainingCalories => (effectiveTargetCalories - consumedCalories).round();

  Map<String, dynamic> toMap() => {
        'date_id': dateId,
        'uid': uid,
        'base_target_calories': baseTargetCalories,
        'recovery_adjustment_kcal': recoveryAdjustmentKcal,
        'effective_target_calories': effectiveTargetCalories,
        'target_protein_g': targetProteinG,
        'target_carbs_g': targetCarbsG,
        'target_fat_g': targetFatG,
        'consumed_calories': consumedCalories,
        'consumed_protein_g': consumedProteinG,
        'consumed_carbs_g': consumedCarbsG,
        'consumed_fat_g': consumedFatG,
        'is_recovery_mode': isRecoveryMode,
        'meal_schedules': mealSchedules.map((m) => m.toMap()).toList(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory DailySummary.fromMap(Map<String, dynamic> map) => DailySummary(
        dateId: map['date_id'] as String,
        uid: map['uid'] as String,
        baseTargetCalories: (map['base_target_calories'] as num).toInt(),
        recoveryAdjustmentKcal:
            (map['recovery_adjustment_kcal'] as num? ?? 0).toInt(),
        effectiveTargetCalories:
            (map['effective_target_calories'] as num).toInt(),
        targetProteinG: (map['target_protein_g'] as num).toInt(),
        targetCarbsG: (map['target_carbs_g'] as num).toInt(),
        targetFatG: (map['target_fat_g'] as num).toInt(),
        consumedCalories: (map['consumed_calories'] as num).toDouble(),
        consumedProteinG: (map['consumed_protein_g'] as num).toDouble(),
        consumedCarbsG: (map['consumed_carbs_g'] as num).toDouble(),
        consumedFatG: (map['consumed_fat_g'] as num).toDouble(),
        isRecoveryMode: map['is_recovery_mode'] as bool? ?? false,
        mealSchedules: (map['meal_schedules'] as List<dynamic>? ?? const [])
            .map((e) => MealSchedule.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}

class CheatRecoveryPlan {
  final String id;
  final String uid;
  final String triggerDate;
  final int excessCalories;
  final int redistributeDays;
  final int dailyDeductionKcal;
  final RecoveryPlanStatus status;
  final DateTime createdAt;

  const CheatRecoveryPlan({
    required this.id,
    required this.uid,
    required this.triggerDate,
    required this.excessCalories,
    required this.redistributeDays,
    required this.dailyDeductionKcal,
    required this.status,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'trigger_date': triggerDate,
        'excess_calories': excessCalories,
        'redistribute_days': redistributeDays,
        'daily_deduction_kcal': dailyDeductionKcal,
        'status': status.name,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory CheatRecoveryPlan.fromMap(Map<String, dynamic> map) =>
      CheatRecoveryPlan(
        id: map['id'] as String,
        uid: map['uid'] as String,
        triggerDate: map['trigger_date'] as String,
        excessCalories: (map['excess_calories'] as num).toInt(),
        redistributeDays: (map['redistribute_days'] as num).toInt(),
        dailyDeductionKcal: (map['daily_deduction_kcal'] as num).toInt(),
        status: RecoveryPlanStatus.values.byName(map['status'] as String),
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
