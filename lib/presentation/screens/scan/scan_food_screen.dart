import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../../data/services/capymeal_ai_service.dart';
import '../../../data/services/open_dataset_service.dart';
import '../../state/capymeal_session_controller.dart';
import '../../state/daily_tracker_controller.dart';
import '../../widgets/clay_components.dart';
import '../../widgets/clay_modal.dart';

/// Screen `06_Scan_Lauk` — AI Vision Food Scanner with mandatory URT confirmation sheet.
class ScanFoodScreen extends StatefulWidget {
  final CapyMealSessionController sessionController;
  final DailyTrackerController trackerController;
  final CapyMealAiService aiService;
  final VoidCallback? onSavedNavigateHome;
  final SoundHapticService? soundService;

  const ScanFoodScreen({
    super.key,
    required this.sessionController,
    required this.trackerController,
    required this.aiService,
    this.onSavedNavigateHome,
    this.soundService,
  });

  @override
  State<ScanFoodScreen> createState() => _ScanFoodScreenState();
}

class _ScanFoodScreenState extends State<ScanFoodScreen> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _capturedBytes;
  List<DetectedFoodItem> _items = const [];
  int _confidencePct = 0;
  bool _scanning = false;
  bool _saving = false;
  String? _statusNote;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  Future<void> _pickAndScan(ImageSource source) async {
    final profile = widget.sessionController.profile;
    if (profile == null) return;

    Uint8List? bytes;
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (file == null) return;
      bytes = await file.readAsBytes();
    } catch (_) {
      // Emulator / headless fallback proceeds to quick estimation scan.
    }

    await _runScan(bytes: bytes, constraints: profile.healthConstraints);
  }

  Future<void> _runQuickScan() async {
    final profile = widget.sessionController.profile;
    if (profile == null) return;
    await _runScan(bytes: _capturedBytes, constraints: profile.healthConstraints);
  }

  Future<void> _runScan({
    Uint8List? bytes,
    required List<String> constraints,
  }) async {
    setState(() {
      _scanning = true;
      _capturedBytes = bytes;
      _statusNote = null;
    });

    final result = await widget.aiService.scanFoodPhoto(
      userConstraints: constraints,
      imageBytes: bytes,
    );

    if (!mounted) return;
    setState(() {
      _scanning = false;
      _items = result.items;
      _confidencePct = result.avgConfidencePct;
      _statusNote = result.note;
    });
  }

  void _adjustQuantity(int index, double delta) {
    final next = List<DetectedFoodItem>.from(_items);
    final updatedQty = next[index].urtQuantity + delta;
    if (updatedQty <= 0) {
      next.removeAt(index);
    } else {
      next[index] = next[index].copyWith(urtQuantity: updatedQty);
    }
    setState(() => _items = next);
  }

  Future<void> _openAddItemModal() async {
    final profile = widget.sessionController.profile;
    if (profile == null) return;
    final safeFoods = OpenDatasetService.instance.allFoods
        .where((f) => f.isSafeFor(profile.healthConstraints))
        .toList();
    final queryCtrl = TextEditingController();

    await ClayModal.show<void>(
      context,
      title: 'Tambah Lauk Terlewat',
      soundService: _sfx,
      child: StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = queryCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? safeFoods.take(15).toList()
              : safeFoods
                  .where((f) => f.name.toLowerCase().contains(q))
                  .take(15)
                  .toList();

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClayInput(
                label: 'Cari lauk',
                controller: queryCtrl,
                hintText: 'Telur, tempe, ayam...',
                onChanged: (_) => setModalState(() {}),
              ),
              const SizedBox(height: 10),
              for (final food in filtered) ...[
                ClayCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  borderRadius: CapyRadii.input,
                  soundService: _sfx,
                  onTap: () {
                    setState(() {
                      _items = [
                        ..._items,
                        DetectedFoodItem(
                          food: food,
                          urtQuantity: 1.0,
                          confidence: 1.0,
                        ),
                      ];
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${food.name} (${food.urtLabel})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: CapyColors.primaryForest,
                          ),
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
                ),
                const SizedBox(height: 6),
              ],
            ],
          );
        },
      ),
    );
    queryCtrl.dispose();
  }

  Future<void> _saveConfirmedLog() async {
    final profile = widget.sessionController.profile;
    if (profile == null || _items.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      final slot = _slotForNow();
      var hitGoal = false;
      for (final item in _items) {
        final hit = await widget.trackerController.logFoodItem(
          profile: profile,
          food: item.food,
          urtQuantity: item.urtQuantity,
          mealSlot: slot,
          sourceType: FoodLogSource.aiCamera,
        );
        hitGoal = hitGoal || hit;
      }
      if (hitGoal) await _sfx.playSuccess();
      if (!mounted) return;
      setState(() {
        _items = const [];
        _capturedBytes = null;
        _confidencePct = 0;
        _statusNote = 'Semua lauk berhasil disimpan ke catatan hari ini.';
      });
      widget.onSavedNavigateHome?.call();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
    final totalKcal =
        _items.fold<double>(0, (sum, e) => sum + e.calories).round();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
        children: [
          // Dark Forest Camera Viewfinder Card
          ClayCard(
            variant: ClaySurfaceVariant.dark,
            padding: const EdgeInsets.all(14),
            borderRadius: CapyRadii.dock,
            child: Column(
              children: [
                Row(
                  children: [
                    ClayPressable(
                      soundService: _sfx,
                      pressedScale: 0.9,
                      pressedTranslateY: 2.0,
                      onTap: () {
                        setState(() {
                          _items = const [];
                          _capturedBytes = null;
                          _statusNote = null;
                        });
                      },
                      builder: (_, pressed) => Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: pressed
                              ? CapyColors.surfaceRaised
                              : CapyColors.surfaceCard,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: CapyColors.primaryForest,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Pindai Lauk',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: CapyColors.bgCanvas,
                        ),
                      ),
                    ),
                    ClayPressable(
                      soundService: _sfx,
                      pressedScale: 0.92,
                      pressedTranslateY: 2.0,
                      onTap: _scanning
                          ? null
                          : () => _pickAndScan(ImageSource.gallery),
                      builder: (_, pressed) => Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: pressed
                              ? CapyColors.surfaceRaised
                              : CapyColors.surfaceCard,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'Galeri',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.primaryForest,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Viewfinder framing area
                ClayPressable(
                  soundService: _sfx,
                  pressedScale: 0.97,
                  pressedTranslateY: 2.0,
                  onTap: _scanning
                      ? null
                      : () => _pickAndScan(ImageSource.camera),
                  builder: (_, _) => Container(
                    height: 170,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF243A2C),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: const Color(0x55BDC9B8),
                        width: 1.5,
                      ),
                    ),
                    child: _capturedBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.memory(
                              _capturedBytes!,
                              fit: BoxFit.cover,
                              width: double.infinity,
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_scanning)
                                const CircularProgressIndicator(
                                  color: CapyColors.bgCanvas,
                                )
                              else
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: const BoxDecoration(
                                    color: Color(0x33F7F3EA),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 32,
                                    color: CapyColors.bgCanvas,
                                  ),
                                ),
                              const SizedBox(height: 10),
                              Text(
                                _scanning
                                    ? 'Menganalisis piring makananmu...'
                                    : 'Ketuk untuk memotret lauk',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: CapyColors.onDarkMuted,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x331A2B20),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _items.isNotEmpty
                              ? '${_items.length} lauk • $_confidencePct% yakin'
                              : 'Siap memindai porsi rumah tangga',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CapyColors.bgCanvas,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ClayPressable(
                      soundService: _sfx,
                      pressedScale: 0.92,
                      pressedTranslateY: 2.0,
                      onTap: _scanning ? null : _runQuickScan,
                      builder: (_, pressed) => Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: pressed
                              ? CapyColors.surfaceRaised
                              : CapyColors.bgCanvas,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Pindai Cepat',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.primaryForest,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Mandatory Confirmation Card (URT Steppers + Simpan Log)
          ClayCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RollingNumberText(
                            value: totalKcal,
                            suffix: ' kkal',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: CapyColors.primaryForest,
                            ),
                          ),
                          const Text(
                            'Sesuaikan takaran sebelum menyimpan',
                            style: TextStyle(
                              fontSize: 11,
                              color: CapyColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: CapyColors.surfaceRaised,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_items.length} item',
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
                if (_statusNote != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _statusNote!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.accentMoss,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'Ambil foto lauk, pilih dari Galeri, atau tekan "Pindai Cepat" untuk melihat deteksi takaran.',
                      style: TextStyle(
                        fontSize: 12,
                        color: CapyColors.textMuted,
                        height: 1.4,
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < _items.length; i++) ...[
                    _DetectedFoodRow(
                      item: _items[i],
                      soundService: _sfx,
                      onDecrement: () => _adjustQuantity(i, -0.5),
                      onIncrement: () => _adjustQuantity(i, 0.5),
                    ),
                    if (i < _items.length - 1) const SizedBox(height: 8),
                  ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: ClayButton(
                        label: '+ Item',
                        variant: ClayButtonVariant.secondary,
                        soundService: _sfx,
                        onPressed: _openAddItemModal,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 6,
                      child: ClayButton(
                        label: 'Simpan Log',
                        isLoading: _saving,
                        soundService: _sfx,
                        onPressed: _items.isEmpty ? null : _saveConfirmedLog,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetectedFoodRow extends StatelessWidget {
  final DetectedFoodItem item;
  final SoundHapticService soundService;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _DetectedFoodRow({
    required this.item,
    required this.soundService,
    required this.onDecrement,
    required this.onIncrement,
  });

  String _qtyText(double q) =>
      q == q.roundToDouble() ? '${q.round()}' : q.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final unitWord = item.food.urtLabel.replaceFirst(RegExp(r'^\d+\s*'), '');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CapyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(CapyRadii.input),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.food.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: CapyColors.primaryForest,
                  ),
                ),
                Text(
                  '${item.calories.round()} kkal • P ${item.proteinG.round()}g • L ${item.fatG.round()}g',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CapyMealTheme.tabular(
                    const TextStyle(
                      fontSize: 11,
                      color: CapyColors.textMuted,
                    ),
                  ),
                ),
                if (item.healthNote != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.healthNote!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.recoveryText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _MiniStepBtn(
            icon: Icons.remove_rounded,
            soundService: soundService,
            onTap: onDecrement,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '${_qtyText(item.urtQuantity)} $unitWord',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CapyMealTheme.tabular(
                const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
            ),
          ),
          _MiniStepBtn(
            icon: Icons.add_rounded,
            soundService: soundService,
            onTap: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _MiniStepBtn extends StatelessWidget {
  final IconData icon;
  final SoundHapticService soundService;
  final VoidCallback onTap;

  const _MiniStepBtn({
    required this.icon,
    required this.soundService,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClayPressable(
      soundService: soundService,
      pressedScale: 0.88,
      pressedTranslateY: 1.5,
      onTap: onTap,
      builder: (_, pressed) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: pressed ? CapyColors.borderHairline : CapyColors.surfaceCard,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 16, color: CapyColors.primaryForest),
      ),
    );
  }
}
