import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../data/seed/master_seed_data.dart';
import '../../domain/domain.dart';

class OnboardingSubmission {
  final Gender gender;
  final DateTime birthDate;
  final double heightCm;
  final double currentWeightKg;
  final double targetWeightKg;
  final ActivityLevel activityLevel;
  final GoalType goalType;
  final int dailyBudgetIdr;
  final EatingStyle eatingStyle;
  final CookingEquipment cookingEquipment;
  final List<String> healthConstraints;
  final Map<String, double> priorityRatings;
  final double? requestedWeeklyLossKg;
  final List<ReminderSetting> reminders;

  const OnboardingSubmission({
    required this.gender,
    required this.birthDate,
    required this.heightCm,
    required this.currentWeightKg,
    required this.targetWeightKg,
    required this.activityLevel,
    required this.goalType,
    required this.dailyBudgetIdr,
    required this.eatingStyle,
    required this.cookingEquipment,
    required this.healthConstraints,
    required this.priorityRatings,
    this.requestedWeeklyLossKg,
    this.reminders = const [
      ReminderSetting(mealSlot: 'breakfast', timeHm: '07:30'),
      ReminderSetting(mealSlot: 'lunch', timeHm: '12:30'),
      ReminderSetting(mealSlot: 'dinner', timeHm: '18:30'),
    ],
  });
}

/// Central application state coordinator for Auth, Onboarding, and SAW live ranking.
class CapyMealSessionController extends ChangeNotifier {
  static const _uuid = Uuid();

  final AuthRepository _authRepo;
  final UserProfileRepository _profileRepo;
  final SawRepository _sawRepo;
  final NutritionCalculator _nutritionCalculator;
  final SawDecisionEngine _sawEngine;

  AuthUser? _user;
  UserProfile? _profile;
  SawEvaluation? _latestEvaluation;
  SawEvaluation? _liveEvaluation;
  List<SawEvaluation> _evaluationHistory = const [];
  Map<String, double> _priorityRatings = _defaultRatings();
  bool _isRestoring = true;
  bool _hasUnsavedSimulation = false;

  CapyMealSessionController({
    required this._authRepo,
    required this._profileRepo,
    required this._sawRepo,
    this._nutritionCalculator = const NutritionCalculator(),
    this._sawEngine = const SawDecisionEngine(),
  });

  factory CapyMealSessionController.createDefault() {
    if (FirebaseBootstrap.isReady) {
      return CapyMealSessionController(
        authRepo: FirebaseAuthRepository(),
        profileRepo: FirestoreUserProfileRepository(),
        sawRepo: FirestoreSawRepository(),
      );
    }
    return CapyMealSessionController(
      authRepo: LocalAuthRepository(),
      profileRepo: LocalUserProfileRepository(),
      sawRepo: LocalSawRepository(),
    );
  }

  static Map<String, double> _defaultRatings() => {
        'C1': 4.0,
        'C2': 3.0,
        'C3': 4.0,
        'C4': 4.0,
        'C5': 3.0,
        'C6': 3.0,
      };

  AuthUser? get user => _user;
  UserProfile? get profile => _profile;
  SawEvaluation? get latestEvaluation => _latestEvaluation;
  SawEvaluation? get activeEvaluation => _liveEvaluation ?? _latestEvaluation;
  List<SawEvaluation> get evaluationHistory => _evaluationHistory;
  Map<String, double> get priorityRatings => Map.unmodifiable(_priorityRatings);
  bool get isRestoring => _isRestoring;
  bool get isAuthenticated => _user != null;
  bool get needsOnboarding => _user != null && _profile == null;
  bool get hasUnsavedSimulation => _hasUnsavedSimulation;

  static DietPattern patternById(String id) {
    for (final p in MasterSeedData.dietPatterns) {
      if (p.id == id) return p;
    }
    return MasterSeedData.safeFallbackPattern;
  }

  static String constraintLabel(String id) {
    for (final c in MasterSeedData.healthConstraints) {
      if (c.id == id) return c.name;
    }
    return id;
  }

  static String formatFilterReason(SawAlternativeResult item) {
    final raw = item.filterReason;
    if (raw == null || raw.isEmpty) return 'Tidak sesuai kondisi kesehatan';
    const prefix = 'Tidak cocok dengan pantangan: ';
    if (!raw.startsWith(prefix)) return raw;
    final ids = raw
        .substring(prefix.length)
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map(constraintLabel)
        .join(', ');
    return 'Disaring karena: $ids';
  }

  Future<void> restoreSession() async {
    _isRestoring = true;
    notifyListeners();
    try {
      final current = await _authRepo.getCurrentUser();
      _user = current;
      if (current != null) {
        await _loadUserData(current.uid);
      }
    } finally {
      _isRestoring = false;
      notifyListeners();
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final authUser = await _authRepo.signInWithEmail(
      email: email,
      password: password,
    );
    _user = authUser;
    await _loadUserData(authUser.uid);
    notifyListeners();
  }

  Future<void> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final authUser = await _authRepo.signUpWithEmail(
      fullName: fullName,
      email: email,
      password: password,
    );
    _user = authUser;
    _profile = null;
    _latestEvaluation = null;
    _liveEvaluation = null;
    _evaluationHistory = const [];
    _priorityRatings = _defaultRatings();
    _hasUnsavedSimulation = false;
    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    final authUser = await _authRepo.signInWithGoogle();
    _user = authUser;
    await _loadUserData(authUser.uid);
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) =>
      _authRepo.sendPasswordReset(email);

  Future<void> signOut() async {
    await _authRepo.signOut();
    _user = null;
    _profile = null;
    _latestEvaluation = null;
    _liveEvaluation = null;
    _evaluationHistory = const [];
    _priorityRatings = _defaultRatings();
    _hasUnsavedSimulation = false;
    notifyListeners();
  }

  NutritionTargetResult previewNutritionTargets({
    required Gender gender,
    required DateTime birthDate,
    required double heightCm,
    required double currentWeightKg,
    required double targetWeightKg,
    required ActivityLevel activityLevel,
    required GoalType goalType,
    double? requestedWeeklyLossKg,
    MacroRatios macroRatios =
        const MacroRatios(carbsPct: 50, proteinPct: 25, fatPct: 25),
  }) {
    final now = DateTime.now();
    var age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    final safeAge = age.clamp(12, 95);
    return _nutritionCalculator.calculateTargets(
      gender: gender,
      currentWeightKg: currentWeightKg,
      targetWeightKg: targetWeightKg,
      heightCm: heightCm,
      ageYears: safeAge,
      activityLevel: activityLevel,
      goalType: goalType,
      macroRatios: macroRatios,
      requestedWeeklyLossKg: requestedWeeklyLossKg,
    );
  }

  Future<SawEvaluation> completeOnboarding(OnboardingSubmission input) async {
    final authUser = _user;
    if (authUser == null) {
      throw StateError('Pengguna belum masuk.');
    }

    final mergedRatings = {
      ..._defaultRatings(),
      ...input.priorityRatings,
    };
    _priorityRatings = mergedRatings;

    final evaluation = _sawEngine.evaluate(
      evaluationId: 'eval_${_uuid.v4().substring(0, 8)}',
      input: SawUserInput(
        uid: authUser.uid,
        goalType: input.goalType,
        dailyBudgetIdr: input.dailyBudgetIdr,
        eatingStyle: input.eatingStyle,
        cookingEquipment: input.cookingEquipment,
        healthConstraints: input.healthConstraints,
        priorityRatings: mergedRatings,
      ),
      triggerType: SawTriggerType.onboarding,
    );

    final winningPattern = patternById(evaluation.selectedPatternId);
    final nutrition = previewNutritionTargets(
      gender: input.gender,
      birthDate: input.birthDate,
      heightCm: input.heightCm,
      currentWeightKg: input.currentWeightKg,
      targetWeightKg: input.targetWeightKg,
      activityLevel: input.activityLevel,
      goalType: input.goalType,
      requestedWeeklyLossKg: input.requestedWeeklyLossKg,
      macroRatios: winningPattern.macroRatios,
    );

    final newProfile = UserProfile(
      uid: authUser.uid,
      fullName: authUser.displayName,
      email: authUser.email,
      gender: input.gender,
      birthDate: input.birthDate,
      heightCm: input.heightCm,
      currentWeightKg: input.currentWeightKg,
      targetWeightKg: input.targetWeightKg,
      activityLevel: input.activityLevel,
      goalType: input.goalType,
      dailyBudgetIdr: input.dailyBudgetIdr,
      eatingStyle: input.eatingStyle,
      cookingEquipment: input.cookingEquipment,
      bmr: nutrition.bmr,
      tdee: nutrition.tdee,
      targetCalories: nutrition.targetCalories,
      targetProteinG: nutrition.targetProteinG,
      targetCarbsG: nutrition.targetCarbsG,
      targetFatG: nutrition.targetFatG,
      healthConstraints: input.healthConstraints,
      activePatternId: evaluation.selectedPatternId,
      settings: UserSettings(reminders: input.reminders),
      updatedAt: DateTime.now().toUtc(),
    );

    await _profileRepo.saveProfile(newProfile);
    await _sawRepo.saveEvaluation(evaluation);

    _profile = newProfile;
    _latestEvaluation = evaluation;
    _liveEvaluation = evaluation;
    _hasUnsavedSimulation = false;
    _evaluationHistory = await _sawRepo.getEvaluations(authUser.uid);
    notifyListeners();
    return evaluation;
  }

  /// Pure synchronous client-side What-If SAW recalculation (< 5ms).
  SawEvaluation? previewPriorities(Map<String, double> nextRatings) {
    final currentProfile = _profile;
    if (currentProfile == null) return null;

    _priorityRatings = Map<String, double>.from(nextRatings);
    _liveEvaluation = _sawEngine.evaluate(
      evaluationId: 'preview',
      input: SawUserInput(
        uid: currentProfile.uid,
        goalType: currentProfile.goalType,
        dailyBudgetIdr: currentProfile.dailyBudgetIdr,
        eatingStyle: currentProfile.eatingStyle,
        cookingEquipment: currentProfile.cookingEquipment,
        healthConstraints: currentProfile.healthConstraints,
        priorityRatings: _priorityRatings,
      ),
      triggerType: SawTriggerType.simulator,
    );
    _hasUnsavedSimulation = true;
    notifyListeners();
    return _liveEvaluation;
  }

  SawEvaluation? resetPriorities() => previewPriorities({
        'C1': 3.0,
        'C2': 3.0,
        'C3': 3.0,
        'C4': 3.0,
        'C5': 3.0,
        'C6': 3.0,
      });

  /// Persists the chosen pattern & current weights to `saw_evaluations` + `users/{uid}`.
  Future<SawEvaluation?> applyPatternSelection({
    String? selectedPatternId,
    SawTriggerType triggerType = SawTriggerType.simulator,
  }) async {
    final currentProfile = _profile;
    if (currentProfile == null) return null;

    final baseEval = _sawEngine.evaluate(
      evaluationId: 'eval_${_uuid.v4().substring(0, 8)}',
      input: SawUserInput(
        uid: currentProfile.uid,
        goalType: currentProfile.goalType,
        dailyBudgetIdr: currentProfile.dailyBudgetIdr,
        eatingStyle: currentProfile.eatingStyle,
        cookingEquipment: currentProfile.cookingEquipment,
        healthConstraints: currentProfile.healthConstraints,
        priorityRatings: _priorityRatings,
      ),
      triggerType: triggerType,
    );

    final chosenId = selectedPatternId ?? baseEval.selectedPatternId;
    final evaluation = SawEvaluation(
      id: baseEval.id,
      uid: baseEval.uid,
      triggerType: baseEval.triggerType,
      weightsSnapshot: baseEval.weightsSnapshot,
      selectedPatternId: chosenId,
      results: baseEval.results,
      usedSafeFallback: baseEval.usedSafeFallback,
      createdAt: baseEval.createdAt,
    );

    final chosenPattern = patternById(chosenId);
    final updatedMacros = previewNutritionTargets(
      gender: currentProfile.gender,
      birthDate: currentProfile.birthDate,
      heightCm: currentProfile.heightCm,
      currentWeightKg: currentProfile.currentWeightKg,
      targetWeightKg: currentProfile.targetWeightKg,
      activityLevel: currentProfile.activityLevel,
      goalType: currentProfile.goalType,
      macroRatios: chosenPattern.macroRatios,
    );

    final updatedProfile = currentProfile.copyWith(
      activePatternId: chosenId,
      targetCalories: updatedMacros.targetCalories,
      targetProteinG: updatedMacros.targetProteinG,
      targetCarbsG: updatedMacros.targetCarbsG,
      targetFatG: updatedMacros.targetFatG,
      updatedAt: DateTime.now().toUtc(),
    );

    await _sawRepo.saveEvaluation(evaluation);
    await _profileRepo.saveProfile(updatedProfile);

    _profile = updatedProfile;
    _latestEvaluation = evaluation;
    _liveEvaluation = evaluation;
    _hasUnsavedSimulation = false;
    _evaluationHistory = await _sawRepo.getEvaluations(currentProfile.uid);
    notifyListeners();
    return evaluation;
  }

  Future<void> updateSettings(UserSettings nextSettings) async {
    final current = _profile;
    if (current == null) return;
    final updated = current.copyWith(
      settings: nextSettings,
      updatedAt: DateTime.now().toUtc(),
    );
    _profile = updated;
    notifyListeners();
    await _profileRepo.saveProfile(updated);
  }

  Future<void> updateHealthConstraints(List<String> nextConstraints) async {
    final current = _profile;
    if (current == null) return;
    final evaluation = _sawEngine.evaluate(
      evaluationId: 'eval_${_uuid.v4().substring(0, 8)}',
      input: SawUserInput(
        uid: current.uid,
        goalType: current.goalType,
        dailyBudgetIdr: current.dailyBudgetIdr,
        eatingStyle: current.eatingStyle,
        cookingEquipment: current.cookingEquipment,
        healthConstraints: nextConstraints,
        priorityRatings: _priorityRatings,
      ),
      triggerType: SawTriggerType.recalibration,
    );

    final nextPattern = patternById(evaluation.selectedPatternId);
    final updatedMacros = previewNutritionTargets(
      gender: current.gender,
      birthDate: current.birthDate,
      heightCm: current.heightCm,
      currentWeightKg: current.currentWeightKg,
      targetWeightKg: current.targetWeightKg,
      activityLevel: current.activityLevel,
      goalType: current.goalType,
      macroRatios: nextPattern.macroRatios,
    );

    final updated = current.copyWith(
      healthConstraints: List<String>.from(nextConstraints),
      activePatternId: evaluation.selectedPatternId,
      targetCalories: updatedMacros.targetCalories,
      targetProteinG: updatedMacros.targetProteinG,
      targetCarbsG: updatedMacros.targetCarbsG,
      targetFatG: updatedMacros.targetFatG,
      updatedAt: DateTime.now().toUtc(),
    );

    _profile = updated;
    _latestEvaluation = evaluation;
    _liveEvaluation = evaluation;
    await _profileRepo.saveProfile(updated);
    await _sawRepo.saveEvaluation(evaluation);
    _evaluationHistory = await _sawRepo.getEvaluations(current.uid);
    notifyListeners();
  }

  Future<void> _loadUserData(String uid) async {
    _profile = await _profileRepo.getProfile(uid);
    _evaluationHistory = await _sawRepo.getEvaluations(uid);
    _latestEvaluation =
        _evaluationHistory.isNotEmpty ? _evaluationHistory.first : null;
    if (_latestEvaluation == null && _profile != null) {
      _latestEvaluation = _sawEngine.evaluate(
        evaluationId: 'eval_${_uuid.v4().substring(0, 8)}',
        input: SawUserInput(
          uid: uid,
          goalType: _profile!.goalType,
          dailyBudgetIdr: _profile!.dailyBudgetIdr,
          eatingStyle: _profile!.eatingStyle,
          cookingEquipment: _profile!.cookingEquipment,
          healthConstraints: _profile!.healthConstraints,
          priorityRatings: _priorityRatings,
        ),
        triggerType: SawTriggerType.onboarding,
      );
    }
    _liveEvaluation = _latestEvaluation;
    _hasUnsavedSimulation = false;
  }
}
