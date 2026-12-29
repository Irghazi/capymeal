import '../../data/models/models.dart';

class UnknownIngredientException implements Exception {
  final String foodItemId;
  const UnknownIngredientException(this.foodItemId);

  @override
  String toString() =>
      'UnknownIngredientException: Bahan "$foodItemId" tidak ditemukan di katalog database.';
}

class RecipeNutritionResult {
  final double totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final int estimatedCostIdr;
  final List<String> violatedConstraints;

  bool get isSafe => violatedConstraints.isEmpty;

  const RecipeNutritionResult({
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.estimatedCostIdr,
    this.violatedConstraints = const [],
  });
}

class SafeSubstituteOption {
  final FoodItem food;
  final double equivalenceRatio;
  final String reason;
  final int priceDeltaIdr;

  const SafeSubstituteOption({
    required this.food,
    required this.equivalenceRatio,
    required this.reason,
    required this.priceDeltaIdr,
  });
}

/// Deterministic anti-hallucination nutrition calculator for AI & curated recipes,
/// plus constraint-safe food substitution lookup ("Tukar Lauk").
class RecipeNutritionCalculator {
  const RecipeNutritionCalculator();

  RecipeNutritionResult calculateFromIngredients({
    required List<RecipeIngredient> ingredients,
    required Map<String, FoodItem> foodCatalog,
    List<String> userConstraints = const [],
    double servingsScale = 1.0,
  }) {
    if (servingsScale <= 0) {
      throw ArgumentError('servingsScale must be positive.');
    }

    final userSet = userConstraints.toSet();
    final violations = <String>{};

    double kcal = 0;
    double protein = 0;
    double carbs = 0;
    double fat = 0;
    double cost = 0;

    for (final ing in ingredients) {
      final food = foodCatalog[ing.foodItemId];
      if (food == null) {
        throw UnknownIngredientException(ing.foodItemId);
      }

      for (final ex in food.excludedConstraints) {
        if (userSet.contains(ex)) {
          violations.add(ex);
        }
      }

      final ratio = (ing.quantityG * servingsScale) / food.urtWeightG;
      kcal += food.caloriesKcal * ratio;
      protein += food.proteinG * ratio;
      carbs += food.carbsG * ratio;
      fat += food.fatG * ratio;
      cost += food.estimatedPriceIdr * ratio;
    }

    return RecipeNutritionResult(
      totalCalories: _round1(kcal),
      totalProteinG: _round1(protein),
      totalCarbsG: _round1(carbs),
      totalFatG: _round1(fat),
      estimatedCostIdr: cost.round(),
      violatedConstraints: violations.toList()..sort(),
    );
  }

  /// Returns curated substitutes that strictly respect user allergies/constraints.
  List<SafeSubstituteOption> findSafeSubstitutes({
    required FoodItem source,
    required Map<String, FoodItem> foodCatalog,
    List<String> userConstraints = const [],
  }) {
    final options = <SafeSubstituteOption>[];
    for (final sub in source.substitutes) {
      final target = foodCatalog[sub.substituteFoodId];
      if (target == null) continue;
      if (!target.isSafeFor(userConstraints)) continue;

      final scaledCost = (target.estimatedPriceIdr * sub.equivalenceRatio).round();
      options.add(
        SafeSubstituteOption(
          food: target,
          equivalenceRatio: sub.equivalenceRatio,
          reason: sub.reason,
          priceDeltaIdr: scaledCost - source.estimatedPriceIdr,
        ),
      );
    }
    return options;
  }

  double _round1(double v) => (v * 10).round() / 10;
}
