import 'package:material_ui/material_ui.dart';

import '../../core/services/sound_haptic_service.dart';
import '../../core/theme/capymeal_tokens.dart';
import '../../data/services/open_dataset_service.dart';
import 'clay_components.dart';
import 'clay_modal.dart';

/// Live demo modal showing the 100 open nutrition profiles evaluated by
/// CapyMeal's SPK engine + the 120 official TKPI Kemenkes RI foods.
class OpenDatasetModal {
  static Future<void> show(
    BuildContext context, {
    OpenDatasetService? datasetService,
    SoundHapticService? soundService,
  }) async {
    final service = datasetService ?? OpenDatasetService.instance;
    if (!service.isInitialized) {
      await service.init();
    }
    if (!context.mounted) return;
    final benchmark = service.runSawBenchmark();
    final sfx = soundService ?? SoundHapticService.instance;

    await ClayModal.show<void>(
      context,
      title: 'Dataset Terbuka',
      soundService: sfx,
      child: _OpenDatasetModalBody(
        service: service,
        benchmark: benchmark,
        sfx: sfx,
      ),
    );
  }
}

class _OpenDatasetModalBody extends StatefulWidget {
  final OpenDatasetService service;
  final OpenDatasetBenchmark benchmark;
  final SoundHapticService sfx;

  const _OpenDatasetModalBody({
    required this.service,
    required this.benchmark,
    required this.sfx,
  });

  @override
  State<_OpenDatasetModalBody> createState() => _OpenDatasetModalBodyState();
}

class _OpenDatasetModalBodyState extends State<_OpenDatasetModalBody> {
  int _tab = 0; // 0 = 100 Profil Uji, 1 = 120 Pangan TKPI
  String _diseaseFilter = 'Semua';
  String? _expandedPatientId;
  final TextEditingController _foodQueryCtrl = TextEditingController();

  @override
  void dispose() {
    _foodQueryCtrl.dispose();
    super.dispose();
  }

  String _diseaseLabel(String raw) => switch (raw) {
        'None' => 'Sehat',
        'Obesity' => 'Obesitas',
        'Diabetes' => 'Diabetes',
        'Hypertension' => 'Hipertensi',
        _ => raw,
      };

  @override
  Widget build(BuildContext context) {
    final b = widget.benchmark;
    final filteredCases = _diseaseFilter == 'Semua'
        ? b.cases
        : b.cases
            .where((c) => _diseaseLabel(c.profile.diseaseType) == _diseaseFilter)
            .toList();

    final query = _foodQueryCtrl.text.trim().toLowerCase();
    final tkpiList = query.isEmpty
        ? widget.service.tkpiFoods
        : widget.service.tkpiFoods
            .where((f) => f.name.toLowerCase().contains(query))
            .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Bento Summary Cards
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClayCard(
                  variant: ClaySurfaceVariant.dark,
                  padding: const EdgeInsets.all(12),
                  borderRadius: CapyRadii.tile,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b.totalProfiles} Profil',
                        style: CapyMealTheme.tabular(
                          const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.bgCanvas,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Diet Recommendations',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: CapyColors.onDarkMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Rata-rata ${b.avgMatchPercent}% cocok',
                        style: CapyMealTheme.tabular(
                          const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CapyColors.bgCanvas,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClayCard(
                  variant: ClaySurfaceVariant.sageTint,
                  padding: const EdgeInsets.all(12),
                  borderRadius: CapyRadii.tile,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b.totalTkpiFoods} Pangan',
                        style: CapyMealTheme.tabular(
                          const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.primaryForest,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'TKPI Kemenkes RI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: CapyColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${b.safetyCompliancePct}% aman medis',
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
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Tab Switcher
        Row(
          children: [
            Expanded(
              child: ClayChip(
                label: '${b.totalProfiles} Profil Uji',
                selected: _tab == 0,
                soundService: widget.sfx,
                onTap: () => setState(() => _tab = 0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClayChip(
                label: '${b.totalTkpiFoods} Pangan TKPI',
                selected: _tab == 1,
                soundService: widget.sfx,
                onTap: () => setState(() => _tab = 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_tab == 0) ...[
          // Distribution across 100 real profiles
          ClayCard(
            variant: ClaySurfaceVariant.oat,
            padding: const EdgeInsets.all(12),
            borderRadius: CapyRadii.tile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sebaran Rekomendasi (100 Profil)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: CapyColors.primaryForest,
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in b.patternDistribution.entries) ...[
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: CapyColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 4,
                        child: ClayProgressBar(
                          progress: b.totalProfiles > 0
                              ? entry.value / b.totalProfiles
                              : 0,
                          height: 6,
                          fillColor: CapyColors.primaryForest,
                          trackColor: CapyColors.borderHairline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 26,
                        child: Text(
                          '${entry.value}',
                          textAlign: TextAlign.right,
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
                  const SizedBox(height: 5),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Disease Filter Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in const [
                  'Semua',
                  'Diabetes',
                  'Hipertensi',
                  'Obesitas',
                  'Sehat',
                ]) ...[
                  ClayChip(
                    label: f,
                    selected: _diseaseFilter == f,
                    soundService: widget.sfx,
                    onTap: () => setState(() => _diseaseFilter = f),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Scrollable 100 Open Profiles List
          SizedBox(
            height: 240,
            child: ListView.separated(
              itemCount: filteredCases.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, index) {
                final item = filteredCases[index];
                final p = item.profile;
                final isOpen = _expandedPatientId == p.patientId;
                final genderId = p.gender == 'Male' ? 'Pria' : 'Wanita';

                return ClayCard(
                  padding: const EdgeInsets.all(11),
                  borderRadius: CapyRadii.input,
                  soundService: widget.sfx,
                  onTap: () => setState(() {
                    _expandedPatientId = isOpen ? null : p.patientId;
                  }),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '#${p.sampleNo} • ${p.patientId} ($genderId, ${p.age} thn)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: CapyColors.surfaceSageTint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${item.topResult.matchPercent}%',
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
                      const SizedBox(height: 3),
                      Text(
                        '${_diseaseLabel(p.diseaseType)} • BMI ${p.bmi.toStringAsFixed(1)} → ${item.topPattern.shortName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: CapyColors.textMuted,
                        ),
                      ),
                      if (isOpen) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Target: ${p.targetKcal} kkal/hr • Disaring aman: ${item.filteredOutCount} pola • Referensi klinis: ${p.referenceDietRecommendation}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: CapyColors.accentMoss,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ] else ...[
          // 120 TKPI Indonesian Foods Explorer
          ClayInput(
            label: 'Cari pangan TKPI Kemenkes RI (${tkpiList.length})',
            controller: _foodQueryCtrl,
            hintText: 'Nasi merah, ikan, tempe, bayam...',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 280,
            child: ListView.separated(
              itemCount: tkpiList.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, index) {
                final food = tkpiList[index];
                return ClayCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  borderRadius: CapyRadii.input,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              food.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                            Text(
                              'P ${food.proteinG.toStringAsFixed(1)}g • K ${food.carbsG.toStringAsFixed(1)}g • L ${food.fatG.toStringAsFixed(1)}g • Na ${food.sodiumMg.round()}mg',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CapyMealTheme.tabular(
                                const TextStyle(
                                  fontSize: 10,
                                  color: CapyColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${food.caloriesKcal.round()} kkal',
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
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
