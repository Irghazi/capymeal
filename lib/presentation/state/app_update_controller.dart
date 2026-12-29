import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/services/app_update_service.dart';
import '../../data/models/app_update_model.dart';

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  notConfigured,
  available,
  downloading,
  needsPermission,
  readyToInstall,
  error,
}

/// ChangeNotifier coordinator for in-app Android APK updates (`app_config/android`).
class AppUpdateController extends ChangeNotifier {
  final AppUpdateService _service;

  AppUpdateStatus _status = AppUpdateStatus.idle;
  AppVersionInfo _currentVersion =
      const AppVersionInfo(versionName: '1.0.0', buildNumber: 1);
  AppUpdateInfo? _updateInfo;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _downloadedApkPath;
  String? _errorMessage;
  int? _dismissedBuildNumber;

  StreamSubscription<AppUpdateInfo?>? _configSub;
  bool _initialized = false;
  bool _disposed = false;

  AppUpdateController({AppUpdateService? service})
      : _service = service ?? AppUpdateService();

  AppUpdateStatus get status => _status;
  AppVersionInfo get currentVersion => _currentVersion;
  AppUpdateInfo? get updateInfo => _updateInfo;
  int get receivedBytes => _receivedBytes;
  int get totalBytes => _totalBytes;
  String? get downloadedApkPath => _downloadedApkPath;
  String? get errorMessage => _errorMessage;

  bool get hasUpdate =>
      _updateInfo != null && _updateInfo!.isUpdateAvailable(_currentVersion);

  bool get isForceRequired =>
      _updateInfo != null && _updateInfo!.isForceRequired(_currentVersion);

  double? get downloadProgress {
    if (_totalBytes <= 0) return null;
    return (_receivedBytes / _totalBytes).clamp(0.0, 1.0);
  }

  bool get shouldAutoPrompt {
    if (!hasUpdate || _updateInfo == null) return false;
    if (isForceRequired) return true;
    return _dismissedBuildNumber != _updateInfo!.latestBuildNumber;
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    _currentVersion = await _service.getCurrentVersion();
    _notifySafe();

    _configSub?.cancel();
    _configSub = _service.watchUpdateInfo().listen(
      _applyRemoteInfo,
      onError: (Object err) => debugPrint('watchUpdateInfo error: $err'),
    );

    await checkForUpdate(manual: false);
  }

  void _applyRemoteInfo(AppUpdateInfo? info) {
    if (_disposed || _status == AppUpdateStatus.downloading) return;

    if (info == null) {
      _status = AppUpdateStatus.notConfigured;
      _updateInfo = null;
      _errorMessage =
          'Konfigurasi pembaruan (Firestore app_config/android) belum dibuat.';
      _notifySafe();
      return;
    }

    if (!info.hasValidDownloadUrl) {
      _status = AppUpdateStatus.notConfigured;
      _updateInfo = info;
      _errorMessage =
          'Tautan unduhan APK (downloadUrl) belum diisi di Firestore app_config/android.';
      _notifySafe();
      return;
    }

    if (info.isUpdateAvailable(_currentVersion)) {
      final sameReady = _status == AppUpdateStatus.readyToInstall &&
          _updateInfo?.latestBuildNumber == info.latestBuildNumber &&
          _downloadedApkPath != null;
      _status =
          sameReady ? AppUpdateStatus.readyToInstall : AppUpdateStatus.available;
      _updateInfo = info;
      _errorMessage = null;
    } else {
      _status = AppUpdateStatus.upToDate;
      _updateInfo = info;
      _errorMessage = null;
    }
    _notifySafe();
  }

  Future<AppUpdateStatus> checkForUpdate({bool manual = false}) async {
    if (_status == AppUpdateStatus.downloading) return _status;

    _currentVersion = await _service.getCurrentVersion();
    _status = AppUpdateStatus.checking;
    _errorMessage = null;
    if (manual) _dismissedBuildNumber = null;
    _notifySafe();

    try {
      final info = await _service.fetchLatestUpdateInfo();
      _applyRemoteInfo(info);
      return _status;
    } catch (e) {
      final clean = e.toString().replaceFirst('Exception: ', '').trim();
      _status = manual ? AppUpdateStatus.error : AppUpdateStatus.idle;
      _errorMessage = manual
          ? (clean.isNotEmpty
              ? clean
              : 'Gagal memeriksa pembaruan. Periksa koneksi internetmu.')
          : null;
      _notifySafe();
      return _status;
    }
  }

  Future<void> startDownloadAndInstall() async {
    final info = _updateInfo;
    if (info == null || !info.hasValidDownloadUrl) {
      _status = AppUpdateStatus.error;
      _errorMessage = 'Tautan file APK belum diatur dengan benar di Firebase.';
      _notifySafe();
      return;
    }
    if (_status == AppUpdateStatus.downloading) return;

    _status = AppUpdateStatus.downloading;
    _receivedBytes = 0;
    _totalBytes = -1;
    _errorMessage = null;
    _downloadedApkPath = null;
    _notifySafe();

    var lastReported = 0;
    try {
      final apkPath = await _service.downloadApk(
        updateInfo: info,
        onProgress: (received, total) {
          if (_disposed) return;
          if (received - lastReported >= 65536 ||
              (total > 0 && received >= total)) {
            lastReported = received;
            _receivedBytes = received;
            _totalBytes = total;
            _notifySafe();
          }
        },
      );
      if (_disposed) return;
      _downloadedApkPath = apkPath;
      _receivedBytes = _totalBytes > 0 ? _totalBytes : _receivedBytes;
      await _triggerInstaller(apkPath);
    } catch (e) {
      if (_disposed) return;
      final msg = e.toString().replaceFirst('Exception: ', '').trim();
      if (msg.toLowerCase().contains('dibatalkan')) {
        _status = AppUpdateStatus.available;
        _receivedBytes = 0;
        _totalBytes = -1;
        _errorMessage = null;
      } else {
        _status = AppUpdateStatus.error;
        _errorMessage = msg.isNotEmpty
            ? msg
            : 'Gagal mengunduh pembaruan. Silakan coba lagi.';
      }
      _notifySafe();
    }
  }

  Future<void> _triggerInstaller(String apkPath) async {
    final allowed = await _service.canInstallPackages();
    if (_disposed) return;

    if (!allowed) {
      _status = AppUpdateStatus.needsPermission;
      _downloadedApkPath = apkPath;
      _errorMessage = null;
      _notifySafe();
      return;
    }

    _status = AppUpdateStatus.readyToInstall;
    _downloadedApkPath = apkPath;
    _errorMessage = null;
    _notifySafe();

    try {
      await _service.installApk(apkPath);
    } catch (e) {
      if (_disposed) return;
      _status = AppUpdateStatus.error;
      _errorMessage =
          'Gagal membuka installer Android: ${e.toString().replaceFirst('Exception: ', '')}';
      _notifySafe();
    }
  }

  Future<void> openInstallPermissionSettings() async {
    try {
      await _service.openInstallPermissionSettings();
    } catch (e) {
      _status = AppUpdateStatus.error;
      _errorMessage =
          'Gagal membuka pengaturan izin: ${e.toString().replaceFirst('Exception: ', '')}';
      _notifySafe();
    }
  }

  Future<void> retryInstall() async {
    final path = _downloadedApkPath;
    if (path == null) {
      await startDownloadAndInstall();
      return;
    }
    await _triggerInstaller(path);
  }

  void cancelDownload() => _service.cancelDownload();

  void dismissOptionalUpdate() {
    if (isForceRequired) return;
    _dismissedBuildNumber = _updateInfo?.latestBuildNumber;
    _notifySafe();
  }

  void _notifySafe() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _configSub?.cancel();
    _service.cancelDownload();
    super.dispose();
  }
}
