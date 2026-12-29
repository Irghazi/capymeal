import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../../core/services/bangunweb_ai_client.dart';
import '../../domain/domain.dart';
import '../models/models.dart';
import '../seed/master_seed_data.dart';

class DetectedFoodItem {
  final FoodItem food;
  final double urtQuantity;
  final double confidence;

  const DetectedFoodItem({
    required this.food,
    required this.urtQuantity,
    required this.confidence,
  });

  DetectedFoodItem copyWith({double? urtQuantity}) => DetectedFoodItem(
        food: food,
        urtQuantity: urtQuantity ?? this.urtQuantity,
        confidence: confidence,
      );

  double get calories => (food.caloriesKcal * urtQuantity * 10).round() / 10;
  double get proteinG => (food.proteinG * urtQuantity * 10).round() / 10;
  double get carbsG => (food.carbsG * urtQuantity * 10).round() / 10;
  double get fatG => (food.fatG * urtQuantity * 10).round() / 10;
}

class ScanFoodResult {
  final List<DetectedFoodItem> items;
  final bool usedFallback;
  final String? note;

  const ScanFoodResult({
    required this.items,
    this.usedFallback = false,
    this.note,
  });

  int get totalCalories =>
      items.fold<double>(0, (sum, i) => sum + i.calories).round();

  int get avgConfidencePct {
    if (items.isEmpty) return 0;
    final avg =
        items.fold<double>(0, (s, i) => s + i.confidence) / items.length;
    return (avg * 100).round().clamp(0, 100);
  }
}

class KapiChatReply {
  final String text;
  final ChatInlineAction? inlineAction;
  final Map<String, dynamic> contextSnapshot;
  final bool usedFallback;

  const KapiChatReply({
    required this.text,
    this.inlineAction,
    required this.contextSnapshot,
    this.usedFallback = false,
  });
}

/// Anti-hallucination AI orchestration layer powered by BangunWebAI (`deepseek-v4.1-flash`)
/// with deterministic DB nutrition grounding and offline-safe local fallback.
class CapyMealAiService {
  static const _uuid = Uuid();

  final BangunWebAiClient _client;
  final RecipeNutritionCalculator _recipeCalc;

  late final Map<String, FoodItem> _catalog = {
    for (final f in MasterSeedData.foodItems) f.id: f,
  };

  CapyMealAiService({
    BangunWebAiClient? client,
    RecipeNutritionCalculator? recipeCalc,
  })  : _client = client ?? BangunWebAiClient(),
        _recipeCalc = recipeCalc ?? const RecipeNutritionCalculator();

  // ---------------------------------------------------------------------------
  // 1. AI VISION FOOD SCANNER (`06_Scan_Lauk`)
  // ---------------------------------------------------------------------------
  Future<ScanFoodResult> scanFoodPhoto({
    required List<String> userConstraints,
    Uint8List? imageBytes,
    String? hintDescription,
  }) async {
    final safeCatalog = MasterSeedData.foodItems
        .where((f) => f.isSafeFor(userConstraints))
        .toList();
    final allowedIds = safeCatalog.map((f) => '${f.id} (${f.name})').join(', ');

    if (_client.isConfigured &&
        (imageBytes != null ||
            (hintDescription != null && hintDescription.trim().isNotEmpty))) {
      final userContent = <dynamic>[
        {
          'type': 'text',
          'text':
              'Identifikasi lauk makanan Indonesia pada foto/deskripsi berikut dan petakan HANYA ke ID katalog yang tersedia: [$allowedIds]. '
                  'Balas JSON ketat: {"items":[{"food_item_id":"...","urt_quantity":1.0,"confidence":0.9}]}.'
                  '${hintDescription != null && hintDescription.isNotEmpty ? ' Catatan: $hintDescription' : ''}',
        },
        if (imageBytes != null)
          {
            'type': 'image_url',
            'image_url': {
              'url': 'data:image/jpeg;base64,${base64Encode(imageBytes)}',
            },
          },
      ];

      final raw = await _client.completeChat(
        messages: [
          {
            'role': 'system',
            'content':
                'Kamu pemindai makanan Indonesia. Balas HANYA JSON valid dengan ID yang ada di katalog.',
          },
          {'role': 'user', 'content': userContent},
        ],
        expectJson: true,
        temperature: 0.2,
      );

      final parsed = _parseDetectedItems(raw, userConstraints);
      if (parsed.isNotEmpty) {
        return ScanFoodResult(items: parsed, usedFallback: false);
      }
    }

    // Graceful deterministic local fallback (matches safe Indonesian URT meal).
    return ScanFoodResult(
      items: _fallbackScanItems(userConstraints, hintDescription),
      usedFallback: true,
      note: 'Estimasi cepat lokal aktif. Sesuaikan takaran sebelum menyimpan.',
    );
  }

  List<DetectedFoodItem> _parseDetectedItems(
    String? raw,
    List<String> userConstraints,
  ) {
    final map = _extractJsonMap(raw);
    if (map == null) return const [];
    final rawList = map['items'] as List<dynamic>? ?? const [];
    final result = <DetectedFoodItem>[];
    for (final entry in rawList) {
      if (entry is! Map) continue;
      final id = entry['food_item_id']?.toString().trim();
      if (id == null) continue;
      final food = _catalog[id];
      if (food == null || !food.isSafeFor(userConstraints)) continue;
      final qty =
          ((entry['urt_quantity'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 5.0);
      final conf =
          ((entry['confidence'] as num?)?.toDouble() ?? 0.88).clamp(0.5, 0.99);
      result.add(
        DetectedFoodItem(food: food, urtQuantity: qty, confidence: conf),
      );
    }
    return result;
  }

  List<DetectedFoodItem> _fallbackScanItems(
    List<String> constraints,
    String? hint,
  ) {
    final lower = (hint ?? '').toLowerCase();
    if (lower.isNotEmpty) {
      final matched = MasterSeedData.foodItems
          .where(
            (f) =>
                f.isSafeFor(constraints) &&
                lower.contains(f.name.toLowerCase().split(' ').first),
          )
          .take(3)
          .map(
            (f) => DetectedFoodItem(food: f, urtQuantity: 1.0, confidence: 0.9),
          )
          .toList();
      if (matched.isNotEmpty) return matched;
    }

    FoodItem pick(List<String> ids) {
      for (final id in ids) {
        final f = _catalog[id];
        if (f != null && f.isSafeFor(constraints)) return f;
      }
      return MasterSeedData.foodItems.firstWhere(
        (f) => f.isSafeFor(constraints),
        orElse: () => MasterSeedData.foodItems.first,
      );
    }

    return [
      DetectedFoodItem(
        food: pick(const ['nasi_putih', 'nasi_merah']),
        urtQuantity: 1.0,
        confidence: 0.95,
      ),
      DetectedFoodItem(
        food: pick(const ['dada_ayam_panggang', 'tempe_kukus', 'telur_rebus']),
        urtQuantity: 1.0,
        confidence: 0.93,
      ),
      DetectedFoodItem(
        food: pick(const ['tumis_kangkung', 'sayur_bayam', 'capcay_sayur']),
        urtQuantity: 1.0,
        confidence: 0.91,
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // 2. ANTI-HALLUCINATION AI RECIPE GENERATOR (`07_Resep`)
  // ---------------------------------------------------------------------------
  Future<Recipe> generateConstraintRecipe({
    required UserProfile profile,
    required DailySummary summary,
    required List<String> fridgeFoodIds,
    required int maxPrepMin,
    required CookingEquipment equipment,
  }) async {
    final safeFoods = MasterSeedData.foodItems
        .where((f) => f.isSafeFor(profile.healthConstraints))
        .toList();
    final safeIds = safeFoods.map((f) => f.id).join(', ');
    final fridgeNames = fridgeFoodIds
        .map((id) => _catalog[id]?.name ?? id)
        .join(', ');

    if (_client.isConfigured) {
      final raw = await _client.completeChat(
        messages: [
          {
            'role': 'system',
            'content':
                'Kamu koki gizi Indonesia CapyMeal. Buat 1 resep praktis dari katalog ID resmi. '
                    'JANGAN menghitung kalori sendiri; cukup kembalikan bahan dan gram. '
                    'Balas HANYA JSON: {"title":"...","prep_time_min":12,"ingredients":[{"food_item_id":"...","quantity_g":100,"urt_display":"1 potong"}],"steps":["..."]}.',
          },
          {
            'role': 'user',
            'content':
                'Sisa kuota: ${summary.remainingCalories} kkal, sisa protein: ${(summary.targetProteinG - summary.consumedProteinG).round()}g. '
                    'Bahan tersedia: [$fridgeNames]. Maks waktu: $maxPrepMin menit. Alat: ${equipment.name}. '
                    'Pantangan: ${profile.healthConstraints.join(', ')}. '
                    'Gunakan HANYA food_item_id dari daftar ini: [$safeIds].',
          },
        ],
        expectJson: true,
        temperature: 0.4,
      );

      final aiRecipe = _buildDeterministicRecipeFromAi(
        raw: raw,
        profile: profile,
        equipment: equipment,
      );
      if (aiRecipe != null) return aiRecipe;
    }

    return _buildSafeFallbackRecipe(
      profile: profile,
      fridgeFoodIds: fridgeFoodIds,
      maxPrepMin: maxPrepMin,
      equipment: equipment,
    );
  }

  /// Strictly recalculates calories/macros via `RecipeNutritionCalculator` from DB.
  Recipe? _buildDeterministicRecipeFromAi({
    required String? raw,
    required UserProfile profile,
    required CookingEquipment equipment,
  }) {
    final map = _extractJsonMap(raw);
    if (map == null) return null;

    final title = map['title']?.toString().trim();
    final rawIngs = map['ingredients'] as List<dynamic>? ?? const [];
    final rawSteps = (map['steps'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (title == null || title.isEmpty || rawIngs.isEmpty) return null;

    final ingredients = <RecipeIngredient>[];
    for (final entry in rawIngs) {
      if (entry is! Map) continue;
      final id = entry['food_item_id']?.toString().trim();
      if (id == null || !_catalog.containsKey(id)) continue;
      final food = _catalog[id]!;
      final qtyG =
          ((entry['quantity_g'] as num?)?.toDouble() ?? food.urtWeightG)
              .clamp(15.0, 500.0);
      final urt = entry['urt_display']?.toString().trim();
      ingredients.add(
        RecipeIngredient(
          foodItemId: id,
          quantityG: qtyG,
          urtDisplay: (urt != null && urt.isNotEmpty) ? urt : food.urtLabel,
        ),
      );
    }
    if (ingredients.isEmpty) return null;

    try {
      final nutrition = _recipeCalc.calculateFromIngredients(
        ingredients: ingredients,
        foodCatalog: _catalog,
        userConstraints: profile.healthConstraints,
      );
      if (!nutrition.isSafe) return null;

      return Recipe(
        id: 'rec_ai_${_uuid.v4().substring(0, 8)}',
        uid: profile.uid,
        title: title,
        prepTimeMin: ((map['prep_time_min'] as num?)?.toInt() ?? 15).clamp(5, 45),
        requiredEquipment: equipment,
        totalCalories: nutrition.totalCalories,
        totalProteinG: nutrition.totalProteinG,
        totalCarbsG: nutrition.totalCarbsG,
        totalFatG: nutrition.totalFatG,
        estimatedCostIdr: nutrition.estimatedCostIdr,
        ingredients: ingredients,
        steps: rawSteps.isEmpty
            ? const [
                'Siapkan seluruh bahan dan potong rapi.',
                'Masak dengan sedikit minyak hingga matang merata.',
                'Sajikan hangat sesuai porsi harianmu.',
              ]
            : rawSteps,
        sourceType: RecipeSource.aiGenerated,
        createdAt: DateTime.now().toUtc(),
      );
    } catch (_) {
      return null;
    }
  }

  Recipe _buildSafeFallbackRecipe({
    required UserProfile profile,
    required List<String> fridgeFoodIds,
    required int maxPrepMin,
    required CookingEquipment equipment,
  }) {
    // Prefer safe curated recipe matching fridge ingredients first.
    for (final curated in MasterSeedData.curatedRecipes) {
      final check = _recipeCalc.calculateFromIngredients(
        ingredients: curated.ingredients,
        foodCatalog: _catalog,
        userConstraints: profile.healthConstraints,
      );
      final usesFridge = fridgeFoodIds.isEmpty ||
          curated.ingredients.any((i) => fridgeFoodIds.contains(i.foodItemId));
      if (check.isSafe && usesFridge && curated.prepTimeMin <= maxPrepMin + 5) {
        return curated;
      }
    }

    // Build deterministic recipe straight from safe fridge picks.
    final safePicks = fridgeFoodIds
        .map((id) => _catalog[id])
        .whereType<FoodItem>()
        .where((f) => f.isSafeFor(profile.healthConstraints))
        .take(3)
        .toList();

    final baseFoods = safePicks.isNotEmpty
        ? safePicks
        : [
            _catalog['telur_rebus']!,
            _catalog['tempe_kukus']!,
            _catalog['sayur_bayam']!,
          ].where((f) => f.isSafeFor(profile.healthConstraints)).toList();

    final ingredients = baseFoods
        .map(
          (f) => RecipeIngredient(
            foodItemId: f.id,
            quantityG: f.urtWeightG,
            urtDisplay: f.urtLabel,
          ),
        )
        .toList();

    final calc = _recipeCalc.calculateFromIngredients(
      ingredients: ingredients,
      foodCatalog: _catalog,
      userConstraints: profile.healthConstraints,
    );

    return Recipe(
      id: 'rec_safe_${_uuid.v4().substring(0, 8)}',
      uid: profile.uid,
      title: 'Tumis ${baseFoods.map((f) => f.name.split(' ').first).join(' & ')}',
      prepTimeMin: maxPrepMin.clamp(10, 20),
      requiredEquipment: equipment,
      totalCalories: calc.totalCalories,
      totalProteinG: calc.totalProteinG,
      totalCarbsG: calc.totalCarbsG,
      totalFatG: calc.totalFatG,
      estimatedCostIdr: calc.estimatedCostIdr,
      ingredients: ingredients,
      steps: const [
        'Cuci bersih dan potong seluruh bahan menjadi ukuran siap santap.',
        'Tumis atau kukus dengan sedikit minyak dan bumbu secukupnya selama 10 menit.',
        'Angkat dan nikmati hangat sesuai takaran porsi.',
      ],
      sourceType: RecipeSource.curated,
      createdAt: DateTime.now().toUtc(),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. CONTEXTUAL NUTRITION CHATBOT (`08_Kapi_Chat` — Koki Kapi)
  // ---------------------------------------------------------------------------
  Future<KapiChatReply> chatWithKokiKapi({
    required UserProfile profile,
    required DailySummary summary,
    required String activePatternName,
    required List<ChatMessage> history,
    required String userMessage,
  }) async {
    final remKcal = summary.remainingCalories;
    final remProtein = (summary.targetProteinG - summary.consumedProteinG)
        .round()
        .clamp(0, 200);
    final snapshot = <String, dynamic>{
      'active_pattern': activePatternName,
      'remaining_kcal': remKcal,
      'remaining_protein_g': remProtein,
      'constraints': profile.healthConstraints,
      'is_recovery_mode': summary.isRecoveryMode,
    };

    final safeSuggestions = MasterSeedData.foodItems
        .where(
          (f) =>
              f.isSafeFor(profile.healthConstraints) &&
              (f.category == FoodCategory.protein ||
                  f.category == FoodCategory.snack),
        )
        .take(10)
        .map((f) => '${f.id}: ${f.name} (${f.caloriesKcal.round()}kkal, P${f.proteinG.round()}g)')
        .join('; ');

    if (_client.isConfigured) {
      final msgs = <Map<String, dynamic>>[
        {
          'role': 'system',
          'content':
              'Kamu Koki Kapi, asisten gizi ramah aplikasi CapyMeal. Jawab singkat (maks 3 kalimat), hangat, praktis berbahasa Indonesia tanpa jargon teknis. '
                  'Konteks user: Pola "$activePatternName", sisa kuota $remKcal kkal, sisa protein ${remProtein}g, pantangan: ${profile.healthConstraints.isEmpty ? 'tidak ada' : profile.healthConstraints.join(', ')}. '
                  'Jika menyarankan lauk/menu, pilih food_item_id valid dari: [$safeSuggestions]. '
                  'Balas HANYA JSON: {"reply":"...","suggested_food_id":"id_atau_null","suggested_qty":1.0}.',
        },
        ...history.take(6).map(
              (m) => {
                'role': m.sender == ChatSender.user ? 'user' : 'assistant',
                'content': m.content,
              },
            ),
        {'role': 'user', 'content': userMessage},
      ];

      final raw = await _client.completeChat(
        messages: msgs,
        expectJson: true,
        temperature: 0.5,
      );
      final parsed = _extractJsonMap(raw);
      final replyText = parsed?['reply']?.toString().trim();
      if (replyText != null && replyText.isNotEmpty) {
        final suggestedId = parsed?['suggested_food_id']?.toString().trim();
        final qty =
            ((parsed?['suggested_qty'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0);
        ChatInlineAction? action;
        if (suggestedId != null && _catalog.containsKey(suggestedId)) {
          final food = _catalog[suggestedId]!;
          if (food.isSafeFor(profile.healthConstraints)) {
            action = ChatInlineAction(
              title: qty == 1.0 ? food.name : '${qty.toStringAsFixed(0)}× ${food.name}',
              caloriesKcal: (food.caloriesKcal * qty).round(),
              proteinG: (food.proteinG * qty).round(),
              carbsG: (food.carbsG * qty).round(),
              fatG: (food.fatG * qty).round(),
              foodItemId: food.id,
            );
          }
        }
        return KapiChatReply(
          text: replyText,
          inlineAction: action,
          contextSnapshot: snapshot,
          usedFallback: false,
        );
      }
    }

    // Smart context-aware offline fallback with real safe DB inline action card.
    final safeFood = MasterSeedData.foodItems.firstWhere(
      (f) =>
          f.isSafeFor(profile.healthConstraints) &&
          f.category == FoodCategory.protein &&
          f.estimatedPriceIdr <= 15000,
      orElse: () => MasterSeedData.foodItems.firstWhere(
        (f) => f.isSafeFor(profile.healthConstraints),
        orElse: () => MasterSeedData.foodItems.first,
      ),
    );
    final isGerd = profile.healthConstraints.contains('gerd');
    final lowerMsg = userMessage.toLowerCase();

    final reply = lowerMsg.contains('goreng') && isGerd
        ? 'Boleh sesekali, tapi minyak berlebih kurang nyaman untuk lambungmu. Sisa kuotamu $remKcal kkal — lebih pas pilih ${safeFood.name} yang lebih ringan dan tetap tinggi protein.'
        : 'Sisa kuotamu hari ini $remKcal kkal dan butuh sekitar ${remProtein}g protein lagi. Untuk pola $activePatternName, kamu bisa pilih ${safeFood.name} (${safeFood.urtLabel}) yang pas dan hemat.';

    return KapiChatReply(
      text: reply,
      inlineAction: ChatInlineAction(
        title: safeFood.name,
        caloriesKcal: safeFood.caloriesKcal.round(),
        proteinG: safeFood.proteinG.round(),
        carbsG: safeFood.carbsG.round(),
        fatG: safeFood.fatG.round(),
        foodItemId: safeFood.id,
      ),
      contextSnapshot: snapshot,
      usedFallback: true,
    );
  }

  Map<String, dynamic>? _extractJsonMap(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final direct = jsonDecode(raw);
      if (direct is Map<String, dynamic>) return direct;
    } catch (_) {}
    final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw);
    if (match == null) return null;
    try {
      final extracted = jsonDecode(match.group(0)!);
      if (extracted is Map<String, dynamic>) return extracted;
    } catch (_) {}
    return null;
  }
}
