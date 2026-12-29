import 'dart:io';

import 'package:capymeal/data/models/models.dart';
import 'package:capymeal/data/seed/firestore_seeder.dart';
import 'package:capymeal/data/seed/master_seed_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fase 1 Audit — Master Seed Data Integrity', () {
    test('has exact required counts & unique IDs across all master sets', () {
      expect(MasterSeedData.healthConstraints.length, 7);
      expect(MasterSeedData.sawCriteria.length, 6);
      expect(MasterSeedData.dietPatterns.length, 7);
      expect(MasterSeedData.foodItems.length, greaterThanOrEqualTo(40));
      expect(MasterSeedData.curatedRecipes.length, greaterThanOrEqualTo(5));

      expect(
        MasterSeedData.healthConstraints.map((e) => e.id).toSet().length,
        MasterSeedData.healthConstraints.length,
      );
      expect(
        MasterSeedData.sawCriteria.map((e) => e.code).toSet().length,
        MasterSeedData.sawCriteria.length,
      );
      expect(
        MasterSeedData.dietPatterns.map((e) => e.id).toSet().length,
        MasterSeedData.dietPatterns.length,
      );
      expect(
        MasterSeedData.foodItems.map((e) => e.id).toSet().length,
        MasterSeedData.foodItems.length,
      );
      expect(
        MasterSeedData.curatedRecipes.map((e) => e.id).toSet().length,
        MasterSeedData.curatedRecipes.length,
      );
    });

    test('SAW criteria default weights sum to 1.0 and have valid types', () {
      final weightSum = MasterSeedData.sawCriteria
          .fold<double>(0, (sum, c) => sum + c.defaultWeight);
      expect(weightSum, closeTo(1.0, 1e-9));

      final c3 = MasterSeedData.sawCriteria.firstWhere((c) => c.code == 'C3');
      expect(c3.attributeType, SawAttributeType.cost);
      for (final c in MasterSeedData.sawCriteria.where((c) => c.code != 'C3')) {
        expect(c.attributeType, SawAttributeType.benefit);
      }
    });

    test('all diet patterns have valid macro ratios (sum=100) and valid constraints', () {
      final validConstraintIds =
          MasterSeedData.healthConstraints.map((c) => c.id).toSet();

      for (final pattern in [
        ...MasterSeedData.dietPatterns,
        MasterSeedData.safeFallbackPattern,
      ]) {
        final r = pattern.macroRatios;
        expect(r.carbsPct + r.proteinPct + r.fatPct, 100);
        expect(pattern.estimatedDailyCostIdr, greaterThan(0));
        for (final ex in pattern.excludedConstraints) {
          expect(
            validConstraintIds.contains(ex),
            isTrue,
            reason: 'Unknown excludedConstraint "$ex" on ${pattern.id}',
          );
        }
        for (final sup in pattern.supportedConditions) {
          expect(
            validConstraintIds.contains(sup),
            isTrue,
            reason: 'Unknown supportedCondition "$sup" on ${pattern.id}',
          );
        }
        expect(pattern.baseCriteriaScores.keys, containsAll(['C4', 'C5', 'C6']));
      }
    });

    test('all 42 food items & 15+ substitutions have valid nutrition & referential integrity', () {
      final validConstraintIds =
          MasterSeedData.healthConstraints.map((c) => c.id).toSet();
      final foodMap = MasterSeedData.foodById;
      var totalSubstitutions = 0;

      for (final food in MasterSeedData.foodItems) {
        expect(food.urtWeightG, greaterThan(0));
        expect(food.caloriesKcal, greaterThanOrEqualTo(0));
        expect(food.proteinG, greaterThanOrEqualTo(0));
        expect(food.carbsG, greaterThanOrEqualTo(0));
        expect(food.fatG, greaterThanOrEqualTo(0));
        expect(food.estimatedPriceIdr, greaterThan(0));

        // Sanity check: 4P + 4K + 9L should be within reasonable TKPI variance of caloriesKcal
        final macroKcal =
            (food.proteinG * 4) + (food.carbsG * 4) + (food.fatG * 9);
        expect(
          (macroKcal - food.caloriesKcal).abs(),
          lessThanOrEqualTo(35),
          reason:
              'Macro kcal ($macroKcal) diverges too far from caloriesKcal (${food.caloriesKcal}) for ${food.id}',
        );

        for (final ex in food.excludedConstraints) {
          expect(
            validConstraintIds.contains(ex),
            isTrue,
            reason: 'Unknown constraint "$ex" on food ${food.id}',
          );
        }
        for (final sub in food.substitutes) {
          totalSubstitutions++;
          expect(
            sub.substituteFoodId,
            isNot(equals(food.id)),
            reason: 'Self-substitution on ${food.id}',
          );
          expect(
            foodMap.containsKey(sub.substituteFoodId),
            isTrue,
            reason:
                'Missing substitute target "${sub.substituteFoodId}" on ${food.id}',
          );
          expect(sub.equivalenceRatio, greaterThan(0));
        }
      }

      expect(totalSubstitutions, greaterThanOrEqualTo(15));
    });

    test('curated recipes match deterministic DB nutrition totals exactly', () {
      final foodMap = MasterSeedData.foodById;

      for (final recipe in MasterSeedData.curatedRecipes) {
        expect(recipe.ingredients, isNotEmpty);
        expect(recipe.steps, isNotEmpty);

        double calcKcal = 0, calcP = 0, calcK = 0, calcL = 0;
        for (final ing in recipe.ingredients) {
          final food = foodMap[ing.foodItemId];
          expect(
            food,
            isNotNull,
            reason: 'Missing foodItemId "${ing.foodItemId}" in ${recipe.id}',
          );
          final ratio = ing.quantityG / food!.urtWeightG;
          calcKcal += food.caloriesKcal * ratio;
          calcP += food.proteinG * ratio;
          calcK += food.carbsG * ratio;
          calcL += food.fatG * ratio;
        }

        expect(recipe.totalCalories, closeTo(calcKcal, 0.5), reason: recipe.id);
        expect(recipe.totalProteinG, closeTo(calcP, 0.2), reason: recipe.id);
        expect(recipe.totalCarbsG, closeTo(calcK, 0.2), reason: recipe.id);
        expect(recipe.totalFatG, closeTo(calcL, 0.2), reason: recipe.id);
      }
    });
  });

  group('Fase 1 Audit — Model Serialization Round-Trip & Firestore Rules', () {
    test('all model classes serialize & deserialize cleanly via toMap/fromMap', () {
      final now = DateTime.utc(2026, 12, 27, 12, 0, 0);

      final user = UserProfile(
        uid: 'u1',
        fullName: 'Irghazi Ramadhan',
        email: 'irghazi@email.com',
        gender: Gender.male,
        birthDate: DateTime.utc(2003, 5, 12),
        heightCm: 170,
        currentWeightKg: 72,
        targetWeightKg: 65,
        activityLevel: ActivityLevel.moderate,
        goalType: GoalType.loseWeight,
        dailyBudgetIdr: 35000,
        eatingStyle: EatingStyle.mixed,
        cookingEquipment: CookingEquipment.riceCooker,
        bmr: 1680,
        tdee: 2350,
        targetCalories: 1950,
        targetProteinG: 95,
        targetCarbsG: 220,
        targetFatG: 55,
        healthConstraints: const ['halal', 'allergy_seafood', 'gerd'],
        activePatternId: 'ekonomis_seimbang',
        updatedAt: now,
      );
      final user2 = UserProfile.fromMap(user.toMap());
      expect(user2.uid, user.uid);
      expect(user2.healthConstraints, user.healthConstraints);
      expect(user2.settings.reminders.length, 3);

      final hc2 = HealthConstraint.fromMap(
        MasterSeedData.healthConstraints.first.toMap(),
      );
      expect(hc2.code, 'HALAL');

      final dp2 = DietPattern.fromMap(MasterSeedData.dietPatterns.last.toMap());
      expect(dp2.id, 'ekonomis_seimbang');
      expect(dp2.macroRatios.proteinPct, 25);

      final food2 = FoodItem.fromMap(MasterSeedData.foodItems.first.toMap());
      expect(food2.substitutes.length, 2);

      final eval = SawEvaluation(
        id: 'eval-1',
        uid: 'u1',
        triggerType: SawTriggerType.onboarding,
        weightsSnapshot: const {'C1': 0.22, 'C3': 0.25},
        selectedPatternId: 'ekonomis_seimbang',
        results: const [
          SawAlternativeResult(
            patternId: 'ekonomis_seimbang',
            patternName: 'Ekonomis Gizi Seimbang',
            isFilteredOut: false,
            breakdown: [
              CriterionBreakdown(
                criterionCode: 'C3',
                uiLabel: 'Budget',
                rawValue: 32000,
                normalizedValue: 1.0,
                weightedValue: 0.25,
                displayScore: 100,
              ),
            ],
            finalScore: 0.892,
            matchPercent: 89,
            rank: 1,
          ),
        ],
        createdAt: now,
      );
      final eval2 = SawEvaluation.fromMap(eval.toMap());
      expect(eval2.results.single.matchPercent, 89);

      final summary = DailySummary(
        dateId: '2026-12-27',
        uid: 'u1',
        baseTargetCalories: 1950,
        recoveryAdjustmentKcal: -160,
        effectiveTargetCalories: 1790,
        targetProteinG: 95,
        targetCarbsG: 220,
        targetFatG: 55,
        consumedCalories: 1150,
        consumedProteinG: 42,
        consumedCarbsG: 110,
        consumedFatG: 35,
        isRecoveryMode: true,
        mealSchedules: const [
          MealSchedule(
            id: 'ms1',
            mealSlot: MealSlot.dinner,
            scheduledTimeHm: '18:30',
            displayTitle: 'Ikan Kembung & Bayam',
            plannedCalories: 480,
            plannedProteinG: 32,
          ),
        ],
        updatedAt: now,
      );
      final summary2 = DailySummary.fromMap(summary.toMap());
      expect(summary2.remainingCalories, 640);
      expect(summary2.mealSchedules.single.mealSlot, MealSlot.dinner);

      final log = FoodLog(
        id: 'uuid-1',
        uid: 'u1',
        logDate: '2026-12-27',
        mealSlot: MealSlot.lunch,
        loggedAt: now,
        sourceType: FoodLogSource.aiCamera,
        foodItemId: 'ayam_goreng',
        foodName: 'Ayam goreng',
        urtQuantity: 1,
        urtLabel: '1 potong sedang',
        weightG: 100,
        caloriesKcal: 246,
        proteinG: 24,
        carbsG: 4,
        fatG: 15,
        aiConfidence: 0.94,
        isUserConfirmed: true,
        updatedAt: now,
      );
      final log2 = FoodLog.fromMap(log.toMap());
      expect(log2.isUserConfirmed, isTrue);
      expect(log2.aiConfidence, 0.94);

      final recPlan = CheatRecoveryPlan(
        id: 'rp1',
        uid: 'u1',
        triggerDate: '2026-12-26',
        excessCalories: 320,
        redistributeDays: 2,
        dailyDeductionKcal: 160,
        status: RecoveryPlanStatus.active,
        createdAt: now,
      );
      expect(CheatRecoveryPlan.fromMap(recPlan.toMap()).dailyDeductionKcal, 160);

      final recipe2 = Recipe.fromMap(MasterSeedData.curatedRecipes.first.toMap());
      expect(recipe2.ingredients.length, 4);

      final chat = ChatMessage(
        id: 'm1',
        sessionId: 's1',
        sender: ChatSender.assistant,
        content: 'Lebih pas 2 tahu kukus + 1 telur dadar tipis.',
        inlineAction: const ChatInlineAction(
          title: '2 Tahu Kukus + Telur',
          caloriesKcal: 310,
          proteinG: 21,
        ),
        createdAt: now,
      );
      final chat2 = ChatMessage.fromMap(chat.toMap());
      expect(chat2.inlineAction?.caloriesKcal, 310);

      final prog = WeeklyProgress(
        weekId: '2026-W52',
        uid: 'u1',
        weekStartDate: '2026-12-21',
        recordedWeightKg: 70.2,
        adherencePct: 86,
        avgCaloriesKcal: 1890,
        createdAt: now,
      );
      expect(WeeklyProgress.fromMap(prog.toMap()).recordedWeightKg, 70.2);
    });

    test('firestore.rules covers every master & user collection name', () {
      final rules = File('firestore.rules').readAsStringSync();
      for (final col in [
        FirestoreSeeder.colHealthConstraints,
        FirestoreSeeder.colSawCriteria,
        FirestoreSeeder.colDietPatterns,
        FirestoreSeeder.colFoodItems,
        FirestoreSeeder.colCuratedRecipes,
        'users/{uid}',
        'saw_evaluations',
        'daily_summaries',
        'food_logs',
        'cheat_recovery_plans',
        'saved_recipes',
        'chat_sessions',
        'weekly_progress',
      ]) {
        expect(rules, contains(col), reason: 'firestore.rules missing $col');
      }
    });
  });
}
