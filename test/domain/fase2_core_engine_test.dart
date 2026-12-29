import 'package:capymeal/data/models/models.dart';
import 'package:capymeal/data/seed/master_seed_data.dart';
import 'package:capymeal/domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const nutritionCalc = NutritionCalculator();
  const sawEngine = SawDecisionEngine();
  const recoveryCalc = CheatRecoveryCalculator();
  const recipeCalc = RecipeNutritionCalculator();

  group('Fase 2 Audit — NutritionCalculator (BMR / TDEE / Guardrails)', () {
    test('calculates Mifflin-St Jeor BMR accurately for male and female', () {
      // Male: 10*72 + 6.25*170 - 5*23 + 5 = 720 + 1062.5 - 115 + 5 = 1672.5 -> 1673
      expect(
        nutritionCalc.calculateBmr(
          gender: Gender.male,
          weightKg: 72,
          heightCm: 170,
          ageYears: 23,
        ),
        1673,
      );

      // Female: 10*55 + 6.25*160 - 5*22 - 161 = 550 + 1000 - 110 - 161 = 1279
      expect(
        nutritionCalc.calculateBmr(
          gender: Gender.female,
          weightKg: 55,
          heightCm: 160,
          ageYears: 22,
        ),
        1279,
      );

      expect(
        () => nutritionCalc.calculateBmr(
          gender: Gender.male,
          weightKg: 0,
          heightCm: 170,
          ageYears: 23,
        ),
        throwsArgumentError,
      );
    });

    test('caps extreme weight-loss pace (> 1.0 kg/week) with safety warning', () {
      final result = nutritionCalc.calculateTargets(
        gender: Gender.male,
        currentWeightKg: 80,
        targetWeightKg: 65,
        heightCm: 175,
        ageYears: 24,
        activityLevel: ActivityLevel.moderate,
        goalType: GoalType.loseWeight,
        requestedWeeklyLossKg: 2.5,
      );

      expect(result.safetyWarning, isNotNull);
      expect(result.targetCalories, greaterThanOrEqualTo(result.bmr));
      expect(result.tdee - result.targetCalories, lessThanOrEqualTo(500));
    });

    test('enforces BMR floor when deficit would push sedentary user below BMR', () {
      // Sedentary TDEE = 1.2 * BMR -> 20% margin; for small BMR (~1200), 1200*0.2 = 240 < 500 deficit
      final result = nutritionCalc.calculateTargets(
        gender: Gender.female,
        currentWeightKg: 48,
        targetWeightKg: 44,
        heightCm: 155,
        ageYears: 25,
        activityLevel: ActivityLevel.sedentary,
        goalType: GoalType.loseWeight,
        requestedWeeklyLossKg: 0.8,
      );

      expect(result.hitSafetyFloor, isTrue);
      expect(result.targetCalories, equals(result.bmr));
      expect(result.safetyWarning, isNotNull);
    });

    test('converts calories into macro grams accurately for gainMuscle', () {
      final result = nutritionCalc.calculateTargets(
        gender: Gender.male,
        currentWeightKg: 65,
        targetWeightKg: 72,
        heightCm: 172,
        ageYears: 22,
        activityLevel: ActivityLevel.moderate,
        goalType: GoalType.gainMuscle,
        macroRatios: const MacroRatios(carbsPct: 35, proteinPct: 40, fatPct: 25),
      );

      expect(result.targetCalories, equals(result.tdee + 300));
      final reconstructedKcal = (result.targetProteinG * 4) +
          (result.targetCarbsG * 4) +
          (result.targetFatG * 9);
      expect((reconstructedKcal - result.targetCalories).abs(), lessThanOrEqualTo(15));
    });
  });

  group('Fase 2 Audit — SawDecisionEngine (Hard Filter, SAW Math & What-If)', () {
    test('normalizes user priority weights strictly to sum == 1.0', () {
      final weights = sawEngine.normalizeWeights(
        criteria: MasterSeedData.sawCriteria,
        priorityRatings: const {'C1': 5, 'C3': 5, 'C4': 4, 'C5': 2},
      );
      final sum = weights.values.fold<double>(0, (a, b) => a + b);
      expect(sum, closeTo(1.0, 1e-9));
      expect(weights['C3']!, greaterThan(weights['C5']!));
    });

    test('Stage-0 Hard Filter eliminates incompatible patterns before SAW ranking', () {
      final eval = sawEngine.evaluate(
        evaluationId: 'eval-hf',
        input: const SawUserInput(
          uid: 'u1',
          goalType: GoalType.loseWeight,
          dailyBudgetIdr: 35000,
          healthConstraints: ['halal', 'gerd', 'vegetarian'],
        ),
      );

      final filtered = eval.results.where((r) => r.isFilteredOut).toList();
      final ranked = eval.results.where((r) => !r.isFilteredOut).toList();

      expect(filtered.map((f) => f.patternId),
          containsAll(['tinggi_protein', 'rendah_karbo']));
      expect(filtered.every((f) => f.rank == null && f.finalScore == 0), isTrue);
      expect(ranked.length, MasterSeedData.dietPatterns.length - 2);
      expect(ranked.first.rank, 1);
      expect(eval.usedSafeFallback, isFalse);
    });

    test('activates safe medical fallback when all candidate patterns are filtered out', () {
      const restrictivePatterns = [
        DietPattern(
          id: 'only_non_veg',
          code: 'X1',
          name: 'Strict Carnivore',
          shortName: 'Carnivore',
          description: 'Test only',
          calorieDeltaKcal: -300,
          macroRatios: MacroRatios(carbsPct: 10, proteinPct: 50, fatPct: 40),
          estimatedDailyCostIdr: 70000,
          excludedConstraints: ['vegetarian'],
          baseCriteriaScores: {'C4': 50, 'C5': 50, 'C6': 50},
        ),
      ];

      final eval = sawEngine.evaluate(
        evaluationId: 'eval-fallback',
        patterns: restrictivePatterns,
        input: const SawUserInput(
          uid: 'u1',
          goalType: GoalType.maintain,
          dailyBudgetIdr: 40000,
          healthConstraints: ['vegetarian'],
        ),
      );

      expect(eval.usedSafeFallback, isTrue);
      expect(eval.selectedPatternId, MasterSeedData.safeFallbackPattern.id);
    });

    test('Cost normalization (C3) assigns 1.0 to cheapest eligible pattern and V_i equals sum(w_j * r_ij)', () {
      final eval = sawEngine.evaluate(
        evaluationId: 'eval-math',
        input: const SawUserInput(
          uid: 'u1',
          goalType: GoalType.loseWeight,
          dailyBudgetIdr: 35000,
          priorityRatings: {'C1': 4, 'C3': 5, 'C4': 4, 'C5': 3},
        ),
      );

      final ekonomis = eval.results
          .firstWhere((r) => r.patternId == 'ekonomis_seimbang');
      final c3 = ekonomis.breakdown.firstWhere((b) => b.criterionCode == 'C3');
      expect(c3.normalizedValue, closeTo(1.0, 1e-4));
      expect(c3.displayScore, 100);

      // Verify V_i == sum of weighted values
      final recomputedV = ekonomis.breakdown
          .fold<double>(0, (sum, b) => sum + b.weightedValue);
      expect(ekonomis.finalScore, closeTo(recomputedV, 0.001));
      expect(ekonomis.rank, 1);
    });

    test('What-If Simulator live slider changes Rank #1 dynamically', () {
      // Scenario A: Budget-focused student -> Ekonomis Gizi Seimbang wins #1
      final budgetEval = sawEngine.evaluate(
        evaluationId: 'eval-budget',
        triggerType: SawTriggerType.simulator,
        input: const SawUserInput(
          uid: 'u1',
          goalType: GoalType.loseWeight,
          dailyBudgetIdr: 32000,
          priorityRatings: {'C3': 5, 'C4': 5, 'C2': 1},
        ),
      );
      expect(budgetEval.selectedPatternId, 'ekonomis_seimbang');

      // Scenario B: Muscle gain + high protein/calorie priority, flexible budget -> Tinggi Protein wins #1
      final muscleEval = sawEngine.evaluate(
        evaluationId: 'eval-muscle',
        triggerType: SawTriggerType.simulator,
        input: const SawUserInput(
          uid: 'u1',
          goalType: GoalType.gainMuscle,
          dailyBudgetIdr: 65000,
          priorityRatings: {'C1': 5, 'C2': 5, 'C3': 1, 'C4': 2, 'C5': 2},
        ),
      );
      expect(muscleEval.selectedPatternId, 'tinggi_protein');
    });
  });

  group('Fase 2 Audit — CheatRecoveryCalculator', () {
    test('does not trigger when surplus is <= 200 kcal or autoRecovery is off', () {
      final ok = recoveryCalc.evaluate(
        planId: 'p1',
        uid: 'u1',
        triggerDate: '2026-12-27',
        baseTargetCalories: 1950,
        bmr: 1540,
        consumedCalories: 2150, // exact 200 surplus -> no trigger
        autoRecoveryEnabled: true,
      );
      expect(ok.triggered, isFalse);

      final off = recoveryCalc.evaluate(
        planId: 'p2',
        uid: 'u1',
        triggerDate: '2026-12-27',
        baseTargetCalories: 1950,
        bmr: 1540,
        consumedCalories: 2450,
        autoRecoveryEnabled: false,
      );
      expect(off.triggered, isFalse);
    });

    test('distributes moderate surplus across 2 days and large surplus (>500) across 3 days', () {
      final mod = recoveryCalc.evaluate(
        planId: 'p3',
        uid: 'u1',
        triggerDate: '2026-12-26',
        baseTargetCalories: 1950,
        bmr: 1540,
        consumedCalories: 2270, // +320 kcal
        autoRecoveryEnabled: true,
      );
      expect(mod.triggered, isTrue);
      expect(mod.plan!.redistributeDays, 2);
      expect(mod.plan!.dailyDeductionKcal, 160);

      final big = recoveryCalc.evaluate(
        planId: 'p4',
        uid: 'u1',
        triggerDate: '2026-12-26',
        baseTargetCalories: 2000,
        bmr: 1540,
        consumedCalories: 2600, // +600 kcal
        autoRecoveryEnabled: true,
      );
      expect(big.triggered, isTrue);
      expect(big.plan!.redistributeDays, 3);
      expect(big.plan!.dailyDeductionKcal, 200);
    });

    test('caps deduction so next-day target never falls below BMR', () {
      final capped = recoveryCalc.evaluate(
        planId: 'p5',
        uid: 'u1',
        triggerDate: '2026-12-26',
        baseTargetCalories: 1650,
        bmr: 1550, // max safe deduction = 100
        consumedCalories: 2050, // +400 -> raw 200/day, must cap to 100
        autoRecoveryEnabled: true,
      );
      expect(capped.triggered, isTrue);
      expect(capped.cappedByBmrFloor, isTrue);
      expect(capped.plan!.dailyDeductionKcal, 100);
      expect(1650 - capped.plan!.dailyDeductionKcal, greaterThanOrEqualTo(1550));
    });
  });

  group('Fase 2 Audit — RecipeNutritionCalculator & Safe Tukar Lauk', () {
    test('calculates deterministic recipe totals & supports portion scaling', () {
      final recipe = MasterSeedData.curatedRecipes.first; // Orak-arik Telur Tempe Bayam
      final res1x = recipeCalc.calculateFromIngredients(
        ingredients: recipe.ingredients,
        foodCatalog: MasterSeedData.foodById,
      );
      final res2x = recipeCalc.calculateFromIngredients(
        ingredients: recipe.ingredients,
        foodCatalog: MasterSeedData.foodById,
        servingsScale: 2.0,
      );

      expect(res1x.totalCalories, closeTo(450, 0.5));
      expect(res1x.isSafe, isTrue);
      expect(res2x.totalCalories, closeTo(res1x.totalCalories * 2, 0.5));
    });

    test('rejects hallucinated unknown ingredients & flags allergy violations', () {
      expect(
        () => recipeCalc.calculateFromIngredients(
          ingredients: const [
            RecipeIngredient(
              foodItemId: 'unicorn_steak_ai_hallucination',
              quantityG: 100,
              urtDisplay: '1 potong',
            ),
          ],
          foodCatalog: MasterSeedData.foodById,
        ),
        throwsA(isA<UnknownIngredientException>()),
      );

      final kembungRecipe = MasterSeedData.curatedRecipes
          .firstWhere((r) => r.id == 'resep_kembung_nasi_merah_bayam');
      final allergyCheck = recipeCalc.calculateFromIngredients(
        ingredients: kembungRecipe.ingredients,
        foodCatalog: MasterSeedData.foodById,
        userConstraints: const ['allergy_seafood'],
      );
      expect(allergyCheck.isSafe, isFalse);
      expect(allergyCheck.violatedConstraints, contains('allergy_seafood'));
    });

    test('findSafeSubstitutes filters out allergic substitutes automatically', () {
      final catalog = MasterSeedData.foodById;
      final ayam = catalog['dada_ayam_panggang']!;

      // Without seafood allergy: ikan_kembung_bakar is allowed
      final allSubs = recipeCalc.findSafeSubstitutes(
        source: ayam,
        foodCatalog: catalog,
        userConstraints: const ['halal'],
      );
      expect(allSubs.map((s) => s.food.id), contains('ikan_kembung_bakar'));

      // With seafood allergy: ikan_kembung_bakar MUST be excluded
      final safeSubs = recipeCalc.findSafeSubstitutes(
        source: ayam,
        foodCatalog: catalog,
        userConstraints: const ['halal', 'allergy_seafood'],
      );
      expect(
        safeSubs.map((s) => s.food.id),
        isNot(contains('ikan_kembung_bakar')),
      );
      expect(safeSubs.map((s) => s.food.id), containsAll(['telur_rebus', 'tempe_kukus']));
    });
  });
}
