import 'package:cloud_firestore/cloud_firestore.dart';

import 'master_seed_data.dart';

/// Idempotent Firestore seeder for CapyMeal master collections.
class FirestoreSeeder {
  final FirebaseFirestore _firestore;

  FirestoreSeeder({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String colHealthConstraints = 'health_constraints';
  static const String colSawCriteria = 'saw_criteria';
  static const String colDietPatterns = 'diet_patterns';
  static const String colFoodItems = 'food_items';
  static const String colCuratedRecipes = 'curated_recipes';

  /// Seeds master collections only when `diet_patterns` is currently empty.
  Future<bool> seedIfNeeded() async {
    final existing =
        await _firestore.collection(colDietPatterns).limit(1).get();
    if (existing.docs.isNotEmpty) return false;
    await seedAll();
    return true;
  }

  /// Writes all master collections atomically in a single Firestore WriteBatch
  /// (total writes = 7 + 6 + 7 + 42 + 5 = 67 ops, well under Firestore's 500-op limit).
  Future<void> seedAll() async {
    final batch = _firestore.batch();

    for (final c in MasterSeedData.healthConstraints) {
      batch.set(_firestore.collection(colHealthConstraints).doc(c.id), c.toMap());
    }
    for (final cr in MasterSeedData.sawCriteria) {
      batch.set(_firestore.collection(colSawCriteria).doc(cr.id), cr.toMap());
    }
    for (final dp in MasterSeedData.dietPatterns) {
      batch.set(_firestore.collection(colDietPatterns).doc(dp.id), dp.toMap());
    }
    for (final food in MasterSeedData.foodItems) {
      batch.set(_firestore.collection(colFoodItems).doc(food.id), food.toMap());
    }
    for (final recipe in MasterSeedData.curatedRecipes) {
      batch.set(
        _firestore.collection(colCuratedRecipes).doc(recipe.id),
        recipe.toMap(),
      );
    }

    await batch.commit();
  }
}
