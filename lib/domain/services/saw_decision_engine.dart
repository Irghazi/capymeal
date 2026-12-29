import '../../data/models/models.dart';
import '../../data/seed/master_seed_data.dart';

class SawUserInput {
  final String uid;
  final GoalType goalType;
  final int dailyBudgetIdr;
  final EatingStyle eatingStyle;
  final CookingEquipment cookingEquipment;
  final List<String> healthConstraints;

  /// Optional 1–5 priority sliders keyed by criterion code ('C1'..'C6').
  /// Unspecified criteria fall back to proportional default weight (rating 3).
  final Map<String, double> priorityRatings;

  const SawUserInput({
    required this.uid,
    required this.goalType,
    required this.dailyBudgetIdr,
    this.eatingStyle = EatingStyle.mixed,
    this.cookingEquipment = CookingEquipment.stove,
    this.healthConstraints = const [],
    this.priorityRatings = const {},
  });
}

/// Pure Dart Simple Additive Weighting (SAW) Decision Engine with Stage-0 Hard Filter.
class SawDecisionEngine {
  const SawDecisionEngine();

  /// Normalizes raw criterion weights so sum(w_j) == 1.0.
  Map<String, double> normalizeWeights({
    required List<SawCriterion> criteria,
    Map<String, double> priorityRatings = const {},
  }) {
    final raw = <String, double>{};
    double total = 0;

    for (final c in criteria) {
      // Combine criterion default weight with user's 1..5 priority slider (3 = neutral 1.0x)
      final rating = (priorityRatings[c.code] ?? 3.0).clamp(1.0, 5.0);
      final multiplier = rating / 3.0;
      final w = c.defaultWeight * multiplier;
      raw[c.code] = w;
      total += w;
    }

    if (total <= 0) {
      final equal = 1.0 / criteria.length;
      return {for (final c in criteria) c.code: equal};
    }

    return {for (final e in raw.entries) e.key: e.value / total};
  }

  /// Runs Stage-0 Hard Filter + SAW normalization + Preference scoring + Audit snapshot.
  SawEvaluation evaluate({
    required String evaluationId,
    required SawUserInput input,
    SawTriggerType triggerType = SawTriggerType.onboarding,
    List<DietPattern> patterns = MasterSeedData.dietPatterns,
    List<SawCriterion> criteria = MasterSeedData.sawCriteria,
    DateTime? timestamp,
  }) {
    final now = (timestamp ?? DateTime.now()).toUtc();
    final userConstraints = input.healthConstraints.toSet();
    final weights = normalizeWeights(
      criteria: criteria,
      priorityRatings: input.priorityRatings,
    );

    // -------------------------------------------------------------------------
    // Stage 0: Hard Filter (non-compensatory medical & allergy elimination)
    // -------------------------------------------------------------------------
    final eligible = <DietPattern>[];
    final filteredOut = <SawAlternativeResult>[];

    for (final pattern in patterns.where((p) => p.isActive)) {
      final violations = pattern.excludedConstraints
          .where(userConstraints.contains)
          .toList();
      if (violations.isNotEmpty) {
        filteredOut.add(
          SawAlternativeResult(
            patternId: pattern.id,
            patternName: pattern.name,
            isFilteredOut: true,
            filterReason:
                'Tidak cocok dengan pantangan: ${violations.join(', ')}',
            breakdown: const [],
            finalScore: 0,
            matchPercent: 0,
            rank: null,
          ),
        );
      } else {
        eligible.add(pattern);
      }
    }

    var usedFallback = false;
    if (eligible.isEmpty) {
      eligible.add(MasterSeedData.safeFallbackPattern);
      usedFallback = true;
    }

    // -------------------------------------------------------------------------
    // Stage 1: Build raw decision matrix X[patternId][criterionCode]
    // -------------------------------------------------------------------------
    final matrix = <String, Map<String, double>>{};
    for (final p in eligible) {
      matrix[p.id] = {
        'C1': _scoreCalorieAlignment(p, input.goalType),
        'C2': _scoreMacroAlignment(p, input.goalType),
        'C3': p.estimatedDailyCostIdr.toDouble(), // True Cost (IDR)
        'C4': _scoreAvailability(p, input),
        'C5': (p.baseCriteriaScores['C5'] ?? 80).clamp(40.0, 100.0),
        'C6': _scoreHealthSupport(p, userConstraints),
      };
    }

    // Compute per-criterion max (Benefit) and min (Cost)
    final maxPerCriterion = <String, double>{};
    final minPerCriterion = <String, double>{};
    for (final c in criteria) {
      final colValues = eligible.map((p) => matrix[p.id]![c.code]!).toList();
      maxPerCriterion[c.code] =
          colValues.reduce((a, b) => a > b ? a : b);
      minPerCriterion[c.code] =
          colValues.reduce((a, b) => a < b ? a : b);
    }

    // -------------------------------------------------------------------------
    // Stage 2 & 3: Normalize R_ij and calculate Preference V_i = sum(w_j * r_ij)
    // -------------------------------------------------------------------------
    final scored = <_ScoredCandidate>[];
    for (final p in eligible) {
      double vScore = 0;
      final breakdowns = <CriterionBreakdown>[];

      for (final c in criteria) {
        final xij = matrix[p.id]![c.code]!;
        final double rij;
        if (c.attributeType == SawAttributeType.benefit) {
          final maxVal = maxPerCriterion[c.code]!;
          rij = maxVal > 0 ? (xij / maxVal) : 0.0;
        } else {
          final minVal = minPerCriterion[c.code]!;
          rij = xij > 0 ? (minVal / xij) : 0.0;
        }
        final wj = weights[c.code]!;
        final weighted = wj * rij;
        vScore += weighted;

        breakdowns.add(
          CriterionBreakdown(
            criterionCode: c.code,
            uiLabel: c.uiLabel,
            rawValue: xij,
            normalizedValue: _round4(rij),
            weightedValue: _round4(weighted),
            displayScore: (rij * 100).round().clamp(0, 100),
          ),
        );
      }

      scored.add(
        _ScoredCandidate(
          pattern: p,
          finalScore: _round4(vScore),
          breakdown: breakdowns,
        ),
      );
    }

    // Sort descending by V_i, deterministic tie-break by lower cost then code
    scored.sort((a, b) {
      final cmp = b.finalScore.compareTo(a.finalScore);
      if (cmp != 0) return cmp;
      final costCmp = a.pattern.estimatedDailyCostIdr
          .compareTo(b.pattern.estimatedDailyCostIdr);
      if (costCmp != 0) return costCmp;
      return a.pattern.code.compareTo(b.pattern.code);
    });

    final rankedResults = <SawAlternativeResult>[];
    for (var i = 0; i < scored.length; i++) {
      final item = scored[i];
      rankedResults.add(
        SawAlternativeResult(
          patternId: item.pattern.id,
          patternName: item.pattern.name,
          isFilteredOut: false,
          breakdown: item.breakdown,
          finalScore: item.finalScore,
          matchPercent: (item.finalScore * 100).round().clamp(0, 100),
          rank: i + 1,
        ),
      );
    }

    return SawEvaluation(
      id: evaluationId,
      uid: input.uid,
      triggerType: triggerType,
      weightsSnapshot: weights.map((k, v) => MapEntry(k, _round4(v))),
      selectedPatternId: rankedResults.first.patternId,
      results: [...rankedResults, ...filteredOut],
      usedSafeFallback: usedFallback,
      createdAt: now,
    );
  }

  double _scoreCalorieAlignment(DietPattern p, GoalType goal) {
    final idealDelta = switch (goal) {
      GoalType.loseWeight => -350,
      GoalType.gainMuscle => 250,
      GoalType.maintain => 0,
      GoalType.medical => -150,
    };
    final diff = (p.calorieDeltaKcal - idealDelta).abs();
    // 0 diff -> 100; each 100 kcal away drops 9 points, floored at 45.
    return (100.0 - (diff * 0.09)).clamp(45.0, 100.0);
  }

  double _scoreMacroAlignment(DietPattern p, GoalType goal) {
    final (idealK, idealP, idealL) = switch (goal) {
      GoalType.loseWeight => (45, 30, 25),
      GoalType.gainMuscle => (35, 40, 25),
      GoalType.maintain => (50, 25, 25),
      GoalType.medical => (45, 25, 30),
    };
    final manhattanDiff = (p.macroRatios.carbsPct - idealK).abs() +
        (p.macroRatios.proteinPct - idealP).abs() +
        (p.macroRatios.fatPct - idealL).abs();
    // Max realistic diff ~60; 0 diff -> 100, floored at 50.
    return (100.0 - (manhattanDiff * 0.85)).clamp(50.0, 100.0);
  }

  double _scoreAvailability(DietPattern p, SawUserInput input) {
    var score = p.baseCriteriaScores['C4'] ?? 80.0;
    if (input.eatingStyle == EatingStyle.buy &&
        p.id == 'ekonomis_seimbang') {
      score += 4;
    }
    if (input.cookingEquipment == CookingEquipment.none &&
        p.id == 'rendah_karbo') {
      score -= 6;
    }
    if (p.estimatedDailyCostIdr <= input.dailyBudgetIdr) {
      score += 3;
    }
    return score.clamp(40.0, 100.0);
  }

  double _scoreHealthSupport(DietPattern p, Set<String> userConstraints) {
    var score = p.baseCriteriaScores['C6'] ?? 80.0;
    final medicalConditions = userConstraints
        .where((c) => c == 'gerd' || c == 'diabetes' || c == 'hypertension')
        .toList();
    for (final cond in medicalConditions) {
      if (p.supportedConditions.contains(cond)) {
        score += 8;
      } else {
        score -= 8;
      }
    }
    return score.clamp(40.0, 100.0);
  }

  double _round4(double v) => (v * 10000).round() / 10000;
}

class _ScoredCandidate {
  final DietPattern pattern;
  final double finalScore;
  final List<CriterionBreakdown> breakdown;

  const _ScoredCandidate({
    required this.pattern,
    required this.finalScore,
    required this.breakdown,
  });
}
