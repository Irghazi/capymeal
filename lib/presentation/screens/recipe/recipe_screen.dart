import 'package:material_ui/material_ui.dart';

import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../../data/seed/master_seed_data.dart';
import '../../../data/services/capymeal_ai_service.dart';
import '../../../data/services/open_dataset_service.dart';
import '../../../domain/domain.dart';
import '../../state/capymeal_session_controller.dart';
import '../../state/daily_tracker_controller.dart';
import '../../widgets/clay_components.dart';
import '../../widgets/clay_modal.dart';

/// Screen `07_Resep` — Constraint-Driven AI Recipe Guide (Anti-Hallucination DB Totals) & Tukar Hemat.
class RecipeScreen extends StatefulWidget {
  final CapyMealSessionController sessionController;
  final DailyTrackerController trackerController;
  final CapyMealAiService aiService;
  final SoundHapticService? soundService;

  const RecipeScreen({
    super.key,
    required this.sessionController,
    required this.trackerController,
    required this.aiService,
    this.soundService,
  });

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final RecipeNutritionCalculator _calc = const RecipeNutritionCalculator();
  final List<String> _fridgeIds = ['telur_rebus', 'tempe_kukus', 'sayur_bayam'];
  final List<Recipe> _savedRecipes = [];

  int _maxPrepMin = 15;
  Recipe? _activeRecipe;
  bool _generating = false;
  bool _showSteps = false;
  String? _feedback;

  Map<String, FoodItem> get _catalog => OpenDatasetService.instance.foodCatalog;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void initState() {
    super.initState();
    _initDefaultRecipe();
  }

  void _initDefaultRecipe() {
    final constraints = widget.sessionController.profile?.healthConstraints ??
        const <String>[];
    for (final curated in MasterSeedData.curatedRecipes) {
      final check = _calc.calculateFromIngredients(
        ingredients: curated.ingredients,
        foodCatalog: _catalog,
        userConstraints: constraints,
      );
      if (check.isSafe) {
        _activeRecipe = curated;
        return;
      }
    }
    _activeRecipe = MasterSeedData.curatedRecipes.first;
  }

  Future<void> _generateRecipe() async {
    final profile = widget.sessionController.profile;
    final summary = widget.trackerController.summary;
    if (profile == null || summary == null || _generating) return;

    setState(() {
      _generating = true;
      _feedback = null;
    });
    try {
      final recipe = await widget.aiService.generateConstraintRecipe(
        profile: profile,
        summary: summary,
        fridgeFoodIds: _fridgeIds,
        maxPrepMin: _maxPrepMin,
        equipment: profile.cookingEquipment,
      );
      if (!mounted) return;
      setState(() {
        _activeRecipe = recipe;
        _showSteps = true;
      });
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _openAddIngredientModal() async {
    final constraints = widget.sessionController.profile?.healthConstraints ??
        const <String>[];
    final available = OpenDatasetService.instance.allFoods
        .where((f) => f.isSafeFor(constraints) && !_fridgeIds.contains(f.id))
        .take(18)
        .toList();

    await ClayModal.show<void>(
      context,
      title: 'Tambah Bahan Kulkas',
      soundService: _sfx,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: available
            .map(
              (f) => ClayChip(
                label: f.name,
                selected: false,
                soundService: _sfx,
                onTap: () {
                  setState(() => _fridgeIds.add(f.id));
                  Navigator.of(context).pop();
                },
              ),
            )
            .toList(),
      ),
    );
  }

  Future<void> _openSwapIngredientModal(Recipe recipe) async {
    final constraints = widget.sessionController.profile?.healthConstraints ??
        const <String>[];
    final swappable = <(int, FoodItem, List<SafeSubstituteOption>)>[];

    for (var i = 0; i < recipe.ingredients.length; i++) {
      final food = _catalog[recipe.ingredients[i].foodItemId];
      if (food == null) continue;
      final opts = _calc.findSafeSubstitutes(
        source: food,
        foodCatalog: _catalog,
        userConstraints: constraints,
      );
      if (opts.isNotEmpty) swappable.add((i, food, opts));
    }

    await ClayModal.show<void>(
      context,
      title: 'Ganti Bahan Setara',
      soundService: _sfx,
      child: swappable.isEmpty
          ? const Text(
              'Semua bahan resep ini sudah optimal & aman untuk pantanganmu.',
              style: TextStyle(fontSize: 13, color: CapyColors.textMuted),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in swappable) ...[
                  Text(
                    'Ganti ${entry.$2.name}:',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: CapyColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final opt in entry.$3) ...[
                    ClayCard(
                      padding: const EdgeInsets.all(12),
                      borderRadius: CapyRadii.input,
                      soundService: _sfx,
                      onTap: () {
                        _applyIngredientSwap(recipe, entry.$1, opt);
                        Navigator.of(context).pop();
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt.food.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: CapyColors.primaryForest,
                                  ),
                                ),
                                Text(
                                  opt.reason,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: CapyColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            opt.priceDeltaIdr <= 0
                                ? 'Hemat Rp${(opt.priceDeltaIdr.abs() / 1000).round()}rb'
                                : '+Rp${(opt.priceDeltaIdr / 1000).round()}rb',
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.accentMoss,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 6),
                ],
              ],
            ),
    );
  }

  void _applyIngredientSwap(
    Recipe recipe,
    int ingredientIndex,
    SafeSubstituteOption option,
  ) {
    final constraints = widget.sessionController.profile?.healthConstraints ??
        const <String>[];
    final nextIngs = List<RecipeIngredient>.from(recipe.ingredients);
    nextIngs[ingredientIndex] = RecipeIngredient(
      foodItemId: option.food.id,
      quantityG: (option.food.urtWeightG * option.equivalenceRatio).roundToDouble(),
      urtDisplay: option.food.urtLabel,
    );
    // Recalculate 100% deterministically from DB!
    final totals = _calc.calculateFromIngredients(
      ingredients: nextIngs,
      foodCatalog: _catalog,
      userConstraints: constraints,
    );

    setState(() {
      _activeRecipe = Recipe(
        id: recipe.id,
        uid: recipe.uid,
        title: recipe.title,
        prepTimeMin: recipe.prepTimeMin,
        requiredEquipment: recipe.requiredEquipment,
        servings: recipe.servings,
        totalCalories: totals.totalCalories,
        totalProteinG: totals.totalProteinG,
        totalCarbsG: totals.totalCarbsG,
        totalFatG: totals.totalFatG,
        estimatedCostIdr: totals.estimatedCostIdr,
        ingredients: nextIngs,
        steps: recipe.steps,
        sourceType: recipe.sourceType,
        createdAt: recipe.createdAt,
      );
      _feedback = 'Bahan diganti ke ${option.food.name}, gizi dihitung ulang.';
    });
  }

  Future<void> _logRecipe(Recipe recipe) async {
    final profile = widget.sessionController.profile;
    if (profile == null) return;

    // Synthesize a temporary FoodItem from deterministic recipe totals for 1-tap log.
    final composite = FoodItem(
      id: recipe.id,
      name: recipe.title,
      category: FoodCategory.protein,
      urtLabel: '${recipe.servings} porsi',
      urtWeightG: recipe.ingredients.fold(0.0, (s, i) => s + i.quantityG),
      caloriesKcal: recipe.totalCalories,
      proteinG: recipe.totalProteinG,
      carbsG: recipe.totalCarbsG,
      fatG: recipe.totalFatG,
      estimatedPriceIdr: recipe.estimatedCostIdr,
    );

    final hitGoal = await widget.trackerController.logFoodItem(
      profile: profile,
      food: composite,
      urtQuantity: 1.0,
      mealSlot: _slotForNow(),
      sourceType: FoodLogSource.aiRecipe,
    );
    if (hitGoal) await _sfx.playSuccess();
    if (!_savedRecipes.any((r) => r.id == recipe.id)) {
      _savedRecipes.insert(0, recipe);
    }
    if (!mounted) return;
    setState(() {
      _feedback = '"${recipe.title}" dicatat ke log hari ini.';
    });
  }

  (FoodItem, SafeSubstituteOption)? _findBestBudgetSwap(
    List<String> constraints,
  ) {
    for (final food in MasterSeedData.foodItems) {
      if (!food.isSafeFor(constraints)) continue;
      final swaps = _calc.findSafeSubstitutes(
        source: food,
        foodCatalog: _catalog,
        userConstraints: constraints,
      );
      for (final s in swaps) {
        if (s.priceDeltaIdr < 0) return (food, s);
      }
    }
    return null;
  }

  MealSlot _slotForNow() {
    final h = DateTime.now().hour;
    if (h < 11) return MealSlot.breakfast;
    if (h < 16) return MealSlot.lunch;
    if (h < 21) return MealSlot.dinner;
    return MealSlot.snack;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.sessionController,
        widget.trackerController,
      ]),
      builder: (context, _) {
        final profile = widget.sessionController.profile;
        final summary = widget.trackerController.summary;
        final recipe = _activeRecipe;
        if (profile == null || recipe == null) return const SizedBox.shrink();

        final remKcal = summary?.remainingCalories ?? profile.targetCalories;
        final remProtein = ((summary?.targetProteinG ?? profile.targetProteinG) -
                (summary?.consumedProteinG ?? 0))
            .round()
            .clamp(0, 200);
        final equipLabel = switch (profile.cookingEquipment) {
          CookingEquipment.none => 'Praktis',
          CookingEquipment.riceCooker => 'Rice Cooker',
          CookingEquipment.stove => 'Teflon',
          CookingEquipment.full => 'Lengkap',
        };
        final budgetSwap = _findBestBudgetSwap(profile.healthConstraints);

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
            children: [
              // Header
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Resep',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  ClayChip(
                    label: 'Tersimpan (${_savedRecipes.length})',
                    selected: false,
                    soundService: _sfx,
                    onTap: () => ClayModal.show<void>(
                      context,
                      title: 'Resep Tersimpan',
                      soundService: _sfx,
                      child: _savedRecipes.isEmpty
                          ? const Text(
                              'Belum ada resep tersimpan. Catat masakan untuk menyimpannya di sini.',
                              style: TextStyle(color: CapyColors.textMuted),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: _savedRecipes
                                  .map(
                                    (r) => Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: ClayCard(
                                        padding: const EdgeInsets.all(12),
                                        borderRadius: CapyRadii.input,
                                        soundService: _sfx,
                                        onTap: () {
                                          setState(() => _activeRecipe = r);
                                          Navigator.of(context).pop();
                                        },
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                r.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '${r.totalCalories.round()} kkal',
                                              style: CapyMealTheme.tabular(
                                                const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Row 1: Sisa Kuota + Filter Cepat
              Row(
                children: [
                  Expanded(
                    child: ClayCard(
                      variant: ClaySurfaceVariant.sageTint,
                      padding: const EdgeInsets.all(13),
                      borderRadius: CapyRadii.tile,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sisa Kuota',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CapyColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$remKcal kkal • ${remProtein}g P',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClayCard(
                      padding: const EdgeInsets.all(13),
                      borderRadius: CapyRadii.tile,
                      soundService: _sfx,
                      onTap: () => setState(() {
                        _maxPrepMin =
                            _maxPrepMin == 15 ? 25 : (_maxPrepMin == 25 ? 35 : 15);
                      }),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Filter Cepat',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CapyColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '≤${_maxPrepMin}m • $equipLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Row 2: Bahan Isi Kulkas Chips + Racik AI button
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in _fridgeIds)
                    ClayChip(
                      label: '${(_catalog[id]?.name ?? id).split(' ').first} ×',
                      selected: true,
                      soundService: _sfx,
                      onTap: () => setState(() => _fridgeIds.remove(id)),
                    ),
                  ClayChip(
                    label: '+ Bahan',
                    selected: false,
                    soundService: _sfx,
                    onTap: _openAddIngredientModal,
                  ),
                  ClayChip(
                    label: _generating ? 'Meracik...' : 'Racik Resep',
                    selected: false,
                    soundService: _sfx,
                    onTap: _generateRecipe,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Row 3: Main Recipe Card (100% deterministic DB nutrition)
              ClayCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${recipe.prepTimeMin} menit • ~Rp${(recipe.estimatedCostIdr / 1000).round()}rb',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: CapyColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          profile.healthConstraints.isEmpty
                              ? 'Gizi Terukur'
                              : 'Aman ${CapyMealSessionController.constraintLabel(profile.healthConstraints.first)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.accentMoss,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      recipe.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _RecipeMacroPill(
                            value: '${recipe.totalCalories.round()}',
                            label: 'kkal',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _RecipeMacroPill(
                            value: '${recipe.totalProteinG.round()}g',
                            label: 'Protein',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _RecipeMacroPill(
                            value: '${recipe.totalCarbsG.round()}g',
                            label: 'Karbo',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      recipe.ingredients
                          .map(
                            (i) =>
                                '${i.urtDisplay} ${_catalog[i.foodItemId]?.name.toLowerCase() ?? i.foodItemId}',
                          )
                          .join(' • '),
                      style: const TextStyle(
                        fontSize: 12,
                        color: CapyColors.textMuted,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        _sfx.playClick();
                        setState(() => _showSteps = !_showSteps);
                      },
                      child: Text(
                        _showSteps
                            ? 'Sembunyikan langkah masak'
                            : 'Lihat ${recipe.steps.length} langkah masak ›',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CapyColors.accentMoss,
                        ),
                      ),
                    ),
                    if (_showSteps) ...[
                      const SizedBox(height: 8),
                      for (var i = 0; i < recipe.steps.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${i + 1}. ${recipe.steps[i]}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: CapyColors.primaryForest,
                              height: 1.35,
                            ),
                          ),
                        ),
                    ],
                    if (_feedback != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _feedback!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CapyColors.accentMoss,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ClayButton(
                            label: 'Ganti Bahan',
                            variant: ClayButtonVariant.secondary,
                            soundService: _sfx,
                            onPressed: () => _openSwapIngredientModal(recipe),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClayButton(
                            label: 'Catat Masakan',
                            soundService: _sfx,
                            onPressed: () => _logRecipe(recipe),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (budgetSwap != null) ...[
                const SizedBox(height: 12),
                ClayCard(
                  variant: ClaySurfaceVariant.oat,
                  padding: const EdgeInsets.all(14),
                  borderRadius: CapyRadii.tile,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tukar Hemat • Hemat Rp${(budgetSwap.$2.priceDeltaIdr.abs() / 1000).round()}rb',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.accentMoss,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${budgetSwap.$1.name} → ${budgetSwap.$2.food.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ClayChip(
                        label: 'Tukar',
                        selected: true,
                        soundService: _sfx,
                        onTap: () {
                          setState(() {
                            if (!_fridgeIds.contains(budgetSwap.$2.food.id)) {
                              _fridgeIds.add(budgetSwap.$2.food.id);
                            }
                            _feedback =
                                '${budgetSwap.$2.food.name} ditambahkan ke bahan kulkas.';
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RecipeMacroPill extends StatelessWidget {
  final String value;
  final String label;

  const _RecipeMacroPill({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: CapyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(CapyRadii.input),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: CapyMealTheme.tabular(
              const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: CapyColors.primaryForest,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: CapyColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
