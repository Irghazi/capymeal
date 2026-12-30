import 'package:material_ui/material_ui.dart';

import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../state/capymeal_session_controller.dart';
import '../../widgets/clay_components.dart';
import '../../widgets/open_dataset_modal.dart';

/// Screen `05_Pola_Pilihan` — Clean Bento Recommendation & Live What-If Re-ranking.
class PatternChoiceScreen extends StatefulWidget {
  final CapyMealSessionController controller;
  final SoundHapticService? soundService;

  const PatternChoiceScreen({
    super.key,
    required this.controller,
    this.soundService,
  });

  @override
  State<PatternChoiceScreen> createState() => _PatternChoiceScreenState();
}

class _PatternChoiceScreenState extends State<PatternChoiceScreen> {
  bool _showFilteredDrawer = false;
  String? _inspectedPatternId;
  bool _saving = false;
  String? _savedFeedback;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  Future<void> _applyPattern(String patternId) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.applyPatternSelection(
        selectedPatternId: patternId,
      );
      if (mounted) {
        final pattern = CapyMealSessionController.patternById(patternId);
        setState(() {
          _inspectedPatternId = null;
          _savedFeedback = 'Pola "${pattern.shortName}" aktif & tersimpan.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _updateSlider(String code, double value) {
    final current = Map<String, double>.from(widget.controller.priorityRatings);
    if ((current[code] ?? 3.0) == value) return;
    _sfx.playSelectionTick();
    current[code] = value;
    setState(() {
      _inspectedPatternId = null;
      _savedFeedback = null;
    });
    widget.controller.previewPriorities(current);
  }

  void _openHistorySheet() {
    final history = widget.controller.evaluationHistory;
    showModalBottomSheet<void>(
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
                      'Riwayat Pilihan Pola',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${history.length} catatan',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClayButton(
                label: 'Lihat 100 Data Uji Terbuka',
                variant: ClayButtonVariant.sage,
                soundService: _sfx,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  OpenDatasetModal.show(context, soundService: _sfx);
                },
              ),
              const SizedBox(height: 12),
              if (history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Belum ada riwayat penyesuaian pola tersimpan.',
                    style: TextStyle(color: CapyColors.textMuted),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final eval = history[i];
                      final pattern = CapyMealSessionController.patternById(
                        eval.selectedPatternId,
                      );
                      final matched = eval.results.firstWhere(
                        (r) => r.patternId == eval.selectedPatternId,
                        orElse: () => eval.results.first,
                      );
                      final triggerLabel = switch (eval.triggerType) {
                        SawTriggerType.onboarding => 'Pengaturan Awal',
                        SawTriggerType.simulator => 'Sesuaikan Prioritas',
                        SawTriggerType.recalibration => 'Evaluasi Berkala',
                      };
                      final local = eval.createdAt.toLocal();
                      final dateStr =
                          '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} '
                          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

                      return ClayCard(
                        padding: const EdgeInsets.all(14),
                        borderRadius: CapyRadii.tile,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pattern.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: CapyColors.primaryForest,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$triggerLabel • $dateStr',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: CapyColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${matched.matchPercent}%',
                              style: CapyMealTheme.tabular(
                                const TextStyle(
                                  fontSize: 18,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final evaluation = widget.controller.activeEvaluation;
        final profile = widget.controller.profile;
        if (evaluation == null || profile == null) {
          return const Center(
            child: Text(
              'Lengkapi preferensi makan terlebih dahulu.',
              style: TextStyle(color: CapyColors.textMuted),
            ),
          );
        }

        final ranked =
            evaluation.results.where((r) => !r.isFilteredOut).toList();
        final filtered =
            evaluation.results.where((r) => r.isFilteredOut).toList();

        final heroResult = _inspectedPatternId != null
            ? ranked.firstWhere(
                (r) => r.patternId == _inspectedPatternId,
                orElse: () => ranked.first,
              )
            : ranked.first;
        final heroPattern =
            CapyMealSessionController.patternById(heroResult.patternId);
        final isActivePattern = profile.activePatternId == heroResult.patternId;
        final runnerUps = ranked
            .where((r) => r.patternId != heroResult.patternId)
            .take(2)
            .toList();
        final ratings = widget.controller.priorityRatings;

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
            children: [
              // Top bar: Pola Pilihan + Riwayat
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pola Pilihan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ClayPressable(
                    soundService: _sfx,
                    pressedScale: 0.92,
                    pressedTranslateY: 2.0,
                    onTap: _openHistorySheet,
                    builder: (_, pressed) => Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: pressed
                            ? CapyColors.borderHairline
                            : CapyColors.surfaceRaised,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xCCFFFFFF)),
                      ),
                      child: const Text(
                        'Riwayat',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CapyColors.primaryForest,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Row 1: Asymmetric Hero Bento (Dark #314C3B + Match Score Card)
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
                              isActivePattern
                                  ? 'Terbaik • Aktif'
                                  : 'Peringkat #${heroResult.rank ?? 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: CapyColors.onDarkMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            AnimatedSwitcher(
                              duration:
                                  CapyMotion.resolve(context, CapyMotion.nav),
                              child: Align(
                                key: ValueKey(heroPattern.id),
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  heroPattern.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: CapyColors.bgCanvas,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Rp${(heroPattern.estimatedDailyCostIdr / 1000).round()}rb/hr • '
                              '${heroPattern.macroRatios.carbsPct}K '
                              '${heroPattern.macroRatios.proteinPct}P '
                              '${heroPattern.macroRatios.fatPct}L',
                              style: CapyMealTheme.tabular(
                                const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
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
                      child: ClayCard(
                        variant: ClaySurfaceVariant.sageTint,
                        padding: const EdgeInsets.all(14),
                        soundService: _sfx,
                        onTap: filtered.isNotEmpty
                            ? () => setState(
                                  () => _showFilteredDrawer =
                                      !_showFilteredDrawer,
                                )
                            : null,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            RollingNumberText(
                              value: heroResult.matchPercent,
                              suffix: '%',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Kecocokan',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: CapyColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: filtered.isNotEmpty
                                    ? CapyColors.alertBg
                                    : CapyColors.surfaceCard,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                filtered.isNotEmpty
                                    ? '${filtered.length} disaring'
                                    : 'Semua aman',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: filtered.isNotEmpty
                                      ? CapyColors.alertText
                                      : CapyColors.accentMoss,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Expandable Drawer: Filtered-out patterns (medical/allergy safety)
              AnimatedCrossFade(
                duration: CapyMotion.resolve(context, CapyMotion.nav),
                crossFadeState: _showFilteredDrawer && filtered.isNotEmpty
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ClayCard(
                    variant: ClaySurfaceVariant.alert,
                    padding: const EdgeInsets.all(14),
                    borderRadius: CapyRadii.tile,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Pola Disaring Demi Keamanan',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: CapyColors.alertText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                _sfx.playClick();
                                setState(() => _showFilteredDrawer = false);
                              },
                              child: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: CapyColors.alertText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final item in filtered)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.block_rounded,
                                  size: 14,
                                  color: CapyColors.alertAccent,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${item.patternName} — ${CapyMealSessionController.formatFilterReason(item)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: CapyColors.alertText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              if (evaluation.usedSafeFallback) ...[
                const SizedBox(height: 10),
                const ClayCard(
                  variant: ClaySurfaceVariant.recovery,
                  padding: EdgeInsets.all(12),
                  borderRadius: CapyRadii.tile,
                  child: Text(
                    'Kombinasi pantanganmu cukup ketat sehingga ditampilkan pola dasar Gizi Seimbang Medis. Disarankan berkonsultasi dengan tenaga gizi.',
                    style: TextStyle(
                      fontSize: 12,
                      color: CapyColors.recoveryText,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Row 2: 6 Clean Horizontal Breakdown Bars
              ClayCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (var i = 0; i < heroResult.breakdown.length; i++) ...[
                      _CriterionBarRow(item: heroResult.breakdown[i]),
                      if (i < heroResult.breakdown.length - 1)
                        const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Row 3: Sesuaikan Prioritas (Live What-If Sliders)
              ClayCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Sesuaikan Prioritas',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: CapyColors.primaryForest,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ClayPressable(
                          soundService: _sfx,
                          pressedScale: 0.92,
                          pressedTranslateY: 1.5,
                          onTap: () {
                            setState(() {
                              _inspectedPatternId = null;
                              _savedFeedback = null;
                            });
                            widget.controller.resetPriorities();
                          },
                          builder: (_, _) => const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Text(
                              'Reset',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: CapyColors.accentMoss,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _CompactPrioritySlider(
                            sliderKey: const ValueKey('slider_budget'),
                            label: 'Budget',
                            value: ratings['C3'] ?? 3.0,
                            onChanged: (v) => _updateSlider('C3', v),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _CompactPrioritySlider(
                            sliderKey: const ValueKey('slider_protein'),
                            label: 'Protein',
                            value: ratings['C2'] ?? 3.0,
                            onChanged: (v) => _updateSlider('C2', v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: _CompactPrioritySlider(
                            sliderKey: const ValueKey('slider_kalori'),
                            label: 'Kalori',
                            value: ratings['C1'] ?? 3.0,
                            onChanged: (v) => _updateSlider('C1', v),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _CompactPrioritySlider(
                            sliderKey: const ValueKey('slider_bahan'),
                            label: 'Bahan',
                            value: ratings['C4'] ?? 3.0,
                            onChanged: (v) => _updateSlider('C4', v),
                          ),
                        ),
                      ],
                    ),
                    if (widget.controller.hasUnsavedSimulation ||
                        !isActivePattern) ...[
                      const SizedBox(height: 10),
                      ClayButton(
                        label: isActivePattern
                            ? 'Simpan Penyesuaian'
                            : 'Aktifkan ${heroPattern.shortName}',
                        isLoading: _saving,
                        soundService: _sfx,
                        onPressed: () => _applyPattern(heroResult.patternId),
                      ),
                    ],
                    if (_savedFeedback != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _savedFeedback!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CapyColors.accentMoss,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Row 4: Runner-up #2 & #3 Bento Cards with FLIP AnimatedPositioned Re-ranking
              if (runnerUps.isNotEmpty)
                _FlipRunnerUpRow(
                  items: runnerUps,
                  activePatternId: profile.activePatternId,
                  soundService: _sfx,
                  onTapPattern: (patternId) {
                    setState(() {
                      _inspectedPatternId = patternId;
                      _savedFeedback = null;
                    });
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CriterionBarRow extends StatelessWidget {
  final CriterionBreakdown item;

  const _CriterionBarRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            item.uiLabel,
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
        Expanded(
          child: ClayProgressBar(
            progress: item.displayScore / 100.0,
            height: 8,
            fillColor: CapyColors.primaryForest,
            trackColor: CapyColors.surfaceRaised,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 28,
          child: Text(
            '${item.displayScore}',
            textAlign: TextAlign.right,
            style: CapyMealTheme.tabular(
              const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: CapyColors.primaryForest,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactPrioritySlider extends StatelessWidget {
  final Key sliderKey;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _CompactPrioritySlider({
    required this.sliderKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '${value.round()}/5',
              style: CapyMealTheme.tabular(
                const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: CapyColors.primaryForest,
            inactiveTrackColor: CapyColors.borderHairline,
            thumbColor: CapyColors.primaryForest,
          ),
          child: Slider(
            key: sliderKey,
            value: value.clamp(1.0, 5.0),
            min: 1,
            max: 5,
            divisions: 4,
            onChanged: (next) => onChanged(next.roundToDouble()),
          ),
        ),
      ],
    );
  }
}

/// FLIP-style animated 2-column Bento rank switcher (`280ms` horizontal glide).
class _FlipRunnerUpRow extends StatelessWidget {
  final List<SawAlternativeResult> items;
  final String? activePatternId;
  final ValueChanged<String> onTapPattern;
  final SoundHapticService soundService;

  const _FlipRunnerUpRow({
    required this.items,
    required this.activePatternId,
    required this.onTapPattern,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    final duration = CapyMotion.resolve(context, CapyMotion.reorder);

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final cardWidth = items.length == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - gap) / 2;

        return SizedBox(
          height: 112,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < items.length; i++)
                AnimatedPositioned(
                  key: ValueKey(items[i].patternId),
                  duration: duration,
                  curve: CapyMotion.enter,
                  left: i == 0 ? 0 : cardWidth + gap,
                  top: 0,
                  width: cardWidth,
                  height: 112,
                  child: _RunnerUpCard(
                    item: items[i],
                    isActive: items[i].patternId == activePatternId,
                    soundService: soundService,
                    onTap: () => onTapPattern(items[i].patternId),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RunnerUpCard extends StatelessWidget {
  final SawAlternativeResult item;
  final bool isActive;
  final VoidCallback onTap;
  final SoundHapticService soundService;

  const _RunnerUpCard({
    required this.item,
    required this.isActive,
    required this.onTap,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    final pattern = CapyMealSessionController.patternById(item.patternId);
    return ClayCard(
      variant: isActive ? ClaySurfaceVariant.sageTint : ClaySurfaceVariant.light,
      padding: const EdgeInsets.all(14),
      borderRadius: CapyRadii.tile,
      soundService: soundService,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '#${item.rank ?? '-'}',
                style: CapyMealTheme.tabular(
                  const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CapyColors.textMuted,
                  ),
                ),
              ),
              RollingNumberText(
                value: item.matchPercent,
                suffix: '%',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pattern.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Rp${(pattern.estimatedDailyCostIdr / 1000).round()}rb/hr${isActive ? ' • Aktif' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CapyMealTheme.tabular(
                  const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: CapyColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
