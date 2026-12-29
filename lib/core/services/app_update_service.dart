import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../data/models/app_update_model.dart';

/// In-app Android APK updater synced with Cloud Firestore (`app_config/android`),
/// matching SmartFi Mobile's in-place update mechanism (no uninstall needed).
class AppUpdateService {
  static const MethodChannel _channel =
      MethodChannel('com.capymeal.capymeal/app_updater');
  static const String configCollection = 'app_config';
  static const String androidConfigDoc = 'android';

  http.Client? _activeClient;
  bool _isCancelled = false;

  Future<AppVersionInfo> getCurrentVersion() async {
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      if (result != null) {
        final name = (result['versionName'] as String?)?.trim();
        final build = (result['buildNumber'] as num?)?.toInt();
        if (name != null && name.isNotEmpty && build != null) {
          return AppVersionInfo(versionName: name, buildNumber: build);
        }
      }
    } catch (e) {
      debugPrint('AppUpdateService.getCurrentVersion fallback: $e');
    }
    return const AppVersionInfo(versionName: '1.0.0', buildNumber: 1);
  }

  Future<AppUpdateInfo?> fetchLatestUpdateInfo() async {
    if (Firebase.apps.isEmpty) return null;

    final docRef = FirebaseFirestore.instance
        .collection(configCollection)
        .doc(androidConfigDoc);

    DocumentSnapshot<Map<String, dynamic>> snap;
    try {
      snap = await docRef
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      snap = await docRef.get().timeout(const Duration(seconds: 5));
    }

    if (!snap.exists || snap.data() == null) return null;
    return AppUpdateInfo.fromJson(snap.data()!);
  }

  Stream<AppUpdateInfo?> watchUpdateInfo() {
    if (Firebase.apps.isEmpty) return const Stream<AppUpdateInfo?>.empty();
    return FirebaseFirestore.instance
        .collection(configCollection)
        .doc(androidConfigDoc)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return AppUpdateInfo.fromJson(snap.data()!);
    });
  }

  Future<bool> canInstallPackages() async {
    try {
      return (await _channel.invokeMethod<bool>('canInstallPackages')) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await _channel.invokeMethod('openInstallPermissionSettings');
  }

  Future<void> installApk(String filePath) async {
    await _channel.invokeMethod('installApk', {'filePath': filePath});
  }

  void cancelDownload() {
    _isCancelled = true;
    _activeClient?.close();
    _activeClient = null;
  }

  Future<String> downloadApk({
    required AppUpdateInfo updateInfo,
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    if (!updateInfo.hasValidDownloadUrl) {
      throw Exception('Tautan unduhan APK belum valid di Firebase.');
    }

    _isCancelled = false;
    final client = http.Client();
    _activeClient = client;

    final tempDir = await getTemporaryDirectory();
    final updatesDir = Directory('${tempDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    await _cleanupOldApks(updatesDir);

    final safeVer =
        updateInfo.latestVersion.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final targetPath =
        '${updatesDir.path}/capymeal_v${safeVer}_b${updateInfo.latestBuildNumber}.apk';
    final partFile = File('$targetPath.part');
    final finalFile = File(targetPath);

    IOSink? sink;
    try {
      final request =
          http.Request('GET', Uri.parse(updateInfo.downloadUrl.trim()));
      final response =
          await client.send(request).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception(
          'Gagal mengunduh APK (HTTP ${response.statusCode}). Periksa tautan di Firebase.',
        );
      }

      final totalBytes = response.contentLength ?? -1;
      var receivedBytes = 0;
      sink = partFile.openWrite();

      await for (final chunk in response.stream) {
        if (_isCancelled) throw Exception('Unduhan dibatalkan.');
        sink.add(chunk);
        receivedBytes += chunk.length;
        onProgress(receivedBytes, totalBytes);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (_isCancelled) throw Exception('Unduhan dibatalkan.');

      final length = await partFile.length();
      if (length < 1024) {
        throw Exception('File APK rusak atau terlalu kecil ($length byte).');
      }

      // Validate ZIP/APK magic header (`PK\x03\x04`) so HTML pages are rejected.
      final header = await partFile.openRead(0, 4).first;
      if (header.length < 4 ||
          header[0] != 0x50 ||
          header[1] != 0x4B ||
          header[2] != 0x03 ||
          header[3] != 0x04) {
        throw Exception(
          'Tautan bukan file APK langsung. Pastikan downloadUrl adalah direct link file .apk.',
        );
      }

      if (await finalFile.exists()) await finalFile.delete();
      await partFile.rename(finalFile.path);
      return finalFile.path;
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await partFile.exists()) await partFile.delete();
      } catch (_) {}
      rethrow;
    } finally {
      client.close();
      if (identical(_activeClient, client)) _activeClient = null;
    }
  }

  Future<void> _cleanupOldApks(Directory dir) async {
    try {
      await for (final entity in dir.list()) {
        if (entity is File &&
            (entity.path.endsWith('.apk') || entity.path.endsWith('.part'))) {
          await entity.delete();
        }
      }
    } catch (_) {}
  }
}
