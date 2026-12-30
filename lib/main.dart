import 'package:material_ui/material_ui.dart';

import 'core/config/firebase_bootstrap.dart';
import 'core/services/home_widget_bridge.dart';
import 'core/services/reminder_service.dart';
import 'core/services/sound_haptic_service.dart';
import 'core/theme/capymeal_tokens.dart';
import 'data/services/capymeal_ai_service.dart';
import 'data/services/open_dataset_service.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/register_screen.dart';
import 'presentation/screens/chat/kapi_chat_screen.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/onboarding/preferences_screen.dart';
import 'presentation/screens/pattern/pattern_choice_screen.dart';
import 'presentation/screens/progress/progress_screen.dart';
import 'presentation/screens/recipe/recipe_screen.dart';
import 'presentation/screens/scan/scan_food_screen.dart';
import 'presentation/screens/settings/settings_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/state/app_update_controller.dart';
import 'presentation/state/capymeal_session_controller.dart';
import 'presentation/state/daily_tracker_controller.dart';
import 'presentation/widgets/app_update_modal.dart';
import 'presentation/widgets/expanding_bottom_nav.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await OpenDatasetService.instance.init();
  await FirebaseBootstrap.initialize();
  await SoundHapticService.instance.init();
  await ReminderService.instance.init();
  runApp(const CapyMealApp());
}

class CapyMealApp extends StatelessWidget {
  final bool useGoogleFonts;
  final bool skipSplashVideo;
  final CapyMealSessionController? controller;
  final DailyTrackerController? trackerController;
  final AppUpdateController? updateController;
  final CapyMealAiService? aiService;
  final SoundHapticService? soundService;

  const CapyMealApp({
    super.key,
    this.useGoogleFonts = true,
    this.skipSplashVideo = false,
    this.controller,
    this.trackerController,
    this.updateController,
    this.aiService,
    this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CapyMeal',
      debugShowCheckedModeBanner: false,
      theme: CapyMealTheme.light(useGoogleFonts: useGoogleFonts),
      home: _CapyMealRoot(
        skipSplashVideo: skipSplashVideo,
        externalController: controller,
        externalTracker: trackerController,
        externalUpdater: updateController,
        externalAiService: aiService,
        soundService: soundService,
      ),
    );
  }
}

class _CapyMealRoot extends StatefulWidget {
  final bool skipSplashVideo;
  final CapyMealSessionController? externalController;
  final DailyTrackerController? externalTracker;
  final AppUpdateController? externalUpdater;
  final CapyMealAiService? externalAiService;
  final SoundHapticService? soundService;

  const _CapyMealRoot({
    required this.skipSplashVideo,
    this.externalController,
    this.externalTracker,
    this.externalUpdater,
    this.externalAiService,
    this.soundService,
  });

  @override
  State<_CapyMealRoot> createState() => _CapyMealRootState();
}

class _CapyMealRootState extends State<_CapyMealRoot> {
  late final CapyMealSessionController _controller;
  late final DailyTrackerController _tracker;
  late final AppUpdateController _updater;
  late final CapyMealAiService _aiService;
  late final bool _ownsController;
  late final bool _ownsTracker;
  late final bool _ownsUpdater;

  bool _splashDone = false;
  bool _showRegister = false;
  bool _editingPreferences = false;
  bool _showProgress = false;
  bool _updatePromptShown = false;
  CapyNavTab _activeTab = CapyNavTab.beranda;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.externalController == null;
    _ownsTracker = widget.externalTracker == null;
    _ownsUpdater = widget.externalUpdater == null;

    _controller =
        widget.externalController ?? CapyMealSessionController.createDefault();
    _tracker = widget.externalTracker ?? DailyTrackerController();
    _updater = widget.externalUpdater ?? AppUpdateController();
    _aiService = widget.externalAiService ?? CapyMealAiService();

    _splashDone = widget.skipSplashVideo;
    _controller.addListener(_syncTracker);
    _updater.addListener(_maybeShowAutoUpdatePrompt);
    HomeWidgetBridge.instance.listenToActions(_handleWidgetAction);
    _controller.restoreSession().then((_) async {
      final pending = await HomeWidgetBridge.instance.consumePendingAction();
      if (pending != null) _handleWidgetAction(pending);
    });
    if (_ownsUpdater) {
      _updater.init();
    }
  }

  Future<void> _handleWidgetAction(String action) async {
    if (!mounted) return;
    switch (action) {
      case HomeWidgetBridge.actionOpenScan:
        setState(() {
          _showProgress = false;
          _activeTab = CapyNavTab.scan;
        });
      case HomeWidgetBridge.actionQuickEat:
        setState(() {
          _showProgress = false;
          _activeTab = CapyNavTab.beranda;
        });
        final profile = _controller.profile;
        if (profile != null) {
          await _tracker.loadForProfile(profile);
          final next = _tracker.nextPendingSchedule;
          if (next != null) {
            await _tracker.checkOffSchedule(profile: profile, schedule: next);
          }
        }
      case HomeWidgetBridge.actionOpenSwap:
      case HomeWidgetBridge.actionOpenHome:
        setState(() {
          _showProgress = false;
          _activeTab = CapyNavTab.beranda;
        });
    }
  }

  void _syncTracker() {
    final profile = _controller.profile;
    if (profile != null) {
      _tracker.loadForProfile(profile);
      ReminderService.instance.syncMealReminders(profile.settings.reminders);
    } else if (!_controller.isAuthenticated) {
      _tracker.clear();
    }
  }

  void _maybeShowAutoUpdatePrompt() {
    if (!mounted || !_splashDone || _updatePromptShown) return;
    if (!_updater.shouldAutoPrompt) return;
    _updatePromptShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppUpdateModal.show(
        context,
        controller: _updater,
        soundService: widget.soundService,
      );
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_syncTracker);
    _updater.removeListener(_maybeShowAutoUpdatePrompt);
    if (_ownsController) _controller.dispose();
    if (_ownsTracker) _tracker.dispose();
    if (_ownsUpdater) _updater.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fadeDuration = CapyMotion.resolve(context, CapyMotion.nav);

    return AnimatedSwitcher(
      duration: fadeDuration,
      child: !_splashDone
          ? SplashScreen(
              key: const ValueKey('splash'),
              onFinished: () {
                setState(() => _splashDone = true);
                _maybeShowAutoUpdatePrompt();
              },
            )
          : AnimatedBuilder(
              key: const ValueKey('app_router'),
              animation: _controller,
              builder: (context, _) {
                if (_controller.isRestoring) {
                  return const Scaffold(
                    backgroundColor: CapyColors.bgCanvas,
                    body: Center(
                      child: CircularProgressIndicator(
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  );
                }

                if (!_controller.isAuthenticated) {
                  return AnimatedSwitcher(
                    duration: fadeDuration,
                    child: _showRegister
                        ? RegisterScreen(
                            key: const ValueKey('register'),
                            controller: _controller,
                            soundService: widget.soundService,
                            onNavigateLogin: () =>
                                setState(() => _showRegister = false),
                          )
                        : LoginScreen(
                            key: const ValueKey('login'),
                            controller: _controller,
                            soundService: widget.soundService,
                            onNavigateRegister: () =>
                                setState(() => _showRegister = true),
                          ),
                  );
                }

                if (_controller.needsOnboarding || _editingPreferences) {
                  return PreferencesScreen(
                    key: const ValueKey('onboarding'),
                    controller: _controller,
                    soundService: widget.soundService,
                    onExit: _editingPreferences
                        ? () => setState(() => _editingPreferences = false)
                        : null,
                    onCompleted: () => setState(() {
                      _editingPreferences = false;
                      _activeTab = CapyNavTab.pola;
                    }),
                  );
                }

                if (_showProgress) {
                  return ProgressScreen(
                    key: const ValueKey('progress'),
                    sessionController: _controller,
                    trackerController: _tracker,
                    soundService: widget.soundService,
                    onBack: () => setState(() => _showProgress = false),
                    onRecalibratePattern: () => setState(() {
                      _showProgress = false;
                      _activeTab = CapyNavTab.pola;
                    }),
                  );
                }

                return _MainNavigationShell(
                  key: const ValueKey('main_shell'),
                  controller: _controller,
                  tracker: _tracker,
                  updater: _updater,
                  aiService: _aiService,
                  activeTab: _activeTab,
                  soundService: widget.soundService,
                  onSelectTab: (next) => setState(() => _activeTab = next),
                  onOpenProgress: () => setState(() => _showProgress = true),
                  onEditPreferences: () =>
                      setState(() => _editingPreferences = true),
                );
              },
            ),
    );
  }
}

class _MainNavigationShell extends StatelessWidget {
  final CapyMealSessionController controller;
  final DailyTrackerController tracker;
  final AppUpdateController updater;
  final CapyMealAiService aiService;
  final CapyNavTab activeTab;
  final ValueChanged<CapyNavTab> onSelectTab;
  final VoidCallback onOpenProgress;
  final VoidCallback onEditPreferences;
  final SoundHapticService? soundService;

  const _MainNavigationShell({
    super.key,
    required this.controller,
    required this.tracker,
    required this.updater,
    required this.aiService,
    required this.activeTab,
    required this.onSelectTab,
    required this.onOpenProgress,
    required this.onEditPreferences,
    this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    final body = switch (activeTab) {
      CapyNavTab.beranda => HomeScreen(
          sessionController: controller,
          trackerController: tracker,
          soundService: soundService,
          onOpenPola: () => onSelectTab(CapyNavTab.pola),
          onOpenSettings: () => onSelectTab(CapyNavTab.atur),
          onOpenProgress: onOpenProgress,
        ),
      CapyNavTab.pola => PatternChoiceScreen(
          controller: controller,
          soundService: soundService,
        ),
      CapyNavTab.scan => ScanFoodScreen(
          sessionController: controller,
          trackerController: tracker,
          aiService: aiService,
          soundService: soundService,
          onSavedNavigateHome: () => onSelectTab(CapyNavTab.beranda),
        ),
      CapyNavTab.resep => RecipeScreen(
          sessionController: controller,
          trackerController: tracker,
          aiService: aiService,
          soundService: soundService,
        ),
      CapyNavTab.kapi => KapiChatScreen(
          sessionController: controller,
          trackerController: tracker,
          aiService: aiService,
          soundService: soundService,
        ),
      CapyNavTab.atur => SettingsScreen(
          sessionController: controller,
          trackerController: tracker,
          updateController: updater,
          soundService: soundService,
          onEditPreferences: onEditPreferences,
        ),
    };

    return Scaffold(
      backgroundColor: CapyColors.bgCanvas,
      extendBody: true,
      body: body,
      bottomNavigationBar: ExpandingBottomNav(
        activeTab: activeTab,
        soundService: soundService,
        onSelect: onSelectTab,
      ),
    );
  }
}
