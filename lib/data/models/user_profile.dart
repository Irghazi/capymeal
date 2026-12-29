enum Gender { male, female }

enum ActivityLevel { sedentary, light, moderate, active }

enum GoalType { loseWeight, gainMuscle, maintain, medical }

enum EatingStyle { cook, buy, mixed }

enum CookingEquipment { none, riceCooker, stove, full }

class ReminderSetting {
  final String mealSlot;
  final String timeHm;
  final bool enabled;

  const ReminderSetting({
    required this.mealSlot,
    required this.timeHm,
    this.enabled = true,
  });

  Map<String, dynamic> toMap() => {
        'meal_slot': mealSlot,
        'time_hm': timeHm,
        'enabled': enabled,
      };

  factory ReminderSetting.fromMap(Map<String, dynamic> map) => ReminderSetting(
        mealSlot: map['meal_slot'] as String,
        timeHm: map['time_hm'] as String,
        enabled: map['enabled'] as bool? ?? true,
      );
}

class UserSettings {
  final bool soundClick;
  final bool soundChat;
  final bool haptic;
  final bool autoRecovery;
  final List<ReminderSetting> reminders;

  const UserSettings({
    this.soundClick = true,
    this.soundChat = true,
    this.haptic = true,
    this.autoRecovery = true,
    this.reminders = const [
      ReminderSetting(mealSlot: 'breakfast', timeHm: '07:30'),
      ReminderSetting(mealSlot: 'lunch', timeHm: '12:30'),
      ReminderSetting(mealSlot: 'dinner', timeHm: '18:30'),
    ],
  });

  UserSettings copyWith({
    bool? soundClick,
    bool? soundChat,
    bool? haptic,
    bool? autoRecovery,
    List<ReminderSetting>? reminders,
  }) =>
      UserSettings(
        soundClick: soundClick ?? this.soundClick,
        soundChat: soundChat ?? this.soundChat,
        haptic: haptic ?? this.haptic,
        autoRecovery: autoRecovery ?? this.autoRecovery,
        reminders: reminders ?? this.reminders,
      );

  Map<String, dynamic> toMap() => {
        'sound_click': soundClick,
        'sound_chat': soundChat,
        'haptic': haptic,
        'auto_recovery': autoRecovery,
        'reminders': reminders.map((r) => r.toMap()).toList(),
      };

  factory UserSettings.fromMap(Map<String, dynamic> map) => UserSettings(
        soundClick: map['sound_click'] as bool? ?? true,
        soundChat: map['sound_chat'] as bool? ?? true,
        haptic: map['haptic'] as bool? ?? true,
        autoRecovery: map['auto_recovery'] as bool? ?? true,
        reminders: (map['reminders'] as List<dynamic>? ?? const [])
            .map((e) => ReminderSetting.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class UserProfile {
  final String uid;
  final String fullName;
  final String email;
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
  final int bmr;
  final int tdee;
  final int targetCalories;
  final int targetProteinG;
  final int targetCarbsG;
  final int targetFatG;
  final List<String> healthConstraints;
  final String? activePatternId;
  final UserSettings settings;
  final DateTime updatedAt;

  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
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
    required this.bmr,
    required this.tdee,
    required this.targetCalories,
    required this.targetProteinG,
    required this.targetCarbsG,
    required this.targetFatG,
    this.healthConstraints = const [],
    this.activePatternId,
    this.settings = const UserSettings(),
    required this.updatedAt,
  });

  int ageAt(DateTime reference) {
    var age = reference.year - birthDate.year;
    final hadBirthday = reference.month > birthDate.month ||
        (reference.month == birthDate.month && reference.day >= birthDate.day);
    if (!hadBirthday) age--;
    return age < 1 ? 1 : age;
  }

  UserProfile copyWith({
    String? fullName,
    String? email,
    Gender? gender,
    DateTime? birthDate,
    double? heightCm,
    double? currentWeightKg,
    double? targetWeightKg,
    ActivityLevel? activityLevel,
    GoalType? goalType,
    int? dailyBudgetIdr,
    EatingStyle? eatingStyle,
    CookingEquipment? cookingEquipment,
    int? bmr,
    int? tdee,
    int? targetCalories,
    int? targetProteinG,
    int? targetCarbsG,
    int? targetFatG,
    List<String>? healthConstraints,
    String? activePatternId,
    UserSettings? settings,
    DateTime? updatedAt,
  }) =>
      UserProfile(
        uid: uid,
        fullName: fullName ?? this.fullName,
        email: email ?? this.email,
        gender: gender ?? this.gender,
        birthDate: birthDate ?? this.birthDate,
        heightCm: heightCm ?? this.heightCm,
        currentWeightKg: currentWeightKg ?? this.currentWeightKg,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
        activityLevel: activityLevel ?? this.activityLevel,
        goalType: goalType ?? this.goalType,
        dailyBudgetIdr: dailyBudgetIdr ?? this.dailyBudgetIdr,
        eatingStyle: eatingStyle ?? this.eatingStyle,
        cookingEquipment: cookingEquipment ?? this.cookingEquipment,
        bmr: bmr ?? this.bmr,
        tdee: tdee ?? this.tdee,
        targetCalories: targetCalories ?? this.targetCalories,
        targetProteinG: targetProteinG ?? this.targetProteinG,
        targetCarbsG: targetCarbsG ?? this.targetCarbsG,
        targetFatG: targetFatG ?? this.targetFatG,
        healthConstraints: healthConstraints ?? this.healthConstraints,
        activePatternId: activePatternId ?? this.activePatternId,
        settings: settings ?? this.settings,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'full_name': fullName,
        'email': email,
        'profile': {
          'gender': gender.name,
          'birth_date': birthDate.toIso8601String(),
          'height_cm': heightCm,
          'current_weight_kg': currentWeightKg,
          'target_weight_kg': targetWeightKg,
          'activity_level': activityLevel.name,
          'goal_type': goalType.name,
          'daily_budget_idr': dailyBudgetIdr,
          'eating_style': eatingStyle.name,
          'cooking_equipment': cookingEquipment.name,
          'bmr': bmr,
          'tdee': tdee,
          'target_calories': targetCalories,
          'target_protein_g': targetProteinG,
          'target_carbs_g': targetCarbsG,
          'target_fat_g': targetFatG,
        },
        'health_constraints': healthConstraints,
        'active_pattern_id': activePatternId,
        'settings': settings.toMap(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final p = Map<String, dynamic>.from(map['profile'] as Map);
    return UserProfile(
      uid: map['uid'] as String,
      fullName: map['full_name'] as String,
      email: map['email'] as String,
      gender: Gender.values.byName(p['gender'] as String),
      birthDate: DateTime.parse(p['birth_date'] as String),
      heightCm: (p['height_cm'] as num).toDouble(),
      currentWeightKg: (p['current_weight_kg'] as num).toDouble(),
      targetWeightKg: (p['target_weight_kg'] as num).toDouble(),
      activityLevel: ActivityLevel.values.byName(p['activity_level'] as String),
      goalType: GoalType.values.byName(p['goal_type'] as String),
      dailyBudgetIdr: (p['daily_budget_idr'] as num).toInt(),
      eatingStyle: EatingStyle.values.byName(p['eating_style'] as String),
      cookingEquipment:
          CookingEquipment.values.byName(p['cooking_equipment'] as String),
      bmr: (p['bmr'] as num).toInt(),
      tdee: (p['tdee'] as num).toInt(),
      targetCalories: (p['target_calories'] as num).toInt(),
      targetProteinG: (p['target_protein_g'] as num).toInt(),
      targetCarbsG: (p['target_carbs_g'] as num).toInt(),
      targetFatG: (p['target_fat_g'] as num).toInt(),
      healthConstraints: List<String>.from(map['health_constraints'] as List? ?? const []),
      activePatternId: map['active_pattern_id'] as String?,
      settings: map['settings'] != null
          ? UserSettings.fromMap(Map<String, dynamic>.from(map['settings'] as Map))
          : const UserSettings(),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
