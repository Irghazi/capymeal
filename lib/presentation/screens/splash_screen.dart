import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/asset_paths.dart';
import '../../core/theme/capymeal_tokens.dart';

/// Plays `assets/splash/splashcapymeal.mp4` on cold start over solid `#F7F3EA`,
/// then invokes [onFinished] with a smooth cross-fade. Warm starts bypass video.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;
  final bool isWarmStart;

  /// Exposed for widget tests to avoid calling native platform VideoPlayer channels.
  final bool enableVideoPlayback;

  const SplashScreen({
    super.key,
    required this.onFinished,
    this.isWarmStart = false,
    this.enableVideoPlayback = true,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _controller;
  Timer? _safetyTimer;
  bool _started = false;
  bool _videoReady = false;
  bool _completed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (widget.isWarmStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _completeOnce());
      return;
    }

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion || !widget.enableVideoPlayback) {
      _safetyTimer = Timer(const Duration(milliseconds: 350), _completeOnce);
      return;
    }

    _initVideo();
    // Safety cap so splash never hangs even if a device codec fails silently.
    _safetyTimer = Timer(const Duration(milliseconds: 3400), _completeOnce);
  }

  Future<void> _initVideo() async {
    try {
      final controller = VideoPlayerController.asset(AssetPaths.splashVideo);
      _controller = controller;
      await controller.initialize();
      if (!mounted) return;

      controller.setLooping(false);
      controller.addListener(_onVideoProgress);
      setState(() => _videoReady = true);
      await controller.play();
    } catch (_) {
      // Graceful fallback: show clean static brand lockup briefly before continuing.
      _safetyTimer?.cancel();
      _safetyTimer = Timer(const Duration(milliseconds: 900), _completeOnce);
    }
  }

  void _onVideoProgress() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final dur = c.value.duration;
    if (dur > Duration.zero && c.value.position >= dur - const Duration(milliseconds: 60)) {
      _completeOnce();
    }
  }

  void _completeOnce() {
    if (_completed || !mounted) return;
    _completed = true;
    _safetyTimer?.cancel();
    widget.onFinished();
  }

  @override
  void dispose() {
    _safetyTimer?.cancel();
    _controller?.removeListener(_onVideoProgress);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CapyColors.bgCanvas,
      body: Center(
        child: _videoReady && _controller != null
            ? AspectRatio(
                aspectRatio: _controller!.value.aspectRatio,
                child: VideoPlayer(_controller!),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      AssetPaths.logo,
                      width: 108,
                      height: 108,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'CapyMeal',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
