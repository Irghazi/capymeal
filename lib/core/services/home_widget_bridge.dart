import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/daily_tracker_repository.dart';

/// Bridges Flutter `WidgetSnapshot` updates and deep-link actions with the
/// native Android Home Screen Widget `4x2` (`CapyMealWidgetProvider`).
class HomeWidgetBridge {
  static const MethodChannel _channel =
      MethodChannel('com.capymeal.capymeal/home_widget');

  static const String actionOpenHome = 'open_home';
  static const String actionQuickEat = 'quick_eat';
  static const String actionOpenSwap = 'open_swap';
  static const String actionOpenScan = 'open_scan';

  final Future<void> Function(WidgetSnapshot snapshot)? _pushOverride;

  HomeWidgetBridge({this._pushOverride});

  static final HomeWidgetBridge instance = HomeWidgetBridge();

  bool get _isAndroidNative => !kIsWeb && Platform.isAndroid;

  Future<void> pushSnapshot(WidgetSnapshot snapshot) async {
    if (_pushOverride != null) {
      await _pushOverride(snapshot);
      return;
    }
    if (!_isAndroidNative) return;
    try {
      await _channel
          .invokeMethod('updateWidget', snapshot.toMap())
          .timeout(const Duration(seconds: 2));
    } catch (e) {
      debugPrint('HomeWidgetBridge.pushSnapshot skipped: $e');
    }
  }

  Future<String?> consumePendingAction() async {
    if (!_isAndroidNative) return null;
    try {
      return await _channel
          .invokeMethod<String>('consumePendingAction')
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  void listenToActions(void Function(String action) onAction) {
    if (!_isAndroidNative) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is String) {
        onAction(call.arguments as String);
      }
    });
  }
}
