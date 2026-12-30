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
  final String? healthNote;
  final bool isCustomEstimate;

  const DetectedFoodItem({
    required this.food,
    required this.urtQuantity,
    required this.confidence,
    this.healthNote,
    this.isCustomEstimate = false,
  });

  DetectedFoodItem copyWith({double? urtQuantity, String? healthNote}) =>
      DetectedFoodItem(
        food: food,
        urtQuantity: urtQuantity ?? this.urtQuantity,
        confidence: confidence,
        healthNote: healthNote ?? this.healthNote,
        isCustomEstimate: isCustomEstimate,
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
    final catalogRef = MasterSeedData.foodItems
        .map((f) => '${f.id} (${f.name})')
        .join(', ');
    final constraintsText = userConstraints.isEmpty
        ? 'tidak ada'
        : userConstraints.join(', ');

    if (_client.isConfigured &&
        (imageBytes != null ||
            (hintDescription != null && hintDescription.trim().isNotEmpty))) {
      final userContent = <dynamic>[
        {
          'type': 'text',
          'text':
              'Identifikasi SEMUA makanan atau minuman yang benar-benar terlihat pada foto/deskripsi ini — baik makanan sehat Indonesia MAUPUN makanan cepat saji / kurang sehat (misal: burger, cheeseburger, pizza, kentang goreng, ayam goreng tepung, gorengan, martabak, mie instan, seblak, donat, boba, es teh manis). '
                  'JANGAN pernah mengganti makanan cepat saji/tidak sehat dengan lauk sehat! '
                  'Jika cocok dengan salah satu ID katalog resmi ini, isi "food_item_id" dengan ID tersebut: [$catalogRef]. '
                  'Jika TIDAK ada di katalog (misal burger/pizza/boba/fast food), isi "food_item_id": null lalu isi nama bahasa Indonesia akurat serta estimasi gizi per 1 porsi URT. '
                  'Pantangan pengguna: $constraintsText. Jika makanan tinggi kalori/gula/lemak jenuh atau kurang cocok dengan pantangan, TETAP deteksi makanannya secara jujur dan isi "health_note" (maks 8 kata, bahasa Indonesia); jika seimbang isi null. '
                  'Balas JSON ketat: {"items":[{"food_item_id":"id_atau_null","name":"Nama Makanan","category":"carb|protein|veggie|fruit|snack|drink","urt_label":"1 buah","urt_weight_g":200,"urt_quantity":1.0,"calories_kcal":540,"protein_g":26,"carbs_g":42,"fat_g":29,"confidence":0.92,"health_note":"Tinggi kalori & lemak jenuh"}]}.'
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

      final visionMessages = <Map<String, dynamic>>[
        {
          'role': 'system',
          'content':
              'Kamu AI pemindai makanan & minuman yang jujur dan akurat. Deteksi apa pun yang terlihat di foto (sehat maupun fast food/kurang sehat). Balas HANYA JSON valid.',
        },
        {'role': 'user', 'content': userContent},
      ];

      // Primary fast multimodal Vision model (`gemini-2.5-flash`).
      var raw = await _client.completeChat(
        messages: visionMessages,
        modelOverride: _client.visionModel,
        expectJson: true,
        temperature: 0.2,
        maxTokens: 1600,
        timeout: const Duration(seconds: 25),
      );
      var parsed = _parseDetectedItems(raw, userConstraints);

      // Secondary multimodal fallback (`deepseek-v4.1-flash`) if Vision model returns empty.
      if (parsed.isEmpty && _client.visionModel != _client.model) {
        raw = await _client.completeChat(
          messages: visionMessages,
          modelOverride: _client.model,
          expectJson: true,
          temperature: 0.2,
          maxTokens: 2048,
          timeout: const Duration(seconds: 25),
        );
        parsed = _parseDetectedItems(raw, userConstraints);
      }

      if (parsed.isNotEmpty) {
        return ScanFoodResult(items: parsed, usedFallback: false);
      }
    }

    // Graceful deterministic local fallback when offline / no API key / quick demo.
    return ScanFoodResult(
      items: _fallbackScanItems(userConstraints, hintDescription),
      usedFallback: true,
      note: imageBytes != null
          ? 'Koneksi pemindai AI sedang terganggu. Menampilkan contoh lokal — sesuaikan atau tambah lewat "+ Item".'
          : 'Estimasi cepat lokal aktif. Sesuaikan takaran sebelum menyimpan.',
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

    for (var i = 0; i < rawList.length; i++) {
      final entry = rawList[i];
      if (entry is! Map) continue;

      final rawId = entry['food_item_id']?.toString().trim();
      final qty =
          ((entry['urt_quantity'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 5.0);
      final conf =
          ((entry['confidence'] as num?)?.toDouble() ?? 0.88).clamp(0.5, 0.99);
      final rawNote = entry['health_note']?.toString().trim();
      final parsedNote = (rawNote != null &&
              rawNote.isNotEmpty &&
              rawNote.toLowerCase() != 'null')
          ? rawNote
          : null;

      // 1) Matched authoritative TKPI catalog food item.
      if (rawId != null &&
          rawId.isNotEmpty &&
          rawId.toLowerCase() != 'null' &&
          _catalog.containsKey(rawId)) {
        final food = _catalog[rawId]!;
        final note = parsedNote ??
            (!food.isSafeFor(userConstraints)
                ? 'Perhatian: kurang cocok dengan pantangan aktifmu'
                : null);
        result.add(
          DetectedFoodItem(
            food: food,
            urtQuantity: qty,
            confidence: conf,
            healthNote: note,
            isCustomEstimate: false,
          ),
        );
        continue;
      }

      // 2) Arbitrary detected food (e.g. Burger, Pizza, Kentang Goreng, Boba, Martabak).
      final name = entry['name']?.toString().trim() ?? '';
      final calories = (entry['calories_kcal'] as num?)?.toDouble() ?? 0;
      if (name.isEmpty || calories <= 0) continue;

      final proteinG =
          ((entry['protein_g'] as num?)?.toDouble() ?? 0).clamp(0.0, 150.0);
      final carbsG =
          ((entry['carbs_g'] as num?)?.toDouble() ?? 0).clamp(0.0, 300.0);
      final fatG =
          ((entry['fat_g'] as num?)?.toDouble() ?? 0).clamp(0.0, 180.0);
      final weightG =
          ((entry['urt_weight_g'] as num?)?.toDouble() ?? 150).clamp(10.0, 1000.0);
      final rawUrt = entry['urt_label']?.toString().trim();
      final urtLabel = (rawUrt != null && rawUrt.isNotEmpty) ? rawUrt : '1 porsi';
      final category = _parseCategory(entry['category']?.toString());

      final customFood = FoodItem(
        id: 'scan_${_slug(name)}_$i',
        name: name,
        category: category,
        urtLabel: urtLabel,
        urtWeightG: weightG,
        caloriesKcal: calories.clamp(5.0, 2500.0),
        proteinG: proteinG,
        carbsG: carbsG,
        fatG: fatG,
        estimatedPriceIdr: 20000,
      );

      result.add(
        DetectedFoodItem(
          food: customFood,
          urtQuantity: qty,
          confidence: conf,
          healthNote: parsedNote,
          isCustomEstimate: true,
        ),
      );
    }
    return result;
  }

  FoodCategory _parseCategory(String? raw) => switch (raw?.toLowerCase().trim()) {
        'staple' || 'carb' => FoodCategory.staple,
        'protein' => FoodCategory.protein,
        'vegetable' || 'veggie' => FoodCategory.vegetable,
        'fruit' => FoodCategory.fruit,
        'drink' => FoodCategory.drink,
        'condiment' => FoodCategory.condiment,
        _ => FoodCategory.snack,
      };

  String _slug(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'item' : cleaned;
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
        maxTokens: 2048,
        timeout: const Duration(seconds: 25),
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

    final safeCatalog = MasterSeedData.foodItems
        .where((f) => f.isSafeFor(profile.healthConstraints))
        .toList();
    final safeSuggestions = safeCatalog
        .where(
          (f) =>
              f.category == FoodCategory.protein ||
              f.category == FoodCategory.snack ||
              f.category == FoodCategory.vegetable,
        )
        .take(18)
        .map(
          (f) =>
              '${f.id}: ${f.name} (${f.caloriesKcal.round()}kkal, P${f.proteinG.round()}g, Rp${(f.estimatedPriceIdr / 1000).round()}rb)',
        )
        .join('; ');

    // Keep only the latest 8 real turns, excluding the static welcome bubble
    // and preventing accidental duplicate trailing user message.
    final cleanedHistory = history
        .where((m) => m.id != 'welcome_0' && m.content.trim().isNotEmpty)
        .toList();
    if (cleanedHistory.isNotEmpty &&
        cleanedHistory.last.sender == ChatSender.user &&
        cleanedHistory.last.content.trim() == userMessage.trim()) {
      cleanedHistory.removeLast();
    }
    final recentHistory = cleanedHistory.length > 8
        ? cleanedHistory.sublist(cleanedHistory.length - 8)
        : cleanedHistory;

    if (_client.isConfigured) {
      final constraintsText = profile.healthConstraints.isEmpty
          ? 'tidak ada'
          : profile.healthConstraints.join(', ');
      final msgs = <Map<String, dynamic>>[
        {
          'role': 'system',
          'content':
              'Kamu adalah Koki Kapi, asisten gizi ramah dan cerdas di aplikasi CapyMeal. '
                  'Aturan penting:\n'
                  '1. Jawab langsung, hangat, dan NYAMBUNG dengan percakapan sebelumnya dalam bahasa Indonesia natural (maks 3-4 kalimat, tanpa markdown tebal/bullet berlebihan).\n'
                  '2. JANGAN pakai jargon teknis (jangan sebut SAW, BMR, TDEE, Hard Filter, JSON, atau kode ID di kalimat jawaban).\n'
                  '3. Konteks pengguna saat ini: Pola "$activePatternName", sisa kuota $remKcal kkal, sisa protein ${remProtein}g, pantangan: $constraintsText.\n'
                  '4. Hormati pengecualian pengguna! Jika pengguna bilang "selain dada ayam" atau menolak bahan tertentu, JANGAN sarankan bahan itu lagi.\n'
                  '5. Hanya JIKA kamu menyarankan 1 lauk/menu spesifik yang ada di daftar katalog berikut, tulis tepat 1 baris di paling akhir: [CATAT:id_katalog] (contoh: [CATAT:ikan_kembung_bakar]). Jika hanya menyapa ("halo", dll.) atau menjawab umum, JANGAN tulis tag [CATAT:...].\n'
                  'Katalog aman: $safeSuggestions',
        },
        ...recentHistory.map(
          (m) => {
            'role': m.sender == ChatSender.user ? 'user' : 'assistant',
            'content': m.content,
          },
        ),
        {'role': 'user', 'content': userMessage},
      ];

      final raw = await _client.completeChat(
        messages: msgs,
        expectJson: false,
        temperature: 0.55,
        maxTokens: 2048,
        timeout: const Duration(seconds: 25),
      );

      final parsedReply = _parseKapiProseOrJson(
        raw: raw,
        userConstraints: profile.healthConstraints,
      );
      if (parsedReply != null) {
        return KapiChatReply(
          text: parsedReply.$1,
          inlineAction: parsedReply.$2,
          contextSnapshot: snapshot,
          usedFallback: false,
        );
      }
    }

    // Context-aware offline fallback (only when no API key or connection fails).
    return _buildOfflineChatFallback(
      profile: profile,
      activePatternName: activePatternName,
      remKcal: remKcal,
      remProtein: remProtein,
      recentHistory: recentHistory,
      userMessage: userMessage,
      snapshot: snapshot,
      safeCatalog: safeCatalog,
    );
  }

  (String, ChatInlineAction?)? _parseKapiProseOrJson({
    required String? raw,
    required List<String> userConstraints,
  }) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();

    // Compatibility if an upstream provider/mock returns JSON.
    if (trimmed.startsWith('{')) {
      final map = _extractJsonMap(trimmed);
      final replyText = map?['reply']?.toString().trim();
      if (replyText != null && replyText.isNotEmpty) {
        final suggestedId = map?['suggested_food_id']?.toString().trim();
        final qty =
            ((map?['suggested_qty'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0);
        return (
          replyText,
          _actionForCatalogId(suggestedId, qty, userConstraints),
        );
      }
    }

    // Natural prose with optional trailing `[CATAT:food_item_id]` tag.
    final tagRegex = RegExp(r'\[CATAT\s*:\s*([a-zA-Z0-9_]+)\s*\]', caseSensitive: false);
    final match = tagRegex.firstMatch(trimmed);
    final foodId = match?.group(1)?.trim();
    final cleanText = trimmed
        .replaceAll(tagRegex, '')
        .replaceAll('**', '')
        .trim();
    if (cleanText.isEmpty) return null;

    return (cleanText, _actionForCatalogId(foodId, 1.0, userConstraints));
  }

  ChatInlineAction? _actionForCatalogId(
    String? foodId,
    double qty,
    List<String> userConstraints,
  ) {
    if (foodId == null || foodId.isEmpty || !_catalog.containsKey(foodId)) {
      return null;
    }
    final food = _catalog[foodId]!;
    if (!food.isSafeFor(userConstraints)) return null;
    return ChatInlineAction(
      title: qty == 1.0 ? food.name : '${qty.toStringAsFixed(0)}× ${food.name}',
      caloriesKcal: (food.caloriesKcal * qty).round(),
      proteinG: (food.proteinG * qty).round(),
      carbsG: (food.carbsG * qty).round(),
      fatG: (food.fatG * qty).round(),
      foodItemId: food.id,
    );
  }

  KapiChatReply _buildOfflineChatFallback({
    required UserProfile profile,
    required String activePatternName,
    required int remKcal,
    required int remProtein,
    required List<ChatMessage> recentHistory,
    required String userMessage,
    required Map<String, dynamic> snapshot,
    required List<FoodItem> safeCatalog,
  }) {
    final lowerMsg = userMessage.toLowerCase().trim();

    // Natural greeting response without spamming a food card.
    if (RegExp(r'^(halo|hai|hi|hey|pagi|siang|sore|malam|p|tes)\b')
            .hasMatch(lowerMsg) &&
        lowerMsg.split(RegExp(r'\s+')).length <= 4) {
      return KapiChatReply(
        text:
            'Halo! Aku Koki Kapi. Sisa kuotamu hari ini $remKcal kkal dan butuh sekitar ${remProtein}g protein lagi. Mau cari ide lauk hemat atau tanya soal menu tertentu?',
        contextSnapshot: snapshot,
        usedFallback: true,
      );
    }

    // Respect user exclusions ("selain dada ayam", "jangan telur", etc.) and avoid
    // repeating foods already recommended in the previous assistant turn.
    final excludedTerms = <String>{};
    final selainMatch =
        RegExp(r'(?:selain|jangan|bukan|tanpa)\s+([a-z\s]+)').firstMatch(lowerMsg);
    if (selainMatch != null) {
      for (final word in selainMatch.group(1)!.trim().split(RegExp(r'\s+'))) {
        if (word.length >= 3) excludedTerms.add(word);
      }
    }
    for (final prev in recentHistory.reversed.take(2)) {
      if (prev.sender == ChatSender.assistant && prev.inlineAction != null) {
        excludedTerms.add(prev.inlineAction!.title.toLowerCase());
      }
    }

    bool notExcluded(FoodItem f) {
      final nameLower = f.name.toLowerCase();
      for (final term in excludedTerms) {
        if (nameLower.contains(term) || term.contains(nameLower)) return false;
      }
      return true;
    }

    final proteinPool = safeCatalog
        .where((f) => f.category == FoodCategory.protein && notExcluded(f))
        .toList();
    final safeFood = proteinPool.firstWhere(
      (f) => f.estimatedPriceIdr <= 15000,
      orElse: () => proteinPool.isNotEmpty
          ? proteinPool.first
          : (safeCatalog.isNotEmpty
              ? safeCatalog.first
              : MasterSeedData.foodItems.first),
    );

    final isGerd = profile.healthConstraints.contains('gerd');
    final reply = lowerMsg.contains('goreng') && isGerd
        ? 'Boleh sesekali, tapi minyak berlebih kurang nyaman untuk lambungmu. Sisa kuotamu $remKcal kkal — lebih pas pilih ${safeFood.name} yang lebih ringan dan tetap tinggi protein.'
        : 'Untuk pola $activePatternName dengan sisa $remKcal kkal (${remProtein}g protein lagi), kamu bisa coba ${safeFood.name} (${safeFood.urtLabel}) sebagai alternatif yang pas dan hemat.';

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
