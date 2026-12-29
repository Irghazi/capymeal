import 'dart:convert';
import 'dart:typed_data';

import 'package:capymeal/core/constants/asset_paths.dart';
import 'package:capymeal/core/services/app_update_service.dart';
import 'package:capymeal/core/services/bangunweb_ai_client.dart';
import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/core/theme/capymeal_tokens.dart';
import 'package:capymeal/data/models/models.dart';
import 'package:capymeal/data/repositories/repositories.dart';
import 'package:capymeal/data/seed/master_seed_data.dart';
import 'package:capymeal/data/services/capymeal_ai_service.dart';
import 'package:capymeal/domain/domain.dart';
import 'package:capymeal/presentation/screens/chat/kapi_chat_screen.dart';
import 'package:capymeal/presentation/screens/progress/progress_screen.dart';
import 'package:capymeal/presentation/screens/recipe/recipe_screen.dart';
import 'package:capymeal/presentation/screens/scan/scan_food_screen.dart';
import 'package:capymeal/presentation/screens/settings/settings_screen.dart';
import 'package:capymeal/presentation/state/app_update_controller.dart';
import 'package:capymeal/presentation/state/capymeal_session_controller.dart';
import 'package:capymeal/presentation/state/daily_tracker_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SpySfxBackend implements SfxAudioBackend {
  final List<String> played = [];

  @override
  Future<void> playAsset(String assetPath) async {
    played.add(assetPath);
  }

  @override
  Future<void> dispose() async {}
}

class _FakeUpdateService extends AppUpdateService {
  final AppUpdateInfo? remoteInfo;

  _FakeUpdateService({this.remoteInfo});

  @override
  Future<AppVersionInfo> getCurrentVersion() async =>
      const AppVersionInfo(versionName: '1.0.0', buildNumber: 1);

  @override
  Future<AppUpdateInfo?> fetchLatestUpdateInfo() async => remoteInfo;

  @override
  Stream<AppUpdateInfo?> watchUpdateInfo() => Stream.value(remoteInfo);
}

Future<(CapyMealSessionController, DailyTrackerController)>
    _createReadyContext({
  List<String> constraints = const ['halal', 'gerd'],
}) async {
  final session = CapyMealSessionController(
    authRepo: LocalAuthRepository(),
    profileRepo: LocalUserProfileRepository(),
    sawRepo: LocalSawRepository(),
  );
  await session.signUpWithEmail(
    fullName: 'Irghazi Ramadhan',
    email: 'irghazi@capymeal.id',
    password: 'Password123!',
  );
  await session.completeOnboarding(
    OnboardingSubmission(
      gender: Gender.male,
      birthDate: DateTime(2002, 5, 10),
      heightCm: 170,
      currentWeightKg: 70,
      targetWeightKg: 65,
      activityLevel: ActivityLevel.moderate,
      goalType: GoalType.loseWeight,
      dailyBudgetIdr: 35000,
      eatingStyle: EatingStyle.mixed,
      cookingEquipment: CookingEquipment.stove,
      healthConstraints: constraints,
      priorityRatings: const {'C1': 4, 'C2': 3, 'C3': 5, 'C4': 4, 'C5': 3, 'C6': 4},
    ),
  );
  final tracker = DailyTrackerController(
    repo: DailyTrackerRepository(useFirestore: false),
  );
  await tracker.loadForProfile(session.profile!);
  return (session, tracker);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Fase 6.1 — BangunWebAI 2-Key Failover & AppUpdateModel/Controller', () {
    test('BangunWebAiClient rotates to backup key automatically on 429 and sends deepseek-v4.1-flash', () async {
      final seenAuthHeaders = <String>[];
      String? seenModel;
      Uri? seenUrl;

      final client = BangunWebAiClient(
        baseUrl: 'https://router.bangunweb.com/v1',
        model: 'deepseek-v4.1-flash',
        apiKeys: const ['bwr_live_primary', 'bwr_live_backup'],
        post: ({
          required url,
          required headers,
          required body,
          required timeout,
        }) async {
          seenUrl = url;
          seenAuthHeaders.add(headers['Authorization'] ?? '');
          seenModel = (jsonDecode(body) as Map)['model'] as String?;
          if (seenAuthHeaders.length == 1) {
            return const AiHttpResponse(statusCode: 429, body: '{"error":"rate limit"}');
          }
          return AiHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'choices': [
                {
                  'message': {'content': '{"reply":"Siap bantu!"}'},
                },
              ],
            }),
          );
        },
      );

      final result = await client.completeChat(
        messages: const [
          {'role': 'user', 'content': 'Halo'},
        ],
        expectJson: true,
      );

      expect(seenUrl.toString(), 'https://router.bangunweb.com/v1/chat/completions');
      expect(seenModel, 'deepseek-v4.1-flash');
      expect(seenAuthHeaders, ['Bearer bwr_live_primary', 'Bearer bwr_live_backup']);
      expect(result, '{"reply":"Siap bantu!"}');
    });

    test('AppUpdateInfo & AppUpdateController detect newer build and force update accurately', () async {
      final remote = AppUpdateInfo.fromJson({
        'latestVersion': '1.2.0',
        'latestBuildNumber': 3,
        'minSupportedBuildNumber': 2,
        'forceUpdate': false,
        'releaseNotes': 'Fitur AI Koki Kapi & Scan Lauk',
        'downloadUrl': 'https://example.com/capymeal_v1.2.0.apk',
      });

      final controller = AppUpdateController(
        service: _FakeUpdateService(remoteInfo: remote),
      );
      addTearDown(controller.dispose);

      final status = await controller.checkForUpdate(manual: true);
      expect(status, AppUpdateStatus.available);
      expect(controller.hasUpdate, isTrue);
      expect(controller.isForceRequired, isTrue); // current build 1 < minSupported 2
    });

    testWidgets('Settings Pembaruan App tile displays Update badge & launches AppUpdateModal', (
      tester,
    ) async {
      final (session, tracker) = await _createReadyContext();
      final remote = const AppUpdateInfo(
        latestVersion: '1.1.0',
        latestBuildNumber: 2,
        releaseNotes: 'Peningkatan performa & AI Resep',
        downloadUrl: 'https://example.com/capymeal.apk',
      );
      final updater = AppUpdateController(
        service: _FakeUpdateService(remoteInfo: remote),
      );
      await updater.checkForUpdate(manual: false);
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      addTearDown(() {
        session.dispose();
        tracker.dispose();
        updater.dispose();
        sfx.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: Scaffold(
            backgroundColor: CapyColors.bgCanvas,
            body: SettingsScreen(
              sessionController: session,
              trackerController: tracker,
              updateController: updater,
              soundService: sfx,
              onEditPreferences: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Update'), findsOneWidget);
      await tester.tap(find.text('Pembaruan App'));
      await tester.pumpAndSettle();
      expect(find.text('Update Sekarang'), findsOneWidget);
    });
  });

  group('Fase 6.2 & 6.3 — 06_Scan_Lauk Mandatory URT Confirm & 07_Resep Anti-Hallucination', () {
    testWidgets('06_Scan_Lauk never logs until Simpan Log pressed and works at 360px', (
      tester,
    ) async {
      final (session, tracker) = await _createReadyContext();
      final ai = CapyMealAiService(
        client: BangunWebAiClient(apiKeys: const []),
      );
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      addTearDown(() {
        session.dispose();
        tracker.dispose();
        sfx.dispose();
      });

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
            backgroundColor: CapyColors.bgCanvas,
            body: ScanFoodScreen(
              sessionController: session,
              trackerController: tracker,
              aiService: ai,
              soundService: sfx,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pindai Cepat'));
      await tester.pumpAndSettle();

      // Must NOT auto-log before user taps Simpan Log!
      expect(tracker.logs, isEmpty);
      expect(find.text('3 item'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Log'));
      await tester.pumpAndSettle();

      expect(tracker.logs.length, 3);
      expect(tracker.logs.every((l) => l.isUserConfirmed), isTrue);
      expect(
        tracker.logs.every((l) => l.sourceType == FoodLogSource.aiCamera),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('07_Resep computes nutrition strictly from DB, ignores AI hallucinated calories & logs cleanly', (
      tester,
    ) async {
      final (session, tracker) = await _createReadyContext();
      final mockClient = BangunWebAiClient(
        apiKeys: const ['test_key'],
        post: ({
          required url,
          required headers,
          required body,
          required timeout,
        }) async {
          // Even if AI tries to include hallucinated food_item_id, only valid DB IDs pass.
          return AiHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'title': 'Tumis Telur Tempe Sehat',
                      'prep_time_min': 12,
                      'ingredients': [
                        {
                          'food_item_id': 'telur_rebus',
                          'quantity_g': 55,
                          'urt_display': '1 butir',
                        },
                        {
                          'food_item_id': 'tempe_kukus',
                          'quantity_g': 50,
                          'urt_display': '2 potong',
                        },
                        {
                          'food_item_id': 'bahan_halusinasi_999',
                          'quantity_g': 100,
                          'urt_display': '1 porsi',
                        },
                      ],
                      'steps': ['Kukus tempe dan sajikan dengan telur.'],
                    }),
                  },
                },
              ],
            }),
          );
        },
      );
      final ai = CapyMealAiService(client: mockClient);
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      addTearDown(() {
        session.dispose();
        tracker.dispose();
        sfx.dispose();
      });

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
            backgroundColor: CapyColors.bgCanvas,
            body: RecipeScreen(
              sessionController: session,
              trackerController: tracker,
              aiService: ai,
              soundService: sfx,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Racik Resep'));
      await tester.pumpAndSettle();
      expect(find.text('Tumis Telur Tempe Sehat'), findsOneWidget);

      // Verify hallucinated ingredient was dropped and exact DB total matches RecipeNutritionCalculator!
      final catalog = {for (final f in MasterSeedData.foodItems) f.id: f};
      final expectedTotals =
          const RecipeNutritionCalculator().calculateFromIngredients(
        ingredients: const [
          RecipeIngredient(
            foodItemId: 'telur_rebus',
            quantityG: 55,
            urtDisplay: '1 butir',
          ),
          RecipeIngredient(
            foodItemId: 'tempe_kukus',
            quantityG: 50,
            urtDisplay: '2 potong',
          ),
        ],
        foodCatalog: catalog,
      );
      expect(
        find.text('${expectedTotals.totalCalories.round()}'),
        findsOneWidget,
      );

      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catat Masakan'));
      await tester.pumpAndSettle();
      expect(tracker.logs, hasLength(1));
      expect(tracker.logs.first.sourceType, FoodLogSource.aiRecipe);
      expect(tester.takeException(), isNull);
    });
  });

  group('Fase 6.4 & 6.5 — 08_Kapi_Chat SFX Rule & 09_Progress Path Draw + PDF Export', () {
    testWidgets('08_Kapi_Chat plays sfx_chat_reply.mp3 strictly on AI reply and supports 1-tap inline Catat', (
      tester,
    ) async {
      final (session, tracker) = await _createReadyContext();
      final ai = CapyMealAiService(
        client: BangunWebAiClient(apiKeys: const []),
      );
      final backend = _SpySfxBackend();
      final sfx = SoundHapticService(
        backend: backend,
        lightHaptic: () async {},
      );
      addTearDown(() {
        session.dispose();
        tracker.dispose();
        sfx.dispose();
      });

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
            backgroundColor: CapyColors.bgCanvas,
            body: KapiChatScreen(
              sessionController: session,
              trackerController: tracker,
              aiService: ai,
              soundService: sfx,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(backend.played, isEmpty);

      // Send a question -> click SFX on tap, then sfx_chat_reply on AI reply!
      await tester.tap(find.text('Menu ≤ Rp15rb'));
      await tester.pumpAndSettle();

      expect(backend.played, contains(AssetPaths.sfxClick));
      expect(backend.played, contains(AssetPaths.sfxChatReply));

      // Inline Action Card Catat button logs meal directly!
      await tester.tap(find.text('Catat'));
      await tester.pumpAndSettle();
      expect(tracker.logs, hasLength(1));
      expect(find.text('Tercatat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('09_Progress renders Path Draw chart and generates valid PDF bytes at 360px', (
      tester,
    ) async {
      final (session, tracker) = await _createReadyContext();
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      Uint8List? exportedBytes;
      int? exportedRange;

      addTearDown(() {
        session.dispose();
        tracker.dispose();
        sfx.dispose();
      });

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: ProgressScreen(
            sessionController: session,
            trackerController: tracker,
            soundService: sfx,
            onBack: () {},
            onRecalibratePattern: () {},
            onSharePdf: (bytes, range) async {
              exportedBytes = bytes;
              exportedRange = range;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Progress'), findsOneWidget);
      expect(find.text('Tren 4 Minggu'), findsOneWidget);
      expect(find.text('Unduh PDF'), findsOneWidget);

      await tester.ensureVisible(find.text('Unduh PDF'));
      await tester.tap(find.text('Unduh PDF'));
      await tester.pumpAndSettle();

      expect(exportedBytes, isNotNull);
      expect(exportedRange, 30);
      // Verify standard `%PDF-` magic header!
      expect(String.fromCharCodes(exportedBytes!.take(5)), '%PDF-');
      expect(tester.takeException(), isNull);
    });
  });
}
