import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/open_dataset_service.dart';
import 'master_seed_data.dart';

/// Idempotent Firestore seeder for CapyMeal master collections + bundled open datasets.
class FirestoreSeeder {
  final FirebaseFirestore _firestore;

  FirestoreSeeder({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String colHealthConstraints = 'health_constraints';
  static const String colSawCriteria = 'saw_criteria';
  static const String colDietPatterns = 'diet_patterns';
  static const String colFoodItems = 'food_items';
  static const String colCuratedRecipes = 'curated_recipes';
  static const String colOpenDietProfiles = 'open_diet_profiles';

  /// Seeds master collections only when `diet_patterns` is currently empty.
  Future<bool> seedIfNeeded() async {
    final existing =
        await _firestore.collection(colDietPatterns).limit(1).get();
    if (existing.docs.isNotEmpty) return false;
    await seedAll();
    return true;
  }

  /// Writes all master collections + 120 TKPI foods + 100 open diet profiles atomically
  /// (total <= 287 ops, safely below Firestore's 500-op WriteBatch limit).
  Future<void> seedAll() async {
    if (!OpenDatasetService.instance.isInitialized) {
      await OpenDatasetService.instance.init();
    }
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
    for (final food in OpenDatasetService.instance.allFoods) {
      batch.set(_firestore.collection(colFoodItems).doc(food.id), food.toMap());
    }
    for (final recipe in MasterSeedData.curatedRecipes) {
      batch.set(
        _firestore.collection(colCuratedRecipes).doc(recipe.id),
        recipe.toMap(),
      );
    }
    for (final profile in OpenDatasetService.instance.profiles) {
      batch.set(
        _firestore.collection(colOpenDietProfiles).doc(profile.patientId),
        profile.toMap(),
      );
    }

    await batch.commit();
  }
}
