import 'dart:io';

import 'package:capymeal/core/constants/asset_paths.dart';
import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/core/theme/capymeal_tokens.dart';
import 'package:capymeal/data/services/open_dataset_service.dart';
import 'package:capymeal/presentation/widgets/open_dataset_modal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _NoopSfxBackend implements SfxAudioBackend {
  @override
  Future<void> playAsset(String assetPath) async {}

  @override
  Future<void> dispose() async {}
}

Future<String> _diskAssetLoader(String assetPath) =>
    Future.value(File(assetPath).readAsStringSync());

void main() {
  group('Open Dataset Integration Audit (100 Diet Profiles + 120 TKPI Foods)', () {
    test('loads all 100 open diet profiles and 120 TKPI foods and runs SAW benchmark with 100% medical safety', () async {
      final service = OpenDatasetService();
      await service.init(loader: _diskAssetLoader);

      expect(service.isInitialized, isTrue);
      expect(service.profiles, hasLength(100));
      expect(service.tkpiFoods, hasLength(120));
      expect(service.allFoods.length, 162); // 42 curated + 120 TKPI
      expect(service.foodCatalog.containsKey('tkpi_0026'), isTrue); // Nasi beras merah

      final bench = service.runSawBenchmark();
      expect(bench.totalProfiles, 100);
      expect(bench.totalTkpiFoods, 120);
      expect(bench.totalCatalogFoods, 162);
      expect(bench.safetyCompliancePct, 100);
      expect(bench.avgMatchPercent, greaterThanOrEqualTo(75));
      expect(bench.patternDistribution.values.fold<int>(0, (a, b) => a + b), 100);

      for (final c in bench.cases) {
        expect(c.topResult.finalScore, greaterThan(0));
        expect(c.topResult.finalScore, lessThanOrEqualTo(1.0));
        final wSum = c.evaluation.weightsSnapshot.values
            .fold<double>(0, (a, b) => a + b);
        expect(wSum, closeTo(1.0, 0.01));
      }
    });

    testWidgets('OpenDatasetModal renders 100 profiles & 120 TKPI foods cleanly at 360px with zero overflow', (
      tester,
    ) async {
      final service = OpenDatasetService();
      await service.init(loader: _diskAssetLoader);
      final sfx = SoundHapticService(
        backend: _NoopSfxBackend(),
        lightHaptic: () async {},
      );
      addTearDown(sfx.dispose);

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => OpenDatasetModal.show(
                    ctx,
                    datasetService: service,
                    soundService: sfx,
                  ),
                  child: const Text('Buka Dataset'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka Dataset'));
      await tester.pumpAndSettle();

      expect(find.text('Dataset Terbuka'), findsOneWidget);
      expect(find.text('100 Profil'), findsOneWidget);
      expect(find.text('120 Pangan'), findsOneWidget);
      expect(find.text('100% aman medis'), findsOneWidget);

      // Filter Diabetes profiles
      await tester.tap(find.text('Diabetes'));
      await tester.pumpAndSettle();

      // Switch to 120 Pangan TKPI tab & search
      await tester.tap(find.text('120 Pangan TKPI'));
      await tester.pumpAndSettle();
      expect(find.text('Nasi beras merah'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    test('AssetPaths exposes bundled open dataset paths and both files exist on disk', () {
      expect(File(AssetPaths.openDietProfiles).existsSync(), isTrue);
      expect(File(AssetPaths.openTkpiFoods).existsSync(), isTrue);
    });
  });
}
