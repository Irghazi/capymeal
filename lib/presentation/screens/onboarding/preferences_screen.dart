import 'package:material_ui/material_ui.dart';

import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../../data/seed/master_seed_data.dart';
import '../../../domain/domain.dart';
import '../../state/capymeal_session_controller.dart';
import '../../widgets/clay_components.dart';

/// Screen `03_Preferensi` — 4-Step Bento Onboarding with Medical Guardrails.
class PreferencesScreen extends StatefulWidget {
  final CapyMealSessionController controller;
  final VoidCallback onCompleted;
  final VoidCallback? onExit;
  final int initialStep;
  final SoundHapticService? soundService;

  const PreferencesScreen({
    super.key,
    required this.controller,
    required this.onCompleted,
    this.onExit,
    this.initialStep = 0,
    this.soundService,
  });

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late int _step;
  bool _submitting = false;

  // Step 1 — Biometrics & Activity
  Gender _gender = Gender.male;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _targetWeightCtrl;
  ActivityLevel _activity = ActivityLevel.moderate;
  double _weeklyLossPace = 0.5;
  String? _step1Error;

  // Step 2 — Goal & Constraints
  GoalType _goal = GoalType.loseWeight;
  final Set<String> _constraints = {'halal'};

  // Step 3 — Lifestyle & Budget
  int _dailyBudgetIdr = 35000;
  EatingStyle _eatingStyle = EatingStyle.mixed;
  CookingEquipment _equipment = CookingEquipment.stove;

  // Step 4 — 2x2 Bento Priority Sliders (1..5)
  double _budgetPriority = 4; // C3
  double _caloriePriority = 5; // C1
  double _localPriority = 4; // C4
  double _flexPriority = 3; // C5

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep.clamp(0, 3);
    final existing = widget.controller.profile;
    final age = existing != null ? existing.ageAt(DateTime.now()) : 22;
    _gender = existing?.gender ?? Gender.male;
    _ageCtrl = TextEditingController(text: '$age');
    _heightCtrl = TextEditingController(
      text: (existing?.heightCm ?? 170).round().toString(),
    );
    _weightCtrl = TextEditingController(
      text: (existing?.currentWeightKg ?? 68).toStringAsFixed(0),
    );
    _targetWeightCtrl = TextEditingController(
      text: (existing?.targetWeightKg ?? 63).toStringAsFixed(0),
    );
    _activity = existing?.activityLevel ?? ActivityLevel.moderate;
    _goal = existing?.goalType ?? GoalType.loseWeight;
    _dailyBudgetIdr = existing?.dailyBudgetIdr ?? 35000;
    _eatingStyle = existing?.eatingStyle ?? EatingStyle.mixed;
    _equipment = existing?.cookingEquipment ?? CookingEquipment.stove;
    if (existing != null) {
      _constraints
        ..clear()
        ..addAll(existing.healthConstraints);
    }
  }

  @override
  void dispose() {
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _targetWeightCtrl.dispose();
    super.dispose();
  }

  double _parseOrDefault(String text, double fallback, double min, double max) {
    final parsed = double.tryParse(text.replaceAll(',', '.').trim());
    if (parsed == null) return fallback;
    return parsed.clamp(min, max);
  }

  DateTime _birthDateFromAge() {
    final age = _parseOrDefault(_ageCtrl.text, 22, 13, 90).round();
    final now = DateTime.now();
    return DateTime(now.year - age, now.month, now.day);
  }

  NutritionTargetResult _computeLiveNutrition() {
    final height = _parseOrDefault(_heightCtrl.text, 170, 120, 230);
    final weight = _parseOrDefault(_weightCtrl.text, 68, 30, 220);
    final targetWeight = _parseOrDefault(_targetWeightCtrl.text, 63, 30, 220);
    return widget.controller.previewNutritionTargets(
      gender: _gender,
      birthDate: _birthDateFromAge(),
      heightCm: height,
      currentWeightKg: weight,
      targetWeightKg: targetWeight,
      activityLevel: _activity,
      goalType: _goal,
      requestedWeeklyLossKg:
          _goal == GoalType.loseWeight ? _weeklyLossPace : null,
    );
  }

  /// Presents medical guardrail copy without exposing raw technical jargon.
  String? _humanGuardrailText(NutritionTargetResult result) {
    if (!result.hitSafetyFloor && result.safetyWarning == null) return null;
    if (_goal == GoalType.loseWeight &&
        _weeklyLossPace > NutritionCalculator.maxSafeWeeklyLossKg) {
      return 'Target turun ${_weeklyLossPace.toStringAsFixed(1)} kg/minggu terlalu cepat. '
          'CapyMeal menyesuaikannya ke batas aman maksimal 1.0 kg/minggu.';
    }
    if (result.hitSafetyFloor) {
      return 'Target kalori dijaga minimal ${_formatNumber(result.targetCalories)} kkal '
          'sesuai kebutuhan dasar tubuh agar tetap aman.';
    }
    return result.safetyWarning;
  }

  bool _validateStep1() {
    final age = double.tryParse(_ageCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final target = double.tryParse(_targetWeightCtrl.text.trim());

    if (age == null || age < 13 || age > 90) {
      setState(() => _step1Error = 'Usia harus di antara 13 sampai 90 tahun.');
      return false;
    }
    if (height == null || height < 120 || height > 230) {
      setState(() => _step1Error = 'Tinggi badan harus 120–230 cm.');
      return false;
    }
    if (weight == null || weight < 30 || weight > 220) {
      setState(() => _step1Error = 'Berat saat ini harus 30–220 kg.');
      return false;
    }
    if (target == null || target < 30 || target > 220) {
      setState(() => _step1Error = 'Berat target harus 30–220 kg.');
      return false;
    }
    setState(() => _step1Error = null);
    return true;
  }

  void _handleBack() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      widget.onExit?.call();
    }
  }

  void _handleNext() {
    if (_step == 0 && !_validateStep1()) return;
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _submit(useDefaultWeights: false);
    }
  }

  Future<void> _submit({required bool useDefaultWeights}) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final hasMedical = _constraints.contains('gerd') ||
          _constraints.contains('diabetes') ||
          _constraints.contains('hypertension');

      final ratings = useDefaultWeights
          ? <String, double>{
              'C1': 3.0,
              'C2': 3.0,
              'C3': 3.0,
              'C4': 3.0,
              'C5': 3.0,
              'C6': hasMedical ? 4.0 : 3.0,
            }
          : <String, double>{
              'C1': _caloriePriority,
              'C2': ((_caloriePriority + 3.0) / 2).clamp(1.0, 5.0),
              'C3': _budgetPriority,
              'C4': _localPriority,
              'C5': _flexPriority,
              'C6': hasMedical ? 4.5 : 3.0,
            };

      await widget.controller.completeOnboarding(
        OnboardingSubmission(
          gender: _gender,
          birthDate: _birthDateFromAge(),
          heightCm: _parseOrDefault(_heightCtrl.text, 170, 120, 230),
          currentWeightKg: _parseOrDefault(_weightCtrl.text, 68, 30, 220),
          targetWeightKg: _parseOrDefault(_targetWeightCtrl.text, 63, 30, 220),
          activityLevel: _activity,
          goalType: _goal,
          dailyBudgetIdr: _dailyBudgetIdr,
          eatingStyle: _eatingStyle,
          cookingEquipment: _equipment,
          healthConstraints: _constraints.toList(),
          priorityRatings: ratings,
          requestedWeeklyLossKg:
              _goal == GoalType.loseWeight ? _weeklyLossPace : null,
        ),
      );
      if (mounted) widget.onCompleted();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nutrition = _computeLiveNutrition();
    final guardrail = _humanGuardrailText(nutrition);

    return Scaffold(
      backgroundColor: CapyColors.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Semantics(
                    button: true,
                    label: 'Kembali',
                    child: ClayPressable(
                      soundService: _sfx,
                      pressedScale: 0.9,
                      pressedTranslateY: 2.0,
                      onTap: _handleBack,
                      builder: (_, pressed) => Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: pressed
                              ? CapyColors.borderHairline
                              : CapyColors.surfaceRaised,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xCCFFFFFF)),
                        ),
                        child: const Icon(
                          Icons.chevron_left_rounded,
                          color: CapyColors.primaryForest,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    '${_step + 1} / 4',
                    style: CapyMealTheme.tabular(
                      const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: CapyColors.textMuted,
                      ),
                    ),
                  ),
                  ClayPressable(
                    soundService: _sfx,
                    pressedScale: 0.92,
                    pressedTranslateY: 1.5,
                    onTap: _submitting
                        ? null
                        : () => _submit(useDefaultWeights: true),
                    builder: (_, _) => const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      child: Text(
                        'Lewati',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: CapyColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    Expanded(
                      child: AnimatedContainer(
                        duration: CapyMotion.resolve(context, CapyMotion.fast),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _step
                              ? CapyColors.primaryForest
                              : CapyColors.borderHairline,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    if (i < 3) const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: AnimatedSwitcher(
                  duration: CapyMotion.resolve(context, CapyMotion.nav),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_step) {
                      0 => _buildStep1Biometrics(guardrail),
                      1 => _buildStep2GoalAndConstraints(),
                      2 => _buildStep3Lifestyle(),
                      _ => _buildStep4Priorities(nutrition, guardrail),
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: ClayButton(
                label: _step == 3 ? 'Temukan Polaku' : 'Lanjut',
                isLoading: _submitting,
                soundService: _sfx,
                onPressed: _handleNext,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1Biometrics(String? guardrail) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Profil Tubuhmu',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: CapyColors.primaryForest,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _SelectableBentoTile(
                title: 'Laki-laki',
                icon: Icons.male_rounded,
                selected: _gender == Gender.male,
                soundService: _sfx,
                onTap: () => setState(() => _gender = Gender.male),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SelectableBentoTile(
                title: 'Perempuan',
                icon: Icons.female_rounded,
                selected: _gender == Gender.female,
                soundService: _sfx,
                onTap: () => setState(() => _gender = Gender.female),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClayCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: ClayInput(
                      label: 'Usia (tahun)',
                      controller: _ageCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() => _step1Error = null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClayInput(
                      label: 'Tinggi (cm)',
                      controller: _heightCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() => _step1Error = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClayInput(
                      label: 'Berat saat ini (kg)',
                      controller: _weightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() => _step1Error = null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClayInput(
                      label: 'Berat target (kg)',
                      controller: _targetWeightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() => _step1Error = null),
                    ),
                  ),
                ],
              ),
              if (_step1Error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _step1Error!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: CapyColors.alertText,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Aktivitas Harian',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const [
                    (ActivityLevel.sedentary, 'Santai'),
                    (ActivityLevel.light, 'Ringan'),
                    (ActivityLevel.moderate, 'Sedang'),
                    (ActivityLevel.active, 'Aktif'),
                  ])
                    ClayChip(
                      label: entry.$2,
                      selected: _activity == entry.$1,
                      soundService: _sfx,
                      onTap: () => setState(() => _activity = entry.$1),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Kecepatan Target Mingguan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pace in const [0.3, 0.5, 0.8, 1.2])
                    ClayChip(
                      label: '${pace.toStringAsFixed(1)} kg/mgg',
                      selected: _weeklyLossPace == pace,
                      soundService: _sfx,
                      onTap: () => setState(() => _weeklyLossPace = pace),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (guardrail != null) ...[
          const SizedBox(height: 12),
          _GuardrailBanner(message: guardrail),
        ],
      ],
    );
  }

  Widget _buildStep2GoalAndConstraints() {
    const goals = [
      (GoalType.loseWeight, 'Turun BB', Icons.trending_down_rounded),
      (GoalType.gainMuscle, 'Naik Otot', Icons.fitness_center_rounded),
      (GoalType.maintain, 'Jaga Berat', Icons.balance_rounded),
      (GoalType.medical, 'Kesehatan', Icons.favorite_outline_rounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tujuan & Pantangan',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: CapyColors.primaryForest,
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.05,
          children: goals
              .map(
                (g) => _SelectableBentoTile(
                  title: g.$2,
                  icon: g.$3,
                  selected: _goal == g.$1,
                  soundService: _sfx,
                  onTap: () => setState(() => _goal = g.$1),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        _buildConstraintsCard(),
      ],
    );
  }

  Widget _buildStep3Lifestyle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Gaya Hidup & Budget',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: CapyColors.primaryForest,
          ),
        ),
        const SizedBox(height: 14),
        ClayCard(
          variant: ClaySurfaceVariant.dark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Budget Makan Harian',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.onDarkMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Rp ${_formatNumber(_dailyBudgetIdr)} / hari',
                style: CapyMealTheme.tabular(
                  const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: CapyColors.bgCanvas,
                  ),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: CapyColors.bgCanvas,
                  inactiveTrackColor: CapyColors.accentMoss,
                  thumbColor: CapyColors.bgCanvas,
                ),
                child: Slider(
                  value: _dailyBudgetIdr.toDouble(),
                  min: 20000,
                  max: 100000,
                  divisions: 16,
                  onChanged: (v) {
                    final rounded = (v / 5000).round() * 5000;
                    if (rounded != _dailyBudgetIdr) {
                      _sfx.playSelectionTick();
                      setState(() => _dailyBudgetIdr = rounded);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kebiasaan Makan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const [
                    (EatingStyle.cook, 'Masak Sendiri'),
                    (EatingStyle.buy, 'Warteg / Beli'),
                    (EatingStyle.mixed, 'Campuran'),
                  ])
                    ClayChip(
                      label: entry.$2,
                      selected: _eatingStyle == entry.$1,
                      soundService: _sfx,
                      onTap: () => setState(() => _eatingStyle = entry.$1),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Alat Masak',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const [
                    (CookingEquipment.none, 'Tanpa Kompor'),
                    (CookingEquipment.riceCooker, 'Rice Cooker'),
                    (CookingEquipment.stove, 'Teflon / Kompor'),
                    (CookingEquipment.full, 'Lengkap'),
                  ])
                    ClayChip(
                      label: entry.$2,
                      selected: _equipment == entry.$1,
                      soundService: _sfx,
                      onTap: () => setState(() => _equipment = entry.$1),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep4Priorities(
    NutritionTargetResult nutrition,
    String? guardrail,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Preferensi Makan',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: CapyColors.primaryForest,
          ),
        ),
        const SizedBox(height: 14),
        _buildConstraintsCard(),
        const SizedBox(height: 16),
        const Text(
          'Prioritas Utama',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: CapyColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _PriorityBentoCard(
                label: 'Budget',
                value: _budgetPriority,
                dark: false,
                onChanged: (v) {
                  _sfx.playSelectionTick();
                  setState(() => _budgetPriority = v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PriorityBentoCard(
                label: 'Target Kalori',
                value: _caloriePriority,
                dark: true,
                onChanged: (v) {
                  _sfx.playSelectionTick();
                  setState(() => _caloriePriority = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _PriorityBentoCard(
                label: 'Bahan Lokal',
                value: _localPriority,
                dark: false,
                onChanged: (v) {
                  _sfx.playSelectionTick();
                  setState(() => _localPriority = v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PriorityBentoCard(
                label: 'Fleksibel',
                value: _flexPriority,
                dark: false,
                onChanged: (v) {
                  _sfx.playSelectionTick();
                  setState(() => _flexPriority = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClayCard(
          variant: ClaySurfaceVariant.oat,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Target Harian',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.textMuted,
                ),
              ),
              Flexible(
                child: Text(
                  '${_formatNumber(nutrition.targetCalories)} kkal • '
                  '${nutrition.targetProteinG}P ${nutrition.targetCarbsG}K ${nutrition.targetFatG}L',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: CapyMealTheme.tabular(
                    const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (guardrail != null) ...[
          const SizedBox(height: 10),
          _GuardrailBanner(message: guardrail),
        ],
      ],
    );
  }

  Widget _buildConstraintsCard() {
    return ClayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pantangan & Alergi',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: CapyColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: MasterSeedData.healthConstraints.map((c) {
              final selected = _constraints.contains(c.id);
              return ClayChip(
                label: c.name,
                selected: selected,
                soundService: _sfx,
                onTap: () {
                  setState(() {
                    if (selected) {
                      _constraints.remove(c.id);
                    } else {
                      _constraints.add(c.id);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _formatNumber(int number) {
    final s = number.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final remaining = s.length - i;
      if (i > 0 && remaining % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class _SelectableBentoTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final SoundHapticService soundService;

  const _SelectableBentoTile({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return ClayCard(
      variant: selected ? ClaySurfaceVariant.dark : ClaySurfaceVariant.light,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      borderRadius: CapyRadii.tile,
      soundService: soundService,
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: selected ? CapyColors.bgCanvas : CapyColors.accentMoss,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected
                    ? CapyColors.bgCanvas
                    : CapyColors.primaryForest,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorityBentoCard extends StatelessWidget {
  final String label;
  final double value;
  final bool dark;
  final ValueChanged<double> onChanged;

  const _PriorityBentoCard({
    required this.label,
    required this.value,
    required this.dark,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final fg = dark ? CapyColors.bgCanvas : CapyColors.primaryForest;
    final sub = dark ? CapyColors.onDarkMuted : CapyColors.textMuted;

    return ClayCard(
      variant: dark ? ClaySurfaceVariant.dark : ClaySurfaceVariant.light,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      borderRadius: CapyRadii.tile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sub,
                  ),
                ),
              ),
              Text(
                '${value.round()}/5',
                style: CapyMealTheme.tabular(
                  TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              activeTrackColor:
                  dark ? CapyColors.bgCanvas : CapyColors.primaryForest,
              inactiveTrackColor:
                  dark ? CapyColors.accentMoss : CapyColors.borderHairline,
              thumbColor: dark ? CapyColors.bgCanvas : CapyColors.primaryForest,
            ),
            child: Slider(
              value: value,
              min: 1,
              max: 5,
              divisions: 4,
              onChanged: (next) {
                final stepped = next.roundToDouble();
                if (stepped != value) onChanged(stepped);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GuardrailBanner extends StatelessWidget {
  final String message;

  const _GuardrailBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return ClayCard(
      variant: ClaySurfaceVariant.recovery,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: CapyRadii.tile,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.shield_outlined,
            size: 18,
            color: CapyColors.recoveryText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: CapyColors.recoveryText,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
