import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/constants/asset_paths.dart';
import '../../domain/domain.dart';
import '../models/models.dart';
import '../seed/master_seed_data.dart';

/// Single case from the bundled 100-row open Diet Recommendations Dataset.
class OpenDietProfile {
  final int sampleNo;
  final String patientId;
  final int age;
  final String gender;
  final double heightCm;
  final double weightKg;
  final double bmi;
  final String diseaseType;
  final String severity;
  final String physicalActivityLevel;
  final int dailyCaloricIntake;
  final double adherencePct;
  final String referenceDietRecommendation;
  final GoalType goalType;
  final ActivityLevel activityLevel;
  final List<String> healthConstraints;
  final int dailyBudgetIdr;
  final int bmrKcal;
  final int tdeeKcal;
  final int targetKcal;

  const OpenDietProfile({
    required this.sampleNo,
    required this.patientId,
    required this.age,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    required this.bmi,
    required this.diseaseType,
    required this.severity,
    required this.physicalActivityLevel,
    required this.dailyCaloricIntake,
    required this.adherencePct,
    required this.referenceDietRecommendation,
    required this.goalType,
    required this.activityLevel,
    required this.healthConstraints,
    required this.dailyBudgetIdr,
    required this.bmrKcal,
    required this.tdeeKcal,
    required this.targetKcal,
  });

  factory OpenDietProfile.fromJson(Map<String, dynamic> map) {
    final rawConstraints =
        (map['capy_health_constraints']?.toString() ?? 'none').trim();
    final constraints = rawConstraints == 'none' || rawConstraints.isEmpty
        ? const <String>[]
        : rawConstraints
            .split('|')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

    final goalName = map['capy_goal_type']?.toString() ?? 'maintain';
    final goal = GoalType.values.firstWhere(
      (g) => g.name == goalName,
      orElse: () => GoalType.maintain,
    );

    final actName = map['capy_activity_level']?.toString() ?? 'moderate';
    final activity = ActivityLevel.values.firstWhere(
      (a) => a.name == actName,
      orElse: () => ActivityLevel.moderate,
    );

    return OpenDietProfile(
      sampleNo: (map['sample_no'] as num).toInt(),
      patientId: map['patient_id'] as String,
      age: (map['age'] as num).toInt(),
      gender: map['gender'] as String,
      heightCm: (map['height_cm'] as num).toDouble(),
      weightKg: (map['weight_kg'] as num).toDouble(),
      bmi: (map['bmi'] as num).toDouble(),
      diseaseType: map['disease_type'] as String? ?? 'None',
      severity: map['severity'] as String? ?? 'Mild',
      physicalActivityLevel:
          map['physical_activity_level'] as String? ?? 'Moderate',
      dailyCaloricIntake: (map['daily_caloric_intake'] as num).toInt(),
      adherencePct: (map['adherence_pct'] as num).toDouble(),
      referenceDietRecommendation:
          map['reference_diet_recommendation'] as String? ?? 'Balanced',
      goalType: goal,
      activityLevel: activity,
      healthConstraints: constraints,
      dailyBudgetIdr: (map['capy_daily_budget_idr'] as num).toInt(),
      bmrKcal: (map['capy_bmr_kcal'] as num).toInt(),
      tdeeKcal: (map['capy_tdee_kcal'] as num).toInt(),
      targetKcal: (map['capy_target_kcal'] as num).toInt(),
    );
  }

  /// Converts this open dataset case into a live `SawUserInput` for `SawDecisionEngine`.
  SawUserInput toSawInput() {
    final hasMedical = healthConstraints.contains('diabetes') ||
        healthConstraints.contains('hypertension');
    return SawUserInput(
      uid: 'open_$patientId',
      goalType: goalType,
      dailyBudgetIdr: dailyBudgetIdr,
      eatingStyle: EatingStyle.mixed,
      cookingEquipment: CookingEquipment.stove,
      healthConstraints: healthConstraints,
      priorityRatings: {
        'C1': goalType == GoalType.loseWeight ? 4.5 : 3.5,
        'C2': 3.5,
        'C3': dailyBudgetIdr <= 30000 ? 4.5 : 3.0,
        'C4': 3.5,
        'C5': adherencePct < 65 ? 4.0 : 3.0,
        'C6': hasMedical ? 5.0 : 3.0,
      },
    );
  }

  Map<String, dynamic> toMap() => {
        'sample_no': sampleNo,
        'patient_id': patientId,
        'age': age,
        'gender': gender,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'bmi': bmi,
        'disease_type': diseaseType,
        'severity': severity,
        'physical_activity_level': physicalActivityLevel,
        'daily_caloric_intake': dailyCaloricIntake,
        'adherence_pct': adherencePct,
        'reference_diet_recommendation': referenceDietRecommendation,
        'goal_type': goalType.name,
        'activity_level': activityLevel.name,
        'health_constraints': healthConstraints,
        'daily_budget_idr': dailyBudgetIdr,
        'bmr_kcal': bmrKcal,
        'tdee_kcal': tdeeKcal,
        'target_kcal': targetKcal,
      };
}

class OpenProfileSawResult {
  final OpenDietProfile profile;
  final SawEvaluation evaluation;
  final SawAlternativeResult topResult;
  final DietPattern topPattern;
  final int filteredOutCount;

  const OpenProfileSawResult({
    required this.profile,
    required this.evaluation,
    required this.topResult,
    required this.topPattern,
    required this.filteredOutCount,
  });
}

class OpenDatasetBenchmark {
  final int totalProfiles;
  final int totalTkpiFoods;
  final int totalCatalogFoods;
  final int avgMatchPercent;
  final int safetyCompliantCount;
  final Map<String, int> patternDistribution;
  final List<OpenProfileSawResult> cases;

  const OpenDatasetBenchmark({
    required this.totalProfiles,
    required this.totalTkpiFoods,
    required this.totalCatalogFoods,
    required this.avgMatchPercent,
    required this.safetyCompliantCount,
    required this.patternDistribution,
    required this.cases,
  });

  int get safetyCompliancePct => totalProfiles == 0
      ? 100
      : ((safetyCompliantCount / totalProfiles) * 100).round();
}

/// Loads bundled open datasets (100 nutrition profiles + 120 TKPI Kemenkes RI foods)
/// and runs live batch SAW evaluation on all 100 open cases.
class OpenDatasetService {
  static final OpenDatasetService instance = OpenDatasetService();

  bool _initialized = false;
  List<OpenDietProfile> _profiles = const [];
  List<FoodItem> _tkpiFoods = const [];
  List<FoodItem> _mergedFoods = MasterSeedData.foodItems;
  Map<String, FoodItem> _catalogMap = {
    for (final f in MasterSeedData.foodItems) f.id: f,
  };
  OpenDatasetBenchmark? _cachedBenchmark;

  bool get isInitialized => _initialized;
  List<OpenDietProfile> get profiles => _profiles;
  List<FoodItem> get tkpiFoods => _tkpiFoods;
  List<FoodItem> get allFoods => _mergedFoods;
  Map<String, FoodItem> get foodCatalog => _catalogMap;

  /// Loads both bundled JSON datasets once. Safe to call multiple times.
  Future<void> init({
    Future<String> Function(String assetPath)? loader,
  }) async {
    if (_initialized && loader == null) return;
    final readAsset = loader ?? rootBundle.loadString;

    try {
      final rawProfiles = await readAsset(AssetPaths.openDietProfiles);
      final parsedProfiles = jsonDecode(rawProfiles) as Map<String, dynamic>;
      final profileRecords =
          parsedProfiles['records'] as List<dynamic>? ?? const [];
      _profiles = profileRecords
          .whereType<Map>()
          .map((m) => OpenDietProfile.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (e) {
      debugPrint('OpenDatasetService: gagal memuat profil terbuka ($e)');
    }

    try {
      final rawTkpi = await readAsset(AssetPaths.openTkpiFoods);
      final parsedTkpi = jsonDecode(rawTkpi) as Map<String, dynamic>;
      final tkpiRecords = parsedTkpi['records'] as List<dynamic>? ?? const [];
      _tkpiFoods = tkpiRecords
          .whereType<Map>()
          .map((m) => _mapTkpiFood(Map<String, dynamic>.from(m)))
          .toList();

      final combined = <FoodItem>[...MasterSeedData.foodItems];
      final existingIds = combined.map((f) => f.id).toSet();
      for (final f in _tkpiFoods) {
        if (existingIds.add(f.id)) {
          combined.add(f);
        }
      }
      _mergedFoods = List.unmodifiable(combined);
      _catalogMap = Map.unmodifiable({for (final f in combined) f.id: f});
    } catch (e) {
      debugPrint('OpenDatasetService: gagal memuat data TKPI ($e)');
    }

    _cachedBenchmark = null;
    _initialized = true;
  }

  /// Evaluates all 100 open nutrition profiles live through `SawDecisionEngine`.
  OpenDatasetBenchmark runSawBenchmark({
    SawDecisionEngine engine = const SawDecisionEngine(),
    bool forceRecompute = false,
  }) {
    if (_cachedBenchmark != null && !forceRecompute) {
      return _cachedBenchmark!;
    }

    final patternById = {
      for (final p in [
        ...MasterSeedData.dietPatterns,
        MasterSeedData.safeFallbackPattern,
      ])
        p.id: p,
    };

    final cases = <OpenProfileSawResult>[];
    final distribution = <String, int>{};
    var totalMatch = 0;
    var safeCount = 0;

    for (final profile in _profiles) {
      final evaluation = engine.evaluate(
        evaluationId: 'open_bench_${profile.patientId}',
        input: profile.toSawInput(),
        triggerType: SawTriggerType.onboarding,
      );
      final topResult = evaluation.results.firstWhere(
        (r) => !r.isFilteredOut,
        orElse: () => evaluation.results.first,
      );
      final topPattern = patternById[topResult.patternId] ??
          MasterSeedData.safeFallbackPattern;
      final filteredOutCount =
          evaluation.results.where((r) => r.isFilteredOut).length;

      // Verify zero constraint violation on selected pattern.
      final violated = topPattern.excludedConstraints
          .any(profile.healthConstraints.contains);
      if (!violated) safeCount++;

      totalMatch += topResult.matchPercent;
      distribution[topPattern.name] = (distribution[topPattern.name] ?? 0) + 1;

      cases.add(
        OpenProfileSawResult(
          profile: profile,
          evaluation: evaluation,
          topResult: topResult,
          topPattern: topPattern,
          filteredOutCount: filteredOutCount,
        ),
      );
    }

    final sortedEntries = distribution.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    _cachedBenchmark = OpenDatasetBenchmark(
      totalProfiles: cases.length,
      totalTkpiFoods: _tkpiFoods.length,
      totalCatalogFoods: _mergedFoods.length,
      avgMatchPercent:
          cases.isEmpty ? 0 : (totalMatch / cases.length).round(),
      safetyCompliantCount: safeCount,
      patternDistribution: {
        for (final e in sortedEntries) e.key: e.value,
      },
      cases: cases,
    );
    return _cachedBenchmark!;
  }

  FoodItem _mapTkpiFood(Map<String, dynamic> m) {
    final id = m['tkpi_id'] as String;
    final rawName = (m['food_name'] as String).trim();
    // Clean English parenthetical suffixes like " (Rice, raw)" for concise Indonesian UI.
    final cleanName = rawName.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();
    final catRaw = (m['category_tkpi'] as String? ?? '').toLowerCase();
    final lowerName = rawName.toLowerCase();

    final category = switch (catRaw) {
      'serealia' || 'umbi berpati' => FoodCategory.staple,
      'daging' ||
      'ikan/kerang/udang dll' ||
      'telur' ||
      'kacang-kacangan' =>
        FoodCategory.protein,
      'sayuran' => FoodCategory.vegetable,
      'buah' => FoodCategory.fruit,
      'susu' => FoodCategory.drink,
      _ => FoodCategory.snack,
    };

    final energy = (m['energy_kcal'] as num).toDouble();
    final protein = (m['protein_g'] as num).toDouble();
    final fat = (m['fat_g'] as num).toDouble();
    final carbs = (m['carbohydrate_g'] as num).toDouble();
    final fiber = (m['fiber_g'] as num? ?? 0).toDouble();
    final sodium = (m['sodium_mg'] as num? ?? 0).toDouble();

    final excluded = <String>[];
    if (lowerName.contains('babi') ||
        lowerName.contains('pork') ||
        lowerName.contains('ham') ||
        lowerName.contains('bacon')) {
      excluded.add('halal');
    }
    if (catRaw == 'ikan/kerang/udang dll' ||
        lowerName.contains('udang') ||
        lowerName.contains('kerang') ||
        lowerName.contains('cumi') ||
        lowerName.contains('kepiting')) {
      excluded.add('allergy_seafood');
    }
    if (catRaw == 'daging' ||
        catRaw == 'ikan/kerang/udang dll' ||
        catRaw == 'telur') {
      excluded.add('vegetarian');
    }
    if (catRaw == 'susu' ||
        lowerName.contains('susu') ||
        lowerName.contains('keju') ||
        lowerName.contains('yogurt')) {
      excluded.add('allergy_lactose');
    }
    if (sodium >= 300) {
      excluded.add('hypertension');
    }
    if (fat >= 24 ||
        lowerName.contains('goreng') ||
        lowerName.contains('sambal') ||
        lowerName.contains('pedas')) {
      excluded.add('gerd');
    }

    final estPrice = switch (category) {
      FoodCategory.protein => catRaw == 'daging' ? 14000 : 8000,
      FoodCategory.staple => 4000,
      FoodCategory.vegetable => 4000,
      FoodCategory.fruit => 5000,
      FoodCategory.drink => 7000,
      _ => 6000,
    };

    return FoodItem(
      id: id,
      name: cleanName.isEmpty ? rawName : cleanName,
      category: category,
      isRawIngredient: lowerName.contains('mentah') || lowerName.contains('segar'),
      urtLabel: '100 g (TKPI)',
      urtWeightG: 100.0,
      caloriesKcal: energy,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
      fiberG: fiber,
      sodiumMg: sodium,
      estimatedPriceIdr: estPrice,
      excludedConstraints: excluded,
    );
  }
}
