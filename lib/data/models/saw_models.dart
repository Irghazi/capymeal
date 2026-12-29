enum SawAttributeType { benefit, cost }

enum SawTriggerType { onboarding, simulator, recalibration }

class MacroRatios {
  final int carbsPct;
  final int proteinPct;
  final int fatPct;

  const MacroRatios({
    required this.carbsPct,
    required this.proteinPct,
    required this.fatPct,
  }) : assert(carbsPct + proteinPct + fatPct == 100, 'Macro ratios must sum to 100');

  Map<String, dynamic> toMap() => {
        'carbs_pct': carbsPct,
        'protein_pct': proteinPct,
        'fat_pct': fatPct,
      };

  factory MacroRatios.fromMap(Map<String, dynamic> map) => MacroRatios(
        carbsPct: (map['carbs_pct'] as num).toInt(),
        proteinPct: (map['protein_pct'] as num).toInt(),
        fatPct: (map['fat_pct'] as num).toInt(),
      );
}

class DietPattern {
  final String id;
  final String code;
  final String name;
  final String shortName;
  final String description;
  final int calorieDeltaKcal;
  final MacroRatios macroRatios;
  final int estimatedDailyCostIdr;
  final List<String> excludedConstraints;
  final Map<String, double> baseCriteriaScores;
  final List<String> supportedConditions;
  final bool isActive;

  const DietPattern({
    required this.id,
    required this.code,
    required this.name,
    required this.shortName,
    required this.description,
    required this.calorieDeltaKcal,
    required this.macroRatios,
    required this.estimatedDailyCostIdr,
    required this.excludedConstraints,
    required this.baseCriteriaScores,
    this.supportedConditions = const [],
    this.isActive = true,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'name': name,
        'short_name': shortName,
        'description': description,
        'calorie_delta_kcal': calorieDeltaKcal,
        'macro_ratios': macroRatios.toMap(),
        'estimated_daily_cost_idr': estimatedDailyCostIdr,
        'excluded_constraints': excludedConstraints,
        'base_criteria_scores': baseCriteriaScores,
        'supported_conditions': supportedConditions,
        'is_active': isActive,
      };

  factory DietPattern.fromMap(Map<String, dynamic> map) => DietPattern(
        id: map['id'] as String,
        code: map['code'] as String,
        name: map['name'] as String,
        shortName: map['short_name'] as String,
        description: map['description'] as String,
        calorieDeltaKcal: (map['calorie_delta_kcal'] as num).toInt(),
        macroRatios: MacroRatios.fromMap(
          Map<String, dynamic>.from(map['macro_ratios'] as Map),
        ),
        estimatedDailyCostIdr: (map['estimated_daily_cost_idr'] as num).toInt(),
        excludedConstraints:
            List<String>.from(map['excluded_constraints'] as List? ?? const []),
        baseCriteriaScores:
            Map<String, dynamic>.from(map['base_criteria_scores'] as Map)
                .map((k, v) => MapEntry(k, (v as num).toDouble())),
        supportedConditions:
            List<String>.from(map['supported_conditions'] as List? ?? const []),
        isActive: map['is_active'] as bool? ?? true,
      );
}

class SawCriterion {
  final String id;
  final String code;
  final String internalName;
  final String uiLabel;
  final SawAttributeType attributeType;
  final double defaultWeight;

  const SawCriterion({
    required this.id,
    required this.code,
    required this.internalName,
    required this.uiLabel,
    required this.attributeType,
    required this.defaultWeight,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'internal_name': internalName,
        'ui_label': uiLabel,
        'attribute_type': attributeType.name,
        'default_weight': defaultWeight,
      };

  factory SawCriterion.fromMap(Map<String, dynamic> map) => SawCriterion(
        id: map['id'] as String,
        code: map['code'] as String,
        internalName: map['internal_name'] as String,
        uiLabel: map['ui_label'] as String,
        attributeType:
            SawAttributeType.values.byName(map['attribute_type'] as String),
        defaultWeight: (map['default_weight'] as num).toDouble(),
      );
}

class CriterionBreakdown {
  final String criterionCode;
  final String uiLabel;
  final double rawValue;
  final double normalizedValue;
  final double weightedValue;
  final int displayScore;

  const CriterionBreakdown({
    required this.criterionCode,
    required this.uiLabel,
    required this.rawValue,
    required this.normalizedValue,
    required this.weightedValue,
    required this.displayScore,
  });

  Map<String, dynamic> toMap() => {
        'criterion_code': criterionCode,
        'ui_label': uiLabel,
        'raw_value': rawValue,
        'normalized_value': normalizedValue,
        'weighted_value': weightedValue,
        'display_score': displayScore,
      };

  factory CriterionBreakdown.fromMap(Map<String, dynamic> map) =>
      CriterionBreakdown(
        criterionCode: map['criterion_code'] as String,
        uiLabel: map['ui_label'] as String,
        rawValue: (map['raw_value'] as num).toDouble(),
        normalizedValue: (map['normalized_value'] as num).toDouble(),
        weightedValue: (map['weighted_value'] as num).toDouble(),
        displayScore: (map['display_score'] as num).toInt(),
      );
}

class SawAlternativeResult {
  final String patternId;
  final String patternName;
  final bool isFilteredOut;
  final String? filterReason;
  final List<CriterionBreakdown> breakdown;
  final double finalScore;
  final int matchPercent;
  final int? rank;

  const SawAlternativeResult({
    required this.patternId,
    required this.patternName,
    required this.isFilteredOut,
    this.filterReason,
    required this.breakdown,
    required this.finalScore,
    required this.matchPercent,
    this.rank,
  });

  Map<String, dynamic> toMap() => {
        'pattern_id': patternId,
        'pattern_name': patternName,
        'is_filtered_out': isFilteredOut,
        'filter_reason': filterReason,
        'breakdown': breakdown.map((b) => b.toMap()).toList(),
        'final_score': finalScore,
        'match_percent': matchPercent,
        'rank': rank,
      };

  factory SawAlternativeResult.fromMap(Map<String, dynamic> map) =>
      SawAlternativeResult(
        patternId: map['pattern_id'] as String,
        patternName: map['pattern_name'] as String,
        isFilteredOut: map['is_filtered_out'] as bool,
        filterReason: map['filter_reason'] as String?,
        breakdown: (map['breakdown'] as List<dynamic>? ?? const [])
            .map((e) => CriterionBreakdown.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        finalScore: (map['final_score'] as num).toDouble(),
        matchPercent: (map['match_percent'] as num).toInt(),
        rank: (map['rank'] as num?)?.toInt(),
      );
}

class SawEvaluation {
  final String id;
  final String uid;
  final SawTriggerType triggerType;
  final Map<String, double> weightsSnapshot;
  final String selectedPatternId;
  final List<SawAlternativeResult> results;
  final bool usedSafeFallback;
  final DateTime createdAt;

  const SawEvaluation({
    required this.id,
    required this.uid,
    required this.triggerType,
    required this.weightsSnapshot,
    required this.selectedPatternId,
    required this.results,
    this.usedSafeFallback = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'trigger_type': triggerType.name,
        'weights_snapshot': weightsSnapshot,
        'selected_pattern_id': selectedPatternId,
        'results': results.map((r) => r.toMap()).toList(),
        'used_safe_fallback': usedSafeFallback,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory SawEvaluation.fromMap(Map<String, dynamic> map) => SawEvaluation(
        id: map['id'] as String,
        uid: map['uid'] as String,
        triggerType: SawTriggerType.values.byName(map['trigger_type'] as String),
        weightsSnapshot:
            Map<String, dynamic>.from(map['weights_snapshot'] as Map)
                .map((k, v) => MapEntry(k, (v as num).toDouble())),
        selectedPatternId: map['selected_pattern_id'] as String,
        results: (map['results'] as List<dynamic>)
            .map((e) => SawAlternativeResult.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        usedSafeFallback: map['used_safe_fallback'] as bool? ?? false,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
