import 'package:material_ui/material_ui.dart';

import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../../data/services/open_dataset_service.dart';
import '../../state/capymeal_session_controller.dart';
import '../../state/daily_tracker_controller.dart';
import '../../widgets/clay_components.dart';

/// Screen `04_Beranda` — Asymmetric Bento Dashboard, Offline Food Tracker & Mode Penyeimbang.
class HomeScreen extends StatefulWidget {
  final CapyMealSessionController sessionController;
  final DailyTrackerController trackerController;
  final VoidCallback onOpenPola;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenProgress;
  final SoundHapticService? soundService;

  const HomeScreen({
    super.key,
    required this.sessionController,
    required this.trackerController,
    required this.onOpenPola,
    required this.onOpenSettings,
    this.onOpenProgress,
    this.soundService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void initState() {
    super.initState();
    final profile = widget.sessionController.profile;
    if (profile != null) {
      widget.trackerController.loadForProfile(profile);
    }
  }

  Future<void> _handleCheckOff(
    UserProfile profile,
    MealSchedule schedule,
  ) async {
    final hitGoal = await widget.trackerController.checkOffSchedule(
      profile: profile,
      schedule: schedule,
    );
    if (hitGoal) await _sfx.playSuccess();
  }

  Future<void> _openSwapSheet(
    UserProfile profile,
    MealSchedule schedule,
  ) async {
    final swaps = widget.trackerController.getSafeSwapsForSchedule(
      schedule,
      profile.healthConstraints,
    );

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CapyColors.bgCanvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tukar Lauk Setara',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  Text(
                    '${swaps.length} opsi aman',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (swaps.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Belum ada alternatif pengganti untuk menu ini.',
                    style: TextStyle(color: CapyColors.textMuted),
                  ),
                )
              else
                for (final option in swaps) ...[
                  ClayCard(
                    padding: const EdgeInsets.all(14),
                    borderRadius: CapyRadii.tile,
                    soundService: _sfx,
                    onTap: () async {
                      await widget.trackerController.swapScheduleFood(
                        schedule: schedule,
                        option: option,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.food.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: CapyColors.primaryForest,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${option.food.urtLabel} • ${option.food.caloriesKcal.round()} kkal • ${option.reason}',
                                maxLines: 2,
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: option.priceDeltaIdr <= 0
                                ? CapyColors.surfaceSageTint
                                : CapyColors.surfaceRaised,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            option.priceDeltaIdr <= 0
                                ? 'Hemat Rp${(option.priceDeltaIdr.abs() / 1000).round()}rb'
                                : '+Rp${(option.priceDeltaIdr / 1000).round()}rb',
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openManualLogSheet(UserProfile profile) async {
    _sfx.playClick();
    final searchCtrl = TextEditingController();
    MealSlot selectedSlot = _defaultSlotForNow();
    FoodItem? selectedFood;
    double urtQty = 1.0;

    final safeFoods = OpenDatasetService.instance.allFoods
        .where((f) => f.isSafeFor(profile.healthConstraints))
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CapyColors.bgCanvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final query = searchCtrl.text.trim().toLowerCase();
          final filtered = query.isEmpty
              ? safeFoods.take(20).toList()
              : safeFoods
                  .where((f) => f.name.toLowerCase().contains(query))
                  .take(20)
                  .toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Catat Makan Manual',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slot in MealSlot.values)
                        ClayChip(
                          label: _slotLabel(slot),
                          selected: selectedSlot == slot,
                          soundService: _sfx,
                          onTap: () =>
                              setSheetState(() => selectedSlot = slot),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClayInput(
                    label: 'Cari pangan lokal',
                    controller: searchCtrl,
                    hintText: 'Nasi putih, telur rebus, tempe...',
                    onChanged: (_) => setSheetState(() {}),
                  ),
                  const SizedBox(height: 10),
                  if (selectedFood != null) ...[
                    ClayCard(
                      variant: ClaySurfaceVariant.sageTint,
                      padding: const EdgeInsets.all(14),
                      borderRadius: CapyRadii.tile,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  selectedFood!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: CapyColors.primaryForest,
                                  ),
                                ),
                              ),
                              Text(
                                '${(selectedFood!.caloriesKcal * urtQty).round()} kkal',
                                style: CapyMealTheme.tabular(
                                  const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: CapyColors.primaryForest,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${_formatQty(urtQty)} × ${selectedFood!.urtLabel}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: CapyColors.textMuted,
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _StepperMiniButton(
                                    icon: Icons.remove_rounded,
                                    soundService: _sfx,
                                    onTap: () {
                                      if (urtQty > 0.5) {
                                        setSheetState(() => urtQty -= 0.5);
                                      }
                                    },
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      _formatQty(urtQty),
                                      style: CapyMealTheme.tabular(
                                        const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _StepperMiniButton(
                                    icon: Icons.add_rounded,
                                    soundService: _sfx,
                                    onTap: () =>
                                        setSheetState(() => urtQty += 0.5),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClayButton(
                      label: 'Simpan Log',
                      soundService: _sfx,
                      onPressed: () async {
                        final hitGoal =
                            await widget.trackerController.logFoodItem(
                          profile: profile,
                          food: selectedFood!,
                          urtQuantity: urtQty,
                          mealSlot: selectedSlot,
                        );
                        if (hitGoal) await _sfx.playSuccess();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ] else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final food = filtered[i];
                          return ClayCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            borderRadius: CapyRadii.input,
                            soundService: _sfx,
                            onTap: () => setSheetState(() {
                              selectedFood = food;
                              urtQty = 1.0;
                            }),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        food.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: CapyColors.primaryForest,
                                        ),
                                      ),
                                      Text(
                                        '${food.urtLabel} • P ${food.proteinG.round()}g',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: CapyColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${food.caloriesKcal.round()} kkal',
                                  style: CapyMealTheme.tabular(
                                    const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: CapyColors.primaryForest,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  Future<void> _openRecoverySheet(DailySummary summary) async {
    final plan = widget.trackerController.activeRecoveryPlan;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CapyColors.bgCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary.isRecoveryMode
                    ? 'Mode Penyeimbang Aktif'
                    : 'Asupan Masih Terjaga',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                summary.isRecoveryMode && plan != null
                    ? 'Surplus ${plan.excessCalories} kkal dibagi ringan -${plan.dailyDeductionKcal} kkal/hari selama ${plan.redistributeDays} hari berikutnya agar tetap nyaman tanpa diet ekstrem.'
                    : 'Kalori hari ini masih di rentang aman. Mode Penyeimbang akan aktif otomatis jika asupan berlebih di atas 200 kkal.',
                style: const TextStyle(
                  fontSize: 13,
                  color: CapyColors.textMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
        if (profile == null || summary == null) {
          return const Center(
            child: CircularProgressIndicator(color: CapyColors.primaryForest),
          );
        }

        final pattern = CapyMealSessionController.patternById(
          profile.activePatternId ?? 'ekonomis_seimbang',
        );
        final nextSchedule = widget.trackerController.nextPendingSchedule;
        final logs = widget.trackerController.logs;
        final remaining = summary.remainingCalories;
        final progress = summary.effectiveTargetCalories > 0
            ? (summary.consumedCalories / summary.effectiveTargetCalories)
                .clamp(0.0, 1.0)
            : 0.0;
        final morphDuration = CapyMotion.resolve(context, CapyMotion.colorMorph);

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
            children: [
              // Top bar: Date + Progress & Settings icons
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatIndonesianDate(DateTime.now()),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.onOpenProgress != null) ...[
                    _ClayIconButton(
                      icon: Icons.show_chart_rounded,
                      semanticLabel: 'Progress',
                      soundService: _sfx,
                      onTap: widget.onOpenProgress!,
                    ),
                    const SizedBox(width: 8),
                  ],
                  _ClayIconButton(
                    icon: Icons.settings_outlined,
                    semanticLabel: 'Pengaturan',
                    soundService: _sfx,
                    onTap: widget.onOpenSettings,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Row 1: Asymmetric Hero Bento (Remaining Calories + Stacked Pattern/Recovery)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 6,
                      child: ClayCard(
                        variant: ClaySurfaceVariant.dark,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              remaining >= 0
                                  ? 'Sisa Hari Ini'
                                  : 'Berlebih Hari Ini',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: CapyColors.onDarkMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: RollingNumberText(
                                value: remaining.abs(),
                                suffix: ' kkal',
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  color: CapyColors.bgCanvas,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TweenAnimationBuilder<Color?>(
                              tween: ColorTween(
                                end: summary.isRecoveryMode
                                    ? CapyColors.recoveryAccent
                                    : CapyColors.bgCanvas,
                              ),
                              duration: morphDuration,
                              builder: (context, barColor, _) => ClayProgressBar(
                                progress: progress,
                                height: 8,
                                fillColor: barColor ?? CapyColors.bgCanvas,
                                trackColor: CapyColors.accentMoss,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_fmtNum(summary.consumedCalories.round())} / ${_fmtNum(summary.effectiveTargetCalories)} kkal',
                              style: CapyMealTheme.tabular(
                                const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: CapyColors.onDarkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: Column(
                        children: [
                          Expanded(
                            child: ClayCard(
                              width: double.infinity,
                              variant: ClaySurfaceVariant.sageTint,
                              padding: const EdgeInsets.all(12),
                              borderRadius: CapyRadii.tile,
                              soundService: _sfx,
                              onTap: widget.onOpenPola,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 7,
                                        color: CapyColors.accentMoss,
                                      ),
                                      SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          'Pola Aktif',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: CapyColors.textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    pattern.shortName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: CapyColors.primaryForest,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: ClayCard(
                              width: double.infinity,
                              variant: summary.isRecoveryMode
                                  ? ClaySurfaceVariant.recovery
                                  : ClaySurfaceVariant.oat,
                              padding: const EdgeInsets.all(12),
                              borderRadius: CapyRadii.tile,
                              soundService: _sfx,
                              onTap: () => _openRecoverySheet(summary),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    summary.isRecoveryMode
                                        ? '${summary.recoveryAdjustmentKcal}'
                                        : 'Terjaga',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: CapyMealTheme.tabular(
                                      TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: summary.isRecoveryMode
                                            ? CapyColors.recoveryText
                                            : CapyColors.primaryForest,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    summary.isRecoveryMode
                                        ? 'Penyeimbang'
                                        : 'Seimbang',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: summary.isRecoveryMode
                                          ? CapyColors.recoveryText
                                          : CapyColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Row 2: 3-Col Macro Bento (Protein, Karbo, Lemak)
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(
                  end: summary.isRecoveryMode
                      ? CapyColors.recoveryAccent
                      : CapyColors.primaryForest,
                ),
                duration: morphDuration,
                builder: (context, accentColor, _) => Row(
                  children: [
                    Expanded(
                      child: _MacroBentoTile(
                        label: 'Protein',
                        consumed: summary.consumedProteinG.round(),
                        target: summary.targetProteinG,
                        fillColor: accentColor ?? CapyColors.primaryForest,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MacroBentoTile(
                        label: 'Karbo',
                        consumed: summary.consumedCarbsG.round(),
                        target: summary.targetCarbsG,
                        fillColor: accentColor ?? CapyColors.primaryForest,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MacroBentoTile(
                        label: 'Lemak',
                        consumed: summary.consumedFatG.round(),
                        target: summary.targetFatG,
                        fillColor: accentColor ?? CapyColors.primaryForest,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Row 3: Jadwal Berikutnya + Optimistic Check-Off & Tukar
              ClayCard(
                padding: const EdgeInsets.all(16),
                child: nextSchedule != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_slotLabel(nextSchedule.mealSlot)} • ${nextSchedule.scheduledTimeHm}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CapyColors.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${nextSchedule.plannedCalories} kkal',
                                style: CapyMealTheme.tabular(
                                  const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: CapyColors.primaryForest,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            nextSchedule.displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: CapyColors.primaryForest,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: ClayButton(
                                  label: 'Sudah Makan',
                                  soundService: _sfx,
                                  onPressed: () =>
                                      _handleCheckOff(profile, nextSchedule),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 4,
                                child: ClayButton(
                                  label: 'Tukar',
                                  variant: ClayButtonVariant.secondary,
                                  soundService: _sfx,
                                  onPressed: () =>
                                      _openSwapSheet(profile, nextSchedule),
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Jadwal Hari Ini Tuntas',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: CapyColors.primaryForest,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Kamu masih bisa tambah cemilan manual.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: CapyColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ClayChip(
                            label: '+ Catat',
                            selected: true,
                            soundService: _sfx,
                            onTap: () => _openManualLogSheet(profile),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 14),

              // Row 4: Today's Logs Bento + Manual Add Button
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Catatan Hari Ini',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ClayChip(
                    label: '+ Catat',
                    selected: false,
                    soundService: _sfx,
                    onTap: () => _openManualLogSheet(profile),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (logs.isEmpty)
                ClayCard(
                  variant: ClaySurfaceVariant.oat,
                  padding: const EdgeInsets.all(14),
                  borderRadius: CapyRadii.tile,
                  soundService: _sfx,
                  onTap: () => _openManualLogSheet(profile),
                  child: const Text(
                    'Belum ada catatan makan hari ini. Ketuk "Sudah Makan" atau "+ Catat" untuk mulai.',
                    style: TextStyle(
                      fontSize: 12,
                      color: CapyColors.textMuted,
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 10.0;
                    final tileWidth = (constraints.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: logs.map((log) {
                        final local = log.loggedAt.toLocal();
                        final timeHm =
                            '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
                        return SizedBox(
                          width: tileWidth,
                          child: ClayCard(
                            padding: const EdgeInsets.all(12),
                            borderRadius: CapyRadii.tile,
                            soundService: _sfx,
                            onTap: () => _confirmDeleteLog(profile, log),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_slotLabel(log.mealSlot)} • $timeHm',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: CapyColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${log.caloriesKcal.round()} kkal',
                                  style: CapyMealTheme.tabular(
                                    const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: CapyColors.primaryForest,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  log.foodName,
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
                        );
                      }).toList(),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteLog(UserProfile profile, FoodLog log) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CapyColors.bgCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                log.foodName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_formatQty(log.urtQuantity)} × ${log.urtLabel} • ${log.caloriesKcal.round()} kkal '
                '(P ${log.proteinG.round()}g, K ${log.carbsG.round()}g, L ${log.fatG.round()}g)',
                style: const TextStyle(
                  fontSize: 12,
                  color: CapyColors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              ClayButton(
                label: 'Hapus Catatan Ini',
                variant: ClayButtonVariant.danger,
                soundService: _sfx,
                onPressed: () async {
                  await widget.trackerController.deleteFoodLog(
                    profile: profile,
                    logId: log.id,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  MealSlot _defaultSlotForNow() {
    final hour = DateTime.now().hour;
    if (hour < 11) return MealSlot.breakfast;
    if (hour < 16) return MealSlot.lunch;
    if (hour < 21) return MealSlot.dinner;
    return MealSlot.snack;
  }

  String _slotLabel(MealSlot slot) => switch (slot) {
        MealSlot.breakfast => 'Sarapan',
        MealSlot.lunch => 'Makan Siang',
        MealSlot.dinner => 'Makan Malam',
        MealSlot.snack => 'Cemilan',
      };

  String _formatQty(double qty) =>
      qty == qty.roundToDouble() ? '${qty.round()}' : qty.toStringAsFixed(1);

  String _fmtNum(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _formatIndonesianDate(DateTime dt) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${days[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]}';
  }
}

class _MacroBentoTile extends StatelessWidget {
  final String label;
  final int consumed;
  final int target;
  final Color fillColor;

  const _MacroBentoTile({
    required this.label,
    required this.consumed,
    required this.target,
    required this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    final progress = target > 0 ? (consumed / target).clamp(0.0, 1.0) : 0.0;
    return ClayCard(
      padding: const EdgeInsets.all(12),
      borderRadius: CapyRadii.tile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: CapyColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                style: CapyMealTheme.tabular(
                  const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: CapyColors.primaryForest,
                  ),
                ),
                children: [
                  TextSpan(text: '${consumed}g'),
                  TextSpan(
                    text: '/$target',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: CapyColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ClayProgressBar(
            progress: progress,
            height: 6,
            fillColor: fillColor,
            trackColor: CapyColors.surfaceRaised,
          ),
        ],
      ),
    );
  }
}

class _ClayIconButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final SoundHapticService soundService;

  const _ClayIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: ClayPressable(
        soundService: soundService,
        pressedScale: 0.9,
        pressedTranslateY: 2.0,
        onTap: onTap,
        builder: (_, pressed) => Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: pressed ? CapyColors.surfaceRaised : CapyColors.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xCCFFFFFF)),
            boxShadow: [
              BoxShadow(
                color: const Color(0x18314C3B),
                offset: Offset(0, pressed ? 1 : 6),
                blurRadius: pressed ? 4 : 12,
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 20,
            color: CapyColors.primaryForest,
            semanticLabel: semanticLabel,
          ),
        ),
      ),
    );
  }
}

class _StepperMiniButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final SoundHapticService soundService;

  const _StepperMiniButton({
    required this.icon,
    required this.onTap,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return ClayPressable(
      soundService: soundService,
      pressedScale: 0.88,
      pressedTranslateY: 1.5,
      onTap: onTap,
      builder: (_, pressed) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: pressed ? CapyColors.surfaceRaised : CapyColors.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: CapyColors.borderHairline),
        ),
        child: Icon(icon, size: 18, color: CapyColors.primaryForest),
      ),
    );
  }
}
