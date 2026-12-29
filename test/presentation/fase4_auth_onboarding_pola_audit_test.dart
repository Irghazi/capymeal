import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/core/theme/capymeal_tokens.dart';
import 'package:capymeal/data/models/models.dart';
import 'package:capymeal/data/repositories/repositories.dart';
import 'package:capymeal/main.dart';
import 'package:capymeal/presentation/screens/auth/login_screen.dart';
import 'package:capymeal/presentation/screens/auth/register_screen.dart';
import 'package:capymeal/presentation/screens/onboarding/preferences_screen.dart';
import 'package:capymeal/presentation/screens/pattern/pattern_choice_screen.dart';
import 'package:capymeal/presentation/state/capymeal_session_controller.dart';
import 'package:capymeal/presentation/widgets/expanding_bottom_nav.dart';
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Fase 4.1 — AuthRepository & PasswordStrength', () {
    test('LocalAuthRepository signUp, signOut, signIn & validation errors', () async {
      final repo = LocalAuthRepository();

      await expectLater(
        repo.signUpWithEmail(
          fullName: 'A',
          email: 'bad',
          password: '123',
        ),
        throwsA(isA<AuthFailure>()),
      );

      final created = await repo.signUpWithEmail(
        fullName: 'Irghazi Ramadhan',
        email: 'irghazi@capymeal.id',
        password: 'Password123!',
      );
      expect(created.isNewUser, isTrue);
      expect((await repo.getCurrentUser())?.uid, created.uid);

      // Duplicate email rejected.
      await expectLater(
        repo.signUpWithEmail(
          fullName: 'Irghazi',
          email: 'irghazi@capymeal.id',
          password: 'Password123!',
        ),
        throwsA(isA<AuthFailure>()),
      );

      await repo.signOut();
      expect(await repo.getCurrentUser(), isNull);

      // Wrong password rejected.
      await expectLater(
        repo.signInWithEmail(
          email: 'irghazi@capymeal.id',
          password: 'WrongPassword1',
        ),
        throwsA(isA<AuthFailure>()),
      );

      final loggedIn = await repo.signInWithEmail(
        email: 'irghazi@capymeal.id',
        password: 'Password123!',
      );
      expect(loggedIn.uid, created.uid);
      expect(loggedIn.isNewUser, isFalse);
    });

    test('PasswordStrength classifies weak to strong accurately', () {
      expect(PasswordStrength.evaluate('').score, 0);
      expect(PasswordStrength.evaluate('abcdef').label, 'Lemah');
      expect(PasswordStrength.evaluate('abcdefgh1').label, 'Cukup');
      expect(PasswordStrength.evaluate('Abcdefgh1').label, 'Sedang');
      expect(PasswordStrength.evaluate('Abcdefgh1!').label, 'Kuat');
    });

    testWidgets('RegisterScreen validates inputs and updates 4-segment strength live', (
      tester,
    ) async {
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      final controller = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: LocalSawRepository(),
      );
      addTearDown(() {
        sfx.dispose();
        controller.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: RegisterScreen(
            controller: controller,
            soundService: sfx,
            onNavigateLogin: () {},
          ),
        ),
      );

      expect(find.text('Nama'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Kata sandi'), findsOneWidget);
      expect(find.text('Ulangi kata sandi'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(2), 'CapyMeal2026!');
      await tester.pump();
      expect(find.text('Kuat'), findsOneWidget);

      // Submit empty name/email -> shows inline errors.
      await tester.tap(find.widgetWithText(GestureDetector, 'Buat Akun').first);
      await tester.pump();
      expect(find.text('Nama minimal 2 karakter'), findsOneWidget);
      expect(find.text('Masukkan email yang valid'), findsOneWidget);
    });

    testWidgets('LoginScreen shows visible labels, Lupa? sheet, and Lihat toggle', (
      tester,
    ) async {
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      final controller = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: LocalSawRepository(),
      );
      addTearDown(() {
        sfx.dispose();
        controller.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: LoginScreen(
            controller: controller,
            soundService: sfx,
            onNavigateRegister: () {},
          ),
        ),
      );

      expect(find.text('Lihat'), findsOneWidget);
      await tester.tap(find.text('Lihat'));
      await tester.pump();
      expect(find.text('Tutup'), findsOneWidget);

      await tester.tap(find.text('Lupa?'));
      await tester.pumpAndSettle();
      expect(find.text('Atur ulang kata sandi'), findsOneWidget);
    });
  });

  group('Fase 4.2 — 03_Preferensi Onboarding & Guardrails', () {
    testWidgets('Step 1 triggers human-friendly medical guardrail (>1.0 kg/wk) without BMR jargon', (
      tester,
    ) async {
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      final controller = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: LocalSawRepository(),
      );
      await controller.signUpWithEmail(
        fullName: 'Irghazi',
        email: 'irghazi@capymeal.id',
        password: 'Password123!',
      );
      addTearDown(() {
        sfx.dispose();
        controller.dispose();
      });

      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: CapyMealTheme.light(useGoogleFonts: false),
          home: PreferencesScreen(
            controller: controller,
            soundService: sfx,
            onCompleted: () => completed = true,
          ),
        ),
      );

      expect(find.text('1 / 4'), findsOneWidget);

      // Select extreme pace 1.2 kg/mgg -> guardrail appears.
      await tester.ensureVisible(find.text('1.2 kg/mgg'));
      await tester.tap(find.text('1.2 kg/mgg'));
      await tester.pumpAndSettle();
      expect(find.textContaining('batas aman maksimal 1.0 kg/minggu'), findsOneWidget);
      expect(find.textContaining('BMR'), findsNothing);

      // Navigate Step 1 -> 2 -> 3 -> 4 -> Temukan Polaku.
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 4'), findsOneWidget);

      await tester.tap(find.text('GERD'));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 4'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('4 / 4'), findsOneWidget);
      expect(find.text('Target Harian'), findsOneWidget);
      expect(find.text('Temukan Polaku'), findsOneWidget);

      await tester.tap(find.text('Temukan Polaku'));
      await tester.pumpAndSettle();

      expect(completed, isTrue);
      expect(controller.profile, isNotNull);
      expect(controller.profile!.healthConstraints, contains('gerd'));
      expect(controller.evaluationHistory, hasLength(1));
    });
  });

  group('Fase 4.3 & 4.4 — SawRepository Audit & 05_Pola_Pilihan Live FLIP Re-ranking', () {
    testWidgets('05_Pola_Pilihan renders hero, filtered accordion, 6 bars, live sliders & Riwayat at 360px', (
      tester,
    ) async {
      var selectionTicks = 0;
      final backend = _SpySfxBackend();
      final sfx = SoundHapticService(
        backend: backend,
        lightHaptic: () async {},
        selectionHaptic: () async => selectionTicks++,
      );
      final sawRepo = LocalSawRepository();
      final controller = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: sawRepo,
      );
      await controller.signUpWithEmail(
        fullName: 'Irghazi',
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
          healthConstraints: const ['gerd', 'vegetarian'],
          priorityRatings: const {
            'C1': 4,
            'C2': 3,
            'C3': 5,
            'C4': 4,
            'C5': 3,
            'C6': 4,
          },
        ),
      );
      addTearDown(() {
        sfx.dispose();
        controller.dispose();
      });

      // Strict narrow mobile viewport check (360px).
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
            body: PatternChoiceScreen(
              controller: controller,
              soundService: sfx,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 6 clean criteria labels visible without SAW jargon.
      expect(find.text('Pola Pilihan'), findsOneWidget);
      expect(find.text('Kecocokan'), findsOneWidget);
      for (final label in const [
        'Kalori',
        'Makro',
        'Budget',
        'Bahan',
        'Rutinitas',
        'Lambung',
      ]) {
        expect(find.text(label), findsWidgets);
      }

      // Filtered count badge (`2 disaring` for GERD + Vegetarian: Tinggi Protein & Rendah Karbo).
      expect(find.text('2 disaring'), findsOneWidget);
      await tester.tap(find.text('2 disaring'));
      await tester.pumpAndSettle();
      expect(find.text('Pola Disaring Demi Keamanan'), findsOneWidget);
      expect(find.textContaining('GERD'), findsOneWidget);
      expect(find.textContaining('Vegetarian'), findsWidgets);

      // Simulate dragging Budget slider -> live recalculation + selection haptic tick.
      final budgetSlider = find.byKey(const ValueKey('slider_budget'));
      await tester.ensureVisible(budgetSlider);
      await tester.drag(budgetSlider, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(selectionTicks, greaterThan(0));
      expect(controller.hasUnsavedSimulation, isTrue);

      // Save adjusted weights to SawRepository audit trail.
      final saveBtn = find.textContaining('Simpan Penyesuaian');
      if (saveBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
      } else {
        final activateBtn = find.textContaining('Aktifkan ');
        await tester.ensureVisible(activateBtn);
        await tester.tap(activateBtn);
      }
      await tester.pumpAndSettle();
      expect(controller.evaluationHistory.length, 2);

      // Tap #2 runner-up card -> focuses that pattern and reveals Aktifkan button.
      await tester.scrollUntilVisible(
        find.text('#2'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('#2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Aktifkan '), findsOneWidget);

      // Scroll back to top header and open Riwayat bottom sheet.
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Pilihan Pola'), findsOneWidget);
      expect(find.text('2 catatan'), findsOneWidget);
    });
  });

  group('Fase 4.5 — End-to-End Flow (Masuk -> Daftar -> Preferensi -> Pola Pilihan)', () {
    testWidgets('Full new-user journey lands directly on 05_Pola_Pilihan with ExpandingBottomNav', (
      tester,
    ) async {
      final sfx = SoundHapticService(
        backend: _SpySfxBackend(),
        lightHaptic: () async {},
      );
      final controller = CapyMealSessionController(
        authRepo: LocalAuthRepository(),
        profileRepo: LocalUserProfileRepository(),
        sawRepo: LocalSawRepository(),
      );
      addTearDown(() {
        sfx.dispose();
        controller.dispose();
      });

      await tester.pumpWidget(
        CapyMealApp(
          useGoogleFonts: false,
          skipSplashVideo: true,
          controller: controller,
          soundService: sfx,
        ),
      );
      await tester.pumpAndSettle();

      // 01_Masuk -> tap Daftar baru -> 02_Daftar.
      await tester.tap(find.text('Daftar baru'));
      await tester.pumpAndSettle();
      expect(find.text('Buat Akun'), findsWidgets);

      // Fill register form and submit.
      await tester.enterText(find.byType(TextField).at(0), 'Irghazi Ramadhan');
      await tester.enterText(find.byType(TextField).at(1), 'baru@capymeal.id');
      await tester.enterText(find.byType(TextField).at(2), 'CapyMeal2026!');
      await tester.enterText(find.byType(TextField).at(3), 'CapyMeal2026!');
      await tester.pump();

      await tester.ensureVisible(find.text('Buat Akun').last);
      await tester.tap(find.text('Buat Akun').last);
      await tester.pumpAndSettle();

      // Automatically routed to 03_Preferensi.
      expect(find.text('1 / 4'), findsOneWidget);
      expect(find.text('Profil Tubuhmu'), findsOneWidget);

      // Tap Lewati -> automatically routed to 05_Pola_Pilihan with Pola tab active.
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(find.text('Pola Pilihan'), findsOneWidget);
      expect(find.byType(ExpandingBottomNav), findsOneWidget);
      expect(find.text('Pola'), findsOneWidget);
    });
  });
}
