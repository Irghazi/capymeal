import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/asset_paths.dart';

/// Abstraction over audio playback so unit/widget tests can inject a spy player.
abstract interface class SfxAudioBackend {
  Future<void> playAsset(String assetPath);
  Future<void> dispose();
}

class AudioPlayersSfxBackend implements SfxAudioBackend {
  AudioPlayersSfxBackend();

  AudioPlayer? _clickPlayer;
  AudioPlayer? _chatPlayer;

  @override
  Future<void> playAsset(String assetPath) async {
    final isChat = assetPath == AssetPaths.sfxChatReply;
    final player = isChat
        ? (_chatPlayer ??= AudioPlayer())
        : (_clickPlayer ??= AudioPlayer());
    await player.stop();
    await player.play(AssetSource(assetPath), mode: PlayerMode.lowLatency);
  }

  @override
  Future<void> dispose() async {
    await _clickPlayer?.dispose();
    await _chatPlayer?.dispose();
    _clickPlayer = null;
    _chatPlayer = null;
  }
}

/// Centralized sound-effect and haptic feedback manager bound to user settings.
///
/// - `playClick()` plays `assets/audio/sfx_click.mp3` + light haptic on UI taps.
/// - `playChatReply()` plays `assets/audio/sfx_chat_reply.mp3` strictly when Koki Kapi AI responds.
class SoundHapticService extends ChangeNotifier {
  static const String _keySoundClick = 'capy_sound_click';
  static const String _keySoundChat = 'capy_sound_chat';
  static const String _keyHaptic = 'capy_haptic_enabled';

  static SoundHapticService? _instance;
  static SoundHapticService get instance => _instance ??= SoundHapticService();

  @visibleForTesting
  static void setInstanceForTesting(SoundHapticService? override) {
    _instance = override;
  }

  final SfxAudioBackend _backend;
  final Future<void> Function()? _lightHaptic;
  final Future<void> Function()? _selectionHaptic;
  final Future<void> Function()? _successHaptic;

  bool _soundClickEnabled;
  bool _soundChatEnabled;
  bool _hapticEnabled;

  SoundHapticService({
    SfxAudioBackend? backend,
    this._soundClickEnabled = true,
    this._soundChatEnabled = true,
    this._hapticEnabled = true,
    Future<void> Function()? lightHaptic,
    Future<void> Function()? selectionHaptic,
    Future<void> Function()? successHaptic,
  })  : _backend = backend ?? AudioPlayersSfxBackend(),
        _lightHaptic = lightHaptic ?? HapticFeedback.lightImpact,
        _selectionHaptic = selectionHaptic ?? HapticFeedback.selectionClick,
        _successHaptic = successHaptic ?? HapticFeedback.mediumImpact;

  bool get soundClickEnabled => _soundClickEnabled;
  bool get soundChatEnabled => _soundChatEnabled;
  bool get hapticEnabled => _hapticEnabled;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _soundClickEnabled = prefs.getBool(_keySoundClick) ?? true;
      _soundChatEnabled = prefs.getBool(_keySoundChat) ?? true;
      _hapticEnabled = prefs.getBool(_keyHaptic) ?? true;
      notifyListeners();
    } catch (error) {
      debugPrint('SoundHapticService.init fallback defaults ($error)');
    }
  }

  Future<void> setSoundClick(bool enabled) async {
    _soundClickEnabled = enabled;
    notifyListeners();
    await _saveBool(_keySoundClick, enabled);
  }

  Future<void> setSoundChat(bool enabled) async {
    _soundChatEnabled = enabled;
    notifyListeners();
    await _saveBool(_keySoundChat, enabled);
  }

  Future<void> setHaptic(bool enabled) async {
    _hapticEnabled = enabled;
    notifyListeners();
    await _saveBool(_keyHaptic, enabled);
  }

  /// Triggered on interactive UI taps (buttons, chips, steppers, nav tabs).
  Future<void> playClick() async {
    if (_hapticEnabled) {
      await _safeRun(() => _lightHaptic!.call());
    }
    if (_soundClickEnabled) {
      await _safeRun(() => _backend.playAsset(AssetPaths.sfxClick));
    }
  }

  /// Triggered on slider ticks (e.g., Pola Pilihan live priority sliders).
  Future<void> playSelectionTick() async {
    if (_hapticEnabled) {
      await _safeRun(() => _selectionHaptic!.call());
    }
  }

  /// Triggered ONLY when Koki Kapi AI completes a chat response.
  Future<void> playChatReply() async {
    if (_soundChatEnabled) {
      await _safeRun(() => _backend.playAsset(AssetPaths.sfxChatReply));
    }
  }

  /// Triggered when daily calorie/macro goal reaches 100%.
  Future<void> playSuccess() async {
    if (_hapticEnabled) {
      await _safeRun(() => _successHaptic!.call());
    }
  }

  Future<void> _saveBool(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      // Non-fatal in headless tests without SharedPreferences mock.
    }
  }

  Future<void> _safeRun(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('SoundHapticService: $error');
    }
  }

  @override
  void dispose() {
    _backend.dispose();
    super.dispose();
  }
}
