import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/medical_pdf_service.dart';
import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../state/capymeal_session_controller.dart';
import '../../state/daily_tracker_controller.dart';
import '../../widgets/clay_components.dart';
import '../../widgets/clay_modal.dart';

/// Screen `09_Progress` — 4-Week Weight Trend (Path Draw), Adherence & Medical PDF Export.
class ProgressScreen extends StatefulWidget {
  final CapyMealSessionController sessionController;
  final DailyTrackerController trackerController;
  final VoidCallback onBack;
  final VoidCallback onRecalibratePattern;
  final MedicalPdfService pdfService;
  final Future<void> Function(Uint8List bytes, int rangeDays)? onSharePdf;
  final SoundHapticService? soundService;

  const ProgressScreen({
    super.key,
    required this.sessionController,
    required this.trackerController,
    required this.onBack,
    required this.onRecalibratePattern,
    this.pdfService = const MedicalPdfService(),
    this.onSharePdf,
    this.soundService,
  });

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int _rangeDays = 30;
  bool _exportingPdf = false;
  String? _exportFeedback;
  late List<WeeklyProgress> _entries;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void initState() {
    super.initState();
    _entries = _buildInitialEntries();
  }

  List<WeeklyProgress> _buildInitialEntries() {
    final profile = widget.sessionController.profile;
    final currentKg = profile?.currentWeightKg ?? 70.0;
    final targetKcal = profile?.targetCalories ?? 1950;
    final uid = profile?.uid ?? 'local';
    final now = DateTime.now();

    return [
      WeeklyProgress(
        weekId: 'w1',
        uid: uid,
        weekStartDate: 'M1',
        recordedWeightKg: currentKg + 1.8,
        adherencePct: 78,
        avgCaloriesKcal: targetKcal + 80,
        createdAt: now.subtract(const Duration(days: 21)),
      ),
      WeeklyProgress(
        weekId: 'w2',
        uid: uid,
        weekStartDate: 'M2',
        recordedWeightKg: currentKg + 1.1,
        adherencePct: 81,
        avgCaloriesKcal: targetKcal + 20,
        createdAt: now.subtract(const Duration(days: 14)),
      ),
      WeeklyProgress(
        weekId: 'w3',
        uid: uid,
        weekStartDate: 'M3',
        recordedWeightKg: currentKg + 0.4,
        adherencePct: 84,
        avgCaloriesKcal: targetKcal - 40,
        createdAt: now.subtract(const Duration(days: 7)),
      ),
      WeeklyProgress(
        weekId: 'w4',
        uid: uid,
        weekStartDate: 'M4',
        recordedWeightKg: currentKg,
        adherencePct: 86,
        avgCaloriesKcal: targetKcal - 60,
        createdAt: now,
      ),
    ];
  }

  Future<void> _openLogWeightModal() async {
    final latestKg = _entries.last.recordedWeightKg;
    final ctrl = TextEditingController(text: latestKg.toStringAsFixed(1));

    await ClayModal.show<void>(
      context,
      title: 'Catat Berat Minggu Ini',
      soundService: _sfx,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClayInput(
            label: 'Berat badan (kg)',
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 14),
          ClayButton(
            label: 'Simpan Berat',
            soundService: _sfx,
            onPressed: () {
              final parsed =
                  double.tryParse(ctrl.text.replaceAll(',', '.').trim());
              if (parsed != null && parsed >= 30 && parsed <= 220) {
                setState(() {
                  final last = _entries.last;
                  _entries = [
                    ..._entries.sublist(0, _entries.length - 1),
                    WeeklyProgress(
                      weekId: last.weekId,
                      uid: last.uid,
                      weekStartDate: last.weekStartDate,
                      recordedWeightKg: parsed,
                      adherencePct: last.adherencePct,
                      avgCaloriesKcal: last.avgCaloriesKcal,
                      createdAt: DateTime.now().toUtc(),
                    ),
                  ];
                });
              }
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _handleExportPdf() async {
    final profile = widget.sessionController.profile;
    if (profile == null || _exportingPdf) return;

    setState(() {
      _exportingPdf = true;
      _exportFeedback = null;
    });
    try {
      final pattern = CapyMealSessionController.patternById(
        profile.activePatternId ?? 'ekonomis_seimbang',
      );
      final bytes = await widget.pdfService.buildSummaryPdf(
        profile: profile,
        activePatternName: pattern.name,
        constraintLabels: profile.healthConstraints
            .map(CapyMealSessionController.constraintLabel)
            .toList(),
        progressEntries: _entries,
        todaySummary: widget.trackerController.summary,
        rangeDays: _rangeDays,
      );

      if (widget.onSharePdf != null) {
        await widget.onSharePdf!(bytes, _rangeDays);
      } else {
        await widget.pdfService.shareSummaryPdf(
          bytes: bytes,
          rangeDays: _rangeDays,
        );
      }

      if (!mounted) return;
      setState(() {
        _exportFeedback =
            'Laporan PDF $_rangeDays hari siap (${(bytes.length / 1024).round()} KB).';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exportFeedback = 'Gagal membuat laporan PDF. Coba lagi sebentar.';
      });
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final firstKg = _entries.first.recordedWeightKg;
    final latestKg = _entries.last.recordedWeightKg;
    final deltaKg = latestKg - firstKg;
    final deltaLabel =
        '${deltaKg > 0 ? '+' : ''}${deltaKg.toStringAsFixed(1)} kg';
    final adherence = _entries.last.adherencePct.round();
    final avgKcal = (_entries.fold<int>(0, (s, p) => s + p.avgCaloriesKcal) /
            _entries.length)
        .round();

    return Scaffold(
      backgroundColor: CapyColors.bgCanvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            // Header: < + Progress + 7/30 Hari toggle
            Row(
              children: [
                ClayPressable(
                  soundService: _sfx,
                  pressedScale: 0.9,
                  pressedTranslateY: 2.0,
                  onTap: widget.onBack,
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
                const Expanded(
                  child: Text(
                    'Progress',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ),
                ClayChip(
                  label: '$_rangeDays Hari',
                  selected: false,
                  soundService: _sfx,
                  onTap: () =>
                      setState(() => _rangeDays = _rangeDays == 30 ? 7 : 30),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Row 1: Asymmetric Bento (Weight Delta + Adherence)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 6,
                    child: ClayCard(
                      variant: ClaySurfaceVariant.dark,
                      padding: const EdgeInsets.all(16),
                      soundService: _sfx,
                      onTap: _openLogWeightModal,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Berat Badan',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CapyColors.onDarkMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            deltaLabel,
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.bgCanvas,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${latestKg.toStringAsFixed(1)} kg kini • Ketuk ubah',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: CapyColors.onDarkMuted,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Kepatuhan',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CapyColors.textMuted,
                            ),
                          ),
                          RollingNumberText(
                            value: adherence,
                            suffix: '%',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: CapyColors.primaryForest,
                            ),
                          ),
                          const Text(
                            '+6% minggu ini',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: CapyColors.accentMoss,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Row 2: 4-Week Weight Line Chart (1x 450ms Path Draw Animation)
            ClayCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Tren 4 Minggu',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.primaryForest,
                          ),
                        ),
                      ),
                      Text(
                        '$avgKcal kkal/hr',
                        style: CapyMealTheme.tabular(
                          const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CapyColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 145,
                    width: double.infinity,
                    child: _AnimatedWeightLineChart(entries: _entries),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Row 3: Evaluasi Pola + Unduh Laporan Medis PDF
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClayCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: CapyRadii.tile,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Berat Stabil?',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: CapyColors.textMuted,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Evaluasi Pola',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: CapyColors.primaryForest,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClayButton(
                            label: 'Sesuaikan Ulang',
                            variant: ClayButtonVariant.secondary,
                            soundService: _sfx,
                            onPressed: widget.onRecalibratePattern,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClayCard(
                      variant: ClaySurfaceVariant.dark,
                      padding: const EdgeInsets.all(14),
                      borderRadius: CapyRadii.tile,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Laporan Medis',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: CapyColors.onDarkMuted,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Ringkasan $_rangeDays Hr',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: CapyColors.bgCanvas,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClayButton(
                            label: 'Unduh PDF',
                            variant: ClayButtonVariant.secondary,
                            isLoading: _exportingPdf,
                            soundService: _sfx,
                            onPressed: _handleExportPdf,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_exportFeedback != null) ...[
              const SizedBox(height: 10),
              ClayCard(
                variant: ClaySurfaceVariant.sageTint,
                padding: const EdgeInsets.all(12),
                borderRadius: CapyRadii.tile,
                child: Text(
                  _exportFeedback!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: CapyColors.primaryForest,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnimatedWeightLineChart extends StatelessWidget {
  final List<WeeklyProgress> entries;

  const _AnimatedWeightLineChart({required this.entries});

  @override
  Widget build(BuildContext context) {
    final duration = CapyMotion.resolve(context, CapyMotion.pathDraw);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: CapyMotion.enter,
      builder: (context, progress, _) => Column(
        children: [
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _WeightLinePainter(
                weights: entries.map((e) => e.recordedWeightKg).toList(),
                progress: progress,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: entries
                .map(
                  (e) => Text(
                    e.weekStartDate,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.textMuted,
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _WeightLinePainter extends CustomPainter {
  final List<double> weights;
  final double progress;

  const _WeightLinePainter({required this.weights, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (weights.length < 2) return;

    final gridPaint = Paint()
      ..color = CapyColors.borderHairline
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = (size.height / 2) * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final minW = weights.reduce((a, b) => a < b ? a : b) - 0.6;
    final maxW = weights.reduce((a, b) => a > b ? a : b) + 0.6;
    final span = (maxW - minW).abs() < 0.1 ? 1.0 : (maxW - minW);

    final points = <Offset>[];
    for (var i = 0; i < weights.length; i++) {
      final x = (size.width / (weights.length - 1)) * i;
      final norm = (weights[i] - minW) / span;
      final y = size.height - (norm * (size.height - 16)) - 8;
      points.add(Offset(x, y));
    }

    final fullPath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      fullPath.lineTo(points[i].dx, points[i].dy);
    }

    final linePaint = Paint()
      ..color = CapyColors.primaryForest
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in fullPath.computeMetrics()) {
      final partial = metric.extractPath(0, metric.length * progress);
      canvas.drawPath(partial, linePaint);
    }

    final dotFill = Paint()..color = CapyColors.primaryForest;
    final dotRing = Paint()
      ..color = CapyColors.surfaceCard
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (var i = 0; i < points.length; i++) {
      final threshold = i / (points.length - 1);
      if (progress >= threshold - 0.05) {
        canvas.drawCircle(points[i], 4.5, dotFill);
        canvas.drawCircle(points[i], 4.5, dotRing);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeightLinePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.weights != weights;
}
