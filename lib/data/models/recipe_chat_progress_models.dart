import 'user_profile.dart';

enum RecipeSource { curated, aiGenerated }

enum ChatSender { user, assistant }

class RecipeIngredient {
  final String foodItemId;
  final double quantityG;
  final String urtDisplay;

  const RecipeIngredient({
    required this.foodItemId,
    required this.quantityG,
    required this.urtDisplay,
  });

  Map<String, dynamic> toMap() => {
        'food_item_id': foodItemId,
        'quantity_g': quantityG,
        'urt_display': urtDisplay,
      };

  factory RecipeIngredient.fromMap(Map<String, dynamic> map) =>
      RecipeIngredient(
        foodItemId: map['food_item_id'] as String,
        quantityG: (map['quantity_g'] as num).toDouble(),
        urtDisplay: map['urt_display'] as String,
      );
}

class Recipe {
  final String id;
  final String? uid;
  final String title;
  final int prepTimeMin;
  final CookingEquipment requiredEquipment;
  final int servings;
  final double totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final int estimatedCostIdr;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  final RecipeSource sourceType;
  final DateTime createdAt;

  const Recipe({
    required this.id,
    this.uid,
    required this.title,
    required this.prepTimeMin,
    required this.requiredEquipment,
    this.servings = 1,
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.estimatedCostIdr,
    required this.ingredients,
    required this.steps,
    this.sourceType = RecipeSource.curated,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'title': title,
        'prep_time_min': prepTimeMin,
        'required_equipment': requiredEquipment.name,
        'servings': servings,
        'total_calories': totalCalories,
        'total_protein_g': totalProteinG,
        'total_carbs_g': totalCarbsG,
        'total_fat_g': totalFatG,
        'estimated_cost_idr': estimatedCostIdr,
        'ingredients': ingredients.map((i) => i.toMap()).toList(),
        'steps': steps,
        'source_type': sourceType.name,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory Recipe.fromMap(Map<String, dynamic> map) => Recipe(
        id: map['id'] as String,
        uid: map['uid'] as String?,
        title: map['title'] as String,
        prepTimeMin: (map['prep_time_min'] as num).toInt(),
        requiredEquipment:
            CookingEquipment.values.byName(map['required_equipment'] as String),
        servings: (map['servings'] as num? ?? 1).toInt(),
        totalCalories: (map['total_calories'] as num).toDouble(),
        totalProteinG: (map['total_protein_g'] as num).toDouble(),
        totalCarbsG: (map['total_carbs_g'] as num).toDouble(),
        totalFatG: (map['total_fat_g'] as num).toDouble(),
        estimatedCostIdr: (map['estimated_cost_idr'] as num).toInt(),
        ingredients: (map['ingredients'] as List<dynamic>)
            .map((e) => RecipeIngredient.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        steps: List<String>.from(map['steps'] as List? ?? const []),
        sourceType: RecipeSource.values.byName(map['source_type'] as String),
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class ChatInlineAction {
  final String title;
  final int caloriesKcal;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String? foodItemId;
  final String? recipeId;

  const ChatInlineAction({
    required this.title,
    required this.caloriesKcal,
    required this.proteinG,
    this.carbsG = 0,
    this.fatG = 0,
    this.foodItemId,
    this.recipeId,
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'calories_kcal': caloriesKcal,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'food_item_id': foodItemId,
        'recipe_id': recipeId,
      };

  factory ChatInlineAction.fromMap(Map<String, dynamic> map) =>
      ChatInlineAction(
        title: map['title'] as String,
        caloriesKcal: (map['calories_kcal'] as num).toInt(),
        proteinG: (map['protein_g'] as num).toInt(),
        carbsG: (map['carbs_g'] as num? ?? 0).toInt(),
        fatG: (map['fat_g'] as num? ?? 0).toInt(),
        foodItemId: map['food_item_id'] as String?,
        recipeId: map['recipe_id'] as String?,
      );
}

class ChatMessage {
  final String id;
  final String sessionId;
  final ChatSender sender;
  final String content;
  final Map<String, dynamic>? contextSnapshot;
  final ChatInlineAction? inlineAction;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.sessionId,
    required this.sender,
    required this.content,
    this.contextSnapshot,
    this.inlineAction,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'session_id': sessionId,
        'sender': sender.name,
        'content': content,
        'context_snapshot': contextSnapshot,
        'inline_action': inlineAction?.toMap(),
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
        id: map['id'] as String,
        sessionId: map['session_id'] as String,
        sender: ChatSender.values.byName(map['sender'] as String),
        content: map['content'] as String,
        contextSnapshot: map['context_snapshot'] != null
            ? Map<String, dynamic>.from(map['context_snapshot'] as Map)
            : null,
        inlineAction: map['inline_action'] != null
            ? ChatInlineAction.fromMap(
                Map<String, dynamic>.from(map['inline_action'] as Map),
              )
            : null,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class WeeklyProgress {
  final String weekId;
  final String uid;
  final String weekStartDate;
  final double recordedWeightKg;
  final double adherencePct;
  final int avgCaloriesKcal;
  final bool needsRecalibration;
  final String? notes;
  final DateTime createdAt;

  const WeeklyProgress({
    required this.weekId,
    required this.uid,
    required this.weekStartDate,
    required this.recordedWeightKg,
    required this.adherencePct,
    required this.avgCaloriesKcal,
    this.needsRecalibration = false,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'week_id': weekId,
        'uid': uid,
        'week_start_date': weekStartDate,
        'recorded_weight_kg': recordedWeightKg,
        'adherence_pct': adherencePct,
        'avg_calories_kcal': avgCaloriesKcal,
        'needs_recalibration': needsRecalibration,
        'notes': notes,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory WeeklyProgress.fromMap(Map<String, dynamic> map) => WeeklyProgress(
        weekId: map['week_id'] as String,
        uid: map['uid'] as String,
        weekStartDate: map['week_start_date'] as String,
        recordedWeightKg: (map['recorded_weight_kg'] as num).toDouble(),
        adherencePct: (map['adherence_pct'] as num).toDouble(),
        avgCaloriesKcal: (map['avg_calories_kcal'] as num).toInt(),
        needsRecalibration: map['needs_recalibration'] as bool? ?? false,
        notes: map['notes'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
