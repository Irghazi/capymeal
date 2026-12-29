import 'package:capymeal/core/services/sound_haptic_service.dart';
import 'package:capymeal/data/repositories/repositories.dart';
import 'package:capymeal/main.dart';
import 'package:capymeal/presentation/state/capymeal_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopSfxBackend implements SfxAudioBackend {
  final List<String> played = [];

  @override
  Future<void> playAsset(String assetPath) async {
    played.add(assetPath);
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  testWidgets('CapyMealApp boots into 01_Masuk cleanly when signed out', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final backend = _NoopSfxBackend();
    final sfx = SoundHapticService(
      backend: backend,
      lightHaptic: () async {},
      selectionHaptic: () async {},
      successHaptic: () async {},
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

    expect(find.text('CapyMeal'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata sandi'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Daftar baru'), findsOneWidget);
  });
}
