import 'package:capymeal/core/services/app_update_service.dart';
import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/core/theme/capymeal_tokens.dart';
import 'package:capymeal/data/models/models.dart';
import 'package:capymeal/data/repositories/repositories.dart';
import 'package:capymeal/data/seed/master_seed_data.dart';
import 'package:capymeal/main.dart';
import 'package:capymeal/presentation/screens/home/home_screen.dart';
import 'package:capymeal/presentation/screens/settings/settings_screen.dart';
import 'package:capymeal/presentation/state/app_update_controller.dart';
import 'package:capymeal/presentation/state/capymeal_session_controller.dart';
import 'package:capymeal/presentation/state/daily_tracker_controller.dart';
import 'package:capymeal/presentation/widgets/clay_components.dart';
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

Future<CapyMealSessionController> _createOnboardedSession({
  List<String> constraints = const ['halal'],
}) async {
  final controller = CapyMealSessionController(
    authRepo: LocalAuthRepository(),
    profileRepo: LocalUserProfileRepository(),
    sawRepo: LocalSawRepository(),
  );
  await controller.signUpWithEmail(
    fullName: 'Irghazi Ramadhan',
    email: 'irghazi@capymeal.id',
    password: 'Password123!',
  );
  await controller.completeOnboarding(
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
      priorityRatings: const {'C1': 4, 'C2': 3, 'C3': 5, 'C4': 4, 'C5': 3, 'C6': 3},
    ),
  );
  return controller;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Fase 5.1 & 5.2 — DailyTrackerController, Widget Bridge & Mode Penyeimbang', () {
    test('Default schedules respect constraints, check-off updates WidgetSnapshot, and swap stays safe', () async {
      final session = await _createOnboardedSession(
        constraints: const ['halal', 'vegetarian', 'allergy_seafood'],
      );
      final repo = DailyTrackerRepository(useFirestore: false);
      final tracker = DailyTrackerController(repo: repo);
      addTearDown(() {
        session.dispose();
        tracker.dispose();
      });

      final profile = session.profile!;
      final day1 = DateTime(2026, 12, 29, 8, 0);
      await tracker.loadForProfile(profile, now: day1);

      expect(tracker.summary, isNotNull);
      for (final sched in tracker.summary!.mealSchedules) {
        if (sched.foodItemId != null) {
          final food = tracker.foodCatalog[sched.foodItemId!]!;
          expect(food.isSafeFor(profile.healthConstraints), isTrue);
        }
      }

      // Check off first schedule -> logs entry & writes SharedPreferences WidgetSnapshot.
      final first = tracker.nextPendingSchedule!;
      await tracker.checkOffSchedule(
        profile: profile,
        schedule: first,
        timestamp: day1,
      );
      expect(tracker.logs, hasLength(1));
      expect(tracker.summary!.consumedCalories, greaterThan(0));

      final widgetSnap = await repo.readWidgetSnapshot();
      expect(widgetSnap, isNotNull);
      expect(widgetSnap!.consumedCalories, first.plannedCalories);
      expect(widgetSnap.remainingCalories, tracker.summary!.remainingCalories);

      // Safe swaps for next schedule never return unsafe food.
      final second = tracker.nextPendingSchedule!;
      final swaps = tracker.getSafeSwapsForSchedule(
        second,
        profile.healthConstraints,
      );
      expect(swaps, isNotEmpty);
      for (final opt in swaps) {
        expect(opt.food.isSafeFor(profile.healthConstraints), isTrue);
      }
      await tracker.swapScheduleFood(schedule: second, option: swaps.first);
      expect(
        tracker.nextPendingSchedule!.foodItemId,
        swaps.first.food.id,
      );
    });

    test('Surplus >200 kcal activates Mode Penyeimbang and carries deduction safely to next day >= BMR', () async {
      final session = await _createOnboardedSession();
      final repo = DailyTrackerRepository(useFirestore: false);
      final tracker = DailyTrackerController(repo: repo);
      addTearDown(() {
        session.dispose();
        tracker.dispose();
      });

      final profile = session.profile!;
      final day1 = DateTime(2026, 12, 29, 19, 0);
      await tracker.loadForProfile(profile, now: day1);

      // Log high-calorie meal pushing >400 kcal over daily target.
      final nasi = MasterSeedData.foodItems.firstWhere((f) => f.id == 'nasi_putih');
      final qtyForSurplus = ((profile.targetCalories + 420) / nasi.caloriesKcal)
          .ceilToDouble();

      await tracker.logFoodItem(
        profile: profile,
        food: nasi,
        urtQuantity: qtyForSurplus,
        mealSlot: MealSlot.dinner,
        timestamp: day1,
      );

      expect(tracker.summary!.isRecoveryMode, isTrue);
      expect(tracker.activeRecoveryPlan, isNotNull);
      expect(tracker.summary!.recoveryAdjustmentKcal, lessThan(0));

      final snap = await repo.readWidgetSnapshot();
      expect(snap!.isRecoveryMode, isTrue);

      // Load Day 2 -> effective target reduced gently but never below BMR.
      final day2 = DateTime(2026, 12, 30, 8, 0);
      await tracker.loadForProfile(profile, now: day2);
      expect(tracker.summary!.isRecoveryMode, isTrue);
      expect(
        tracker.summary!.effectiveTargetCalories,
        greaterThanOrEqualTo(profile.bmr),
      );
      expect(
        tracker.summary!.effectiveTargetCalories,
        lessThan(profile.targetCalories),
      );
    });
  });

  group('Fase 5.3 — 04_Beranda Bento Tracker UI & 360px Audit', () {
    testWidgets('04_Beranda supports check-off, Tukar Lauk, and manual URT log with zero 360px overflow', (
      tester,
    ) async {
      final session = await _createOnboardedSession();
      final repo = DailyTrackerRepository(useFirestore: false);
      final tracker = DailyTrackerController(repo: repo);
      await tracker.loadForProfile(session.profile!);

      final backend = _SpySfxBackend();
      final sfx = SoundHapticService(
        backend: backend,
        lightHaptic: () async {},
        successHaptic: () async {},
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
            body: HomeScreen(
              sessionController: session,
              trackerController: tracker,
              soundService: sfx,
              onOpenPola: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Sisa Hari Ini'), findsOneWidget);
      expect(find.text('Protein'), findsOneWidget);
      expect(find.text('Karbo'), findsOneWidget);
      expect(find.text('Lemak'), findsOneWidget);
      expect(find.text('Sudah Makan'), findsOneWidget);

      // 1-tap Optimistic Check-Off.
      await tester.tap(find.text('Sudah Makan'));
      await tester.pumpAndSettle();
      expect(tracker.logs, hasLength(1));
      expect(backend.played, contains('audio/sfx_click.mp3'));

      // Tukar Lauk sheet opens and swaps next schedule.
      await tester.tap(find.text('Tukar'));
      await tester.pumpAndSettle();
      expect(find.text('Tukar Lauk Setara'), findsOneWidget);
      await tester.tap(find.textContaining('kkal').last);
      await tester.pumpAndSettle();

      // Manual URT food log via + Catat.
      await tester.ensureVisible(find.text('+ Catat'));
      await tester.tap(find.text('+ Catat'));
      await tester.pumpAndSettle();
      expect(find.text('Catat Makan Manual'), findsOneWidget);
      await tester.tap(find.text('Nasi putih'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Log'));
      await tester.pumpAndSettle();

      expect(tracker.logs, hasLength(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('Fase 5.4 — 10_Pengaturan Bento Settings & Full App Flow Audit', () {
    testWidgets('10_Pengaturan 2-col grid opens blurred modals for audio, recovery, updater & logout at 360px', (
      tester,
    ) async {
      final session = await _createOnboardedSession();
      final repo = DailyTrackerRepository(useFirestore: false);
      final tracker = DailyTrackerController(repo: repo);
      final updater = AppUpdateController(service: AppUpdateService());
      await tracker.loadForProfile(session.profile!);

      final backend = _SpySfxBackend();
      final sfx = SoundHapticService(
        backend: backend,
        lightHaptic: () async {},
      );
      addTearDown(() {
        session.dispose();
        tracker.dispose();
        updater.dispose();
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
      expect(tester.takeException(), isNull);

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Profil & Target'), findsOneWidget);
      expect(find.text('Pantangan'), findsOneWidget);
      expect(find.text('Efek Suara'), findsOneWidget);
      expect(find.text('Pengingat'), findsOneWidget);
      expect(find.text('Penyeimbang'), findsOneWidget);
      expect(find.text('Pembaruan App'), findsOneWidget);

      // Open Efek Suara modal -> toggle Suara Klik OFF -> syncs SoundHapticService & UserProfile.
      await tester.tap(find.text('Efek Suara'));
      await tester.pumpAndSettle();
      expect(find.text('Suara Klik'), findsOneWidget);
      await tester.tap(find.byType(ClayToggle).first);
      await tester.pumpAndSettle();
      expect(sfx.soundClickEnabled, isFalse);
      expect(session.profile!.settings.soundClick, isFalse);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Open Penyeimbang modal -> toggle autoRecovery OFF.
      await tester.tap(find.text('Penyeimbang'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ClayToggle).first);
      await tester.pumpAndSettle();
      expect(session.profile!.settings.autoRecovery, isFalse);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Open Keluar Akun confirmation modal -> tap Keluar -> signs out cleanly.
      await tester.ensureVisible(find.text('Keluar Akun'));
      await tester.tap(find.text('Keluar Akun'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Keluar'), findsOneWidget);
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(session.isAuthenticated, isFalse);
    });

    testWidgets('Beranda gear button opens 10_Pengaturan with Atur active on ExpandingBottomNav', (
      tester,
    ) async {
      final session = await _createOnboardedSession();
      final tracker = DailyTrackerController(
        repo: DailyTrackerRepository(useFirestore: false),
      );
      final updater = AppUpdateController(service: AppUpdateService());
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
        CapyMealApp(
          useGoogleFonts: false,
          skipSplashVideo: true,
          controller: session,
          trackerController: tracker,
          updateController: updater,
          soundService: sfx,
        ),
      );
      await tester.pumpAndSettle();

      // Starts on 04_Beranda for returning onboarded user.
      expect(find.text('Sisa Hari Ini'), findsOneWidget);

      // Tap Settings gear -> 10_Pengaturan + `Atur` pill on ExpandingBottomNav!
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Atur'), findsOneWidget);
      expect(find.text('Pembaruan App'), findsOneWidget);
    });
  });
}
