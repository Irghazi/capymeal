import 'dart:io';

import 'package:capymeal/core/services/app_update_service.dart';
import 'package:capymeal/core/services/bangunweb_ai_client.dart';
import 'package:capymeal/core/services/home_widget_bridge.dart';
import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/data/models/models.dart';
import 'package:capymeal/data/repositories/repositories.dart';
import 'package:capymeal/data/services/capymeal_ai_service.dart';
import 'package:capymeal/main.dart';
import 'package:capymeal/presentation/state/app_update_controller.dart';
import 'package:capymeal/presentation/state/capymeal_session_controller.dart';
import 'package:capymeal/presentation/state/daily_tracker_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopSfxBackend implements SfxAudioBackend {
  @override
  Future<void> playAsset(String assetPath) async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Fase 7.1 — Home Screen Widget 4x2 Native Artifacts & Bridge Sync', () {
    test('All native Android Widget 4x2 files and CapyMeal launcher icons exist', () {
      const requiredFiles = [
        'android/app/src/main/kotlin/com/capymeal/capymeal/CapyMealWidgetProvider.kt',
        'android/app/src/main/res/layout/capymeal_widget_4x2.xml',
        'android/app/src/main/res/xml/capymeal_widget_info.xml',
        'android/app/src/main/res/drawable/bg_widget_shell.xml',
        'android/app/src/main/res/drawable/bg_widget_dark.xml',
        'android/app/src/main/res/drawable/progress_widget_normal.xml',
        'android/app/src/main/res/drawable/progress_widget_recovery.xml',
        'android/app/src/main/res/mipmap-mdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-hdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      ];
      for (final path in requiredFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        expect(file.lengthSync(), greaterThan(100), reason: 'Empty $path');
      }

      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('CapyMealWidgetProvider'));
      expect(manifest, contains('APPWIDGET_UPDATE'));
      expect(manifest, contains('REQUEST_INSTALL_PACKAGES'));
    });

    test('HomeWidgetBridge receives live snapshot on meal check-off and recovery trigger', () async {
      final pushed = <WidgetSnapshot>[];
      final bridge = HomeWidgetBridge(
        pushOverride: (snap) async => pushed.add(snap),
      );
      final repo = DailyTrackerRepository(
        useFirestore: false,
        widgetBridge: bridge,
      );
      final tracker = DailyTrackerController(repo: repo);
      final session = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: LocalSawRepository(),
      );
      addTearDown(() {
        tracker.dispose();
        session.dispose();
      });

      await session.signUpWithEmail(
        fullName: 'Irghazi',
        email: 'widget@capymeal.id',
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
          healthConstraints: const ['halal'],
          priorityRatings: const {'C1': 4, 'C2': 3, 'C3': 5, 'C4': 4, 'C5': 3, 'C6': 3},
        ),
      );

      final profile = session.profile!;
      await tracker.loadForProfile(profile);
      expect(pushed, isNotEmpty);

      final beforeCount = pushed.length;
      final sched = tracker.nextPendingSchedule!;
      await tracker.checkOffSchedule(profile: profile, schedule: sched);
      expect(pushed.length, greaterThan(beforeCount));
      expect(pushed.last.consumedCalories, sched.plannedCalories);
      expect(pushed.last.remainingCalories, tracker.summary!.remainingCalories);
    });
  });

  group('Fase 7.2 — Final Multi-Tab QA & Reduce Motion Across Viewports', () {
    testWidgets('Full authenticated navigation cycles all 6 nav states cleanly at 430x932 with Reduce Motion', (
      tester,
    ) async {
      final session = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: LocalSawRepository(),
      );
      await session.signUpWithEmail(
        fullName: 'Irghazi Ramadhan',
        email: 'qa@capymeal.id',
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
          healthConstraints: const ['halal', 'gerd'],
          priorityRatings: const {'C1': 4, 'C2': 3, 'C3': 5, 'C4': 4, 'C5': 3, 'C6': 4},
        ),
      );

      final tracker = DailyTrackerController(
        repo: DailyTrackerRepository(useFirestore: false),
      );
      final updater = AppUpdateController(service: AppUpdateService());
      final ai = CapyMealAiService(
        client: BangunWebAiClient(apiKeys: const []),
      );
      final sfx = SoundHapticService(
        backend: _NoopSfxBackend(),
        lightHaptic: () async {},
        selectionHaptic: () async {},
        successHaptic: () async {},
      );
      addTearDown(() {
        session.dispose();
        tracker.dispose();
        updater.dispose();
        sfx.dispose();
      });

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(430, 932),
            disableAnimations: true,
          ),
          child: CapyMealApp(
            useGoogleFonts: false,
            skipSplashVideo: true,
            controller: session,
            trackerController: tracker,
            updateController: updater,
            aiService: ai,
            soundService: sfx,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Beranda
      expect(find.text('Sisa Hari Ini'), findsOneWidget);

      // 2. Pola Pilihan
      await tester.tap(find.byIcon(Icons.bar_chart_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Pola Pilihan'), findsOneWidget);

      // 3. Scan Lauk
      await tester.tap(find.byIcon(Icons.camera_alt_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Pindai Lauk'), findsOneWidget);

      // 4. Resep (header + active nav pill both show "Resep")
      await tester.tap(find.byIcon(Icons.menu_book_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Resep'), findsWidgets);
      expect(find.text('Sisa Kuota'), findsOneWidget);

      // 5. Koki Kapi
      await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Koki Kapi'), findsOneWidget);

      // 6. Back to Beranda -> open Progress (`09_Progress`)
      await tester.tap(find.byIcon(Icons.home_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.show_chart_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Progress'), findsOneWidget);

      // 7. Back from Progress -> open Pengaturan (`10_Pengaturan`)
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Pembaruan App'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });
}
