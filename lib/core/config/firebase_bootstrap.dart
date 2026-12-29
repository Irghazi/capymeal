import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Safe Firebase initializer with Cloud Firestore offline persistence enabled.
///
/// Until `flutterfire configure` generates `lib/firebase_options.dart` and
/// native config files (`google-services.json` / `GoogleService-Info.plist`),
/// initialization degrades cleanly into local-demo mode instead of crashing.
class FirebaseBootstrap {
  static bool _isReady = false;

  static bool get isReady => _isReady;

  static Future<bool> initialize({FirebaseOptions? options}) async {
    try {
      if (Firebase.apps.isEmpty) {
        if (options != null) {
          await Firebase.initializeApp(options: options);
        } else {
          await Firebase.initializeApp();
        }
      }

      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );

      _isReady = true;
      return true;
    } catch (error) {
      // shortcut: degrades to local-demo mode when Firebase config is missing,
      // upgrade by passing DefaultFirebaseOptions.currentPlatform after flutterfire configure.
      debugPrint('FirebaseBootstrap: running in local fallback mode ($error)');
      _isReady = false;
      return false;
    }
  }
}
