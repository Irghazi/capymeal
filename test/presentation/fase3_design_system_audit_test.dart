import 'package:capymeal/core/constants/asset_paths.dart';
import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/core/theme/capymeal_tokens.dart';
import 'package:capymeal/presentation/screens/splash_screen.dart';
import 'package:capymeal/presentation/widgets/clay_components.dart';
import 'package:capymeal/presentation/widgets/expanding_bottom_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SpySfxBackend implements SfxAudioBackend {
  final List<String> playedAssets = [];
  bool disposed = false;

  @override
  Future<void> playAsset(String assetPath) async {
    playedAssets.add(assetPath);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

Widget _wrap(
  Widget child, {
  bool disableAnimations = false,
  Size surfaceSize = const Size(390, 844),
}) {
  return MaterialApp(
    theme: CapyMealTheme.light(useGoogleFonts: false),
    home: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        disableAnimations: disableAnimations,
      ),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('Fase 3.1 — Holst Design Tokens & Reduce Motion', () {
    test('Core Holst palette tokens match PRD v1.1 hex values', () {
      expect(CapyColors.bgCanvas, const Color(0xFFF7F3EA));
      expect(CapyColors.surfaceCard, const Color(0xFFFCFBF7));
      expect(CapyColors.surfaceRaised, const Color(0xFFEFECE3));
      expect(CapyColors.surfaceSageTint, const Color(0xFFE7ECE4));
      expect(CapyColors.primaryForest, const Color(0xFF314C3B));
      expect(CapyColors.accentMoss, const Color(0xFF4C6B55));
      expect(CapyColors.textMuted, const Color(0xFF56725C));
      expect(CapyColors.mascotOat, const Color(0xFFC49666));
      expect(CapyColors.recoveryAccent, const Color(0xFFC88A3B));
      expect(CapyColors.alertAccent, const Color(0xFFB55449));
    });

    test('Theme uses Holst canvas/primary and tabular figures helper works', () {
      final theme = CapyMealTheme.light(useGoogleFonts: false);
      expect(theme.scaffoldBackgroundColor, CapyColors.bgCanvas);
      expect(theme.colorScheme.primary, CapyColors.primaryForest);

      final tabular = CapyMealTheme.tabular(const TextStyle(fontSize: 20));
      expect(tabular.fontFeatures, contains(const FontFeature.tabularFigures()));
    });

    testWidgets('CapyMotion.resolve respects OS Reduce Motion setting', (
      tester,
    ) async {
      late Duration normalDuration;
      late Duration reducedDuration;

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) {
              normalDuration = CapyMotion.resolve(context, CapyMotion.nav);
              return const SizedBox.shrink();
            },
          ),
          disableAnimations: false,
        ),
      );
      expect(normalDuration, const Duration(milliseconds: 220));

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) {
              reducedDuration = CapyMotion.resolve(context, CapyMotion.nav);
              return const SizedBox.shrink();
            },
          ),
          disableAnimations: true,
        ),
      );
      expect(reducedDuration, Duration.zero);
    });
  });

  group('Fase 3.2 — SoundHapticService (Click vs Kapi AI Reply)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('playClick plays sfx_click + light haptic and respects toggles', () async {
      final backend = _SpySfxBackend();
      var lightCount = 0;
      var selectionCount = 0;
      var successCount = 0;

      final service = SoundHapticService(
        backend: backend,
        lightHaptic: () async => lightCount++,
        selectionHaptic: () async => selectionCount++,
        successHaptic: () async => successCount++,
      );
      addTearDown(service.dispose);

      await service.playClick();
      expect(backend.playedAssets, [AssetPaths.sfxClick]);
      expect(lightCount, 1);

      await service.setSoundClick(false);
      await service.playClick();
      expect(backend.playedAssets, [AssetPaths.sfxClick]);
      expect(lightCount, 2);

      await service.setHaptic(false);
      await service.playClick();
      await service.playSelectionTick();
      await service.playSuccess();
      expect(lightCount, 2);
      expect(selectionCount, 0);
      expect(successCount, 0);

      await service.setHaptic(true);
      await service.playSelectionTick();
      await service.playSuccess();
      expect(selectionCount, 1);
      expect(successCount, 1);
    });

    test('playChatReply strictly plays sfx_chat_reply only when enabled', () async {
      final backend = _SpySfxBackend();
      var lightCount = 0;

      final service = SoundHapticService(
        backend: backend,
        lightHaptic: () async => lightCount++,
      );
      addTearDown(service.dispose);

      await service.playChatReply();
      expect(backend.playedAssets, [AssetPaths.sfxChatReply]);
      expect(lightCount, 0);

      await service.setSoundChat(false);
      await service.playChatReply();
      expect(backend.playedAssets, [AssetPaths.sfxChatReply]);
    });

    test('init persists and reloads audio/haptic preferences', () async {
      SharedPreferences.setMockInitialValues({
        'capy_sound_click': false,
        'capy_sound_chat': true,
        'capy_haptic_enabled': false,
      });
      final service = SoundHapticService(backend: _SpySfxBackend());
      addTearDown(service.dispose);

      await service.init();
      expect(service.soundClickEnabled, isFalse);
      expect(service.soundChatEnabled, isTrue);
      expect(service.hapticEnabled, isFalse);
    });
  });

  group('Fase 3.3 — Claymorphism Components Audit', () {
    late _SpySfxBackend backend;
    late SoundHapticService sfx;

    setUp(() {
      backend = _SpySfxBackend();
      sfx = SoundHapticService(
        backend: backend,
        lightHaptic: () async {},
        selectionHaptic: () async {},
        successHaptic: () async {},
      );
    });

    tearDown(() => sfx.dispose());

    testWidgets('ClayButton meets >=48dp touch height, fires click SFX, blocks loading/disabled', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              ClayButton(
                label: 'Simpan',
                soundService: sfx,
                onPressed: () => taps++,
              ),
              ClayButton(
                label: 'Memuat',
                isLoading: true,
                soundService: sfx,
                onPressed: () => taps++,
              ),
              ClayButton(
                label: 'Nonaktif',
                soundService: sfx,
                onPressed: null,
              ),
            ],
          ),
        ),
      );

      final btnSize = tester.getSize(find.byType(ClayButton).first);
      expect(btnSize.height, greaterThanOrEqualTo(48));

      await tester.tap(find.text('Simpan'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);
      expect(backend.playedAssets, [AssetPaths.sfxClick]);

      // Loading button shows spinner and ignores taps.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(ClayButton).at(1));
      await tester.tap(find.text('Nonaktif'));
      await tester.pump();
      expect(taps, 1);
      expect(backend.playedAssets.length, 1);
    });

    testWidgets('ClayInput renders visible label, accepts input, and shows inline error', (
      tester,
    ) async {
      var latestValue = '';
      await tester.pumpWidget(
        _wrap(
          Padding(
            padding: const EdgeInsets.all(16),
            child: ClayInput(
              label: 'Email',
              hintText: 'nama@email.com',
              errorText: 'Format email belum valid',
              onChanged: (val) => latestValue = val,
            ),
          ),
        ),
      );

      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Format email belum valid'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'kapi@capymeal.id');
      expect(latestValue, 'kapi@capymeal.id');
    });

    testWidgets('ClayCard, ClayChip, and ClayToggle fire click SFX and meet touch area', (
      tester,
    ) async {
      var cardTapped = false;
      var chipSelected = false;
      var toggled = false;

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                ClayCard(
                  variant: ClaySurfaceVariant.recovery,
                  soundService: sfx,
                  onTap: () => cardTapped = true,
                  child: const Text('Mode Penyeimbang'),
                ),
                ClayChip(
                  label: 'Halal',
                  selected: chipSelected,
                  soundService: sfx,
                  onTap: () => setState(() => chipSelected = !chipSelected),
                ),
                ClayToggle(
                  value: toggled,
                  semanticLabel: 'Suara Klik',
                  soundService: sfx,
                  onChanged: (v) => setState(() => toggled = v),
                ),
              ],
            ),
          ),
        ),
      );

      final toggleSize = tester.getSize(find.byType(ClayToggle));
      expect(toggleSize.width, greaterThanOrEqualTo(48));
      expect(toggleSize.height, greaterThanOrEqualTo(48));

      await tester.tap(find.text('Mode Penyeimbang'));
      await tester.tap(find.text('Halal'));
      await tester.tap(find.byType(ClayToggle));
      await tester.pumpAndSettle();

      expect(cardTapped, isTrue);
      expect(chipSelected, isTrue);
      expect(toggled, isTrue);
      expect(backend.playedAssets, [
        AssetPaths.sfxClick,
        AssetPaths.sfxClick,
        AssetPaths.sfxClick,
      ]);
    });

    testWidgets('RollingNumberText animates values and ClayProgressBar clamps safely', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [
              RollingNumberText(
                value: 640,
                suffix: ' kkal',
                style: TextStyle(fontSize: 28),
              ),
              ClayProgressBar(progress: -0.5),
              ClayProgressBar(progress: 1.8),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('640 kkal'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [
              RollingNumberText(
                value: 480,
                suffix: ' kkal',
                style: TextStyle(fontSize: 28),
              ),
              ClayProgressBar(progress: 0.65),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('480 kkal'), findsOneWidget);
    });
  });

  group('Fase 3.4 — ExpandingBottomNav Audit', () {
    testWidgets('Expands only active tab label, fires click SFX, handles Atur slot & 360px width', (
      tester,
    ) async {
      final backend = _SpySfxBackend();
      final sfx = SoundHapticService(
        backend: backend,
        lightHaptic: () async {},
      );
      addTearDown(sfx.dispose);

      CapyNavTab active = CapyNavTab.beranda;

      // Test on tightest mobile target width (360px per PRD Fase 7.2).
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: ExpandingBottomNav(
                activeTab: active,
                soundService: sfx,
                onSelect: (next) => setState(() => active = next),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only Beranda label is expanded initially.
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Pola'), findsNothing);
      expect(find.text('Scan'), findsNothing);
      expect(find.text('Resep'), findsNothing);
      expect(find.text('Kapi'), findsNothing);
      expect(tester.takeException(), isNull);

      // Tap Pola icon slot.
      await tester.tap(find.byIcon(Icons.bar_chart_rounded));
      await tester.pumpAndSettle();
      expect(active, CapyNavTab.pola);
      expect(find.text('Pola'), findsOneWidget);
      expect(find.text('Beranda'), findsNothing);
      expect(backend.playedAssets, [AssetPaths.sfxClick]);

      // Tap Kapi slot.
      await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded));
      await tester.pumpAndSettle();
      expect(active, CapyNavTab.kapi);
      expect(find.text('Kapi'), findsOneWidget);
      expect(backend.playedAssets.length, 2);

      // Render Pengaturan (`Atur`) active state on 5th slot at 360px.
      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: ExpandingBottomNav(
              activeTab: CapyNavTab.atur,
              soundService: sfx,
              onSelect: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Atur'), findsOneWidget);
      expect(find.text('Kapi'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Fase 3.5 — SplashScreen Cold Start, Warm Start & Reduce Motion', () {
    testWidgets('Cold start (non-video fallback) shows Holst canvas + brand and completes once', (
      tester,
    ) async {
      var finishCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: SplashScreen(
            enableVideoPlayback: false,
            onFinished: () => finishCalls++,
          ),
        ),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, CapyColors.bgCanvas);
      expect(find.text('CapyMeal'), findsOneWidget);
      expect(finishCalls, 0);

      await tester.pump(const Duration(milliseconds: 400));
      expect(finishCalls, 1);
    });

    testWidgets('Warm start immediately bypasses video and fires onFinished once', (
      tester,
    ) async {
      var finishCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: SplashScreen(
            isWarmStart: true,
            onFinished: () => finishCalls++,
          ),
        ),
      );

      await tester.pump();
      expect(finishCalls, 1);
    });

    testWidgets('Reduce Motion bypasses full video playback and completes cleanly', (
      tester,
    ) async {
      var finishCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: SplashScreen(
              enableVideoPlayback: true,
              onFinished: () => finishCalls++,
            ),
          ),
        ),
      );

      expect(find.text('CapyMeal'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(finishCalls, 1);
    });
  });
}
