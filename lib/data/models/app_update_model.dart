import 'package:cloud_firestore/cloud_firestore.dart';

/// Installed app version metadata read from Android PackageInfo.
class AppVersionInfo {
  final String versionName;
  final int buildNumber;

  const AppVersionInfo({
    required this.versionName,
    required this.buildNumber,
  });

  String get displayLabel => 'v$versionName (Build $buildNumber)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppVersionInfo &&
          other.versionName == versionName &&
          other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(versionName, buildNumber);
}

/// Release metadata stored in Cloud Firestore (`app_config/android`).
class AppUpdateInfo {
  final String latestVersion;
  final int latestBuildNumber;
  final int minSupportedBuildNumber;
  final bool forceUpdate;
  final String releaseNotes;
  final String downloadUrl;
  final DateTime? updatedAt;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuildNumber,
    this.minSupportedBuildNumber = 1,
    this.forceUpdate = false,
    this.releaseNotes = '',
    required this.downloadUrl,
    this.updatedAt,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    int parseInt(dynamic value, int fallback) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value.trim()) ?? fallback;
      return fallback;
    }

    final rawVersion = (json['latestVersion'] ?? json['latest_version'] ?? '')
        .toString()
        .trim();
    return AppUpdateInfo(
      latestVersion: rawVersion.isNotEmpty ? rawVersion : '1.0.0',
      latestBuildNumber:
          parseInt(json['latestBuildNumber'] ?? json['latest_build_number'], 1),
      minSupportedBuildNumber: parseInt(
        json['minSupportedBuildNumber'] ?? json['min_supported_build_number'],
        1,
      ),
      forceUpdate: (json['forceUpdate'] ?? json['force_update']) == true,
      releaseNotes:
          (json['releaseNotes'] ?? json['release_notes'] ?? '').toString().trim(),
      downloadUrl:
          (json['downloadUrl'] ?? json['download_url'] ?? '').toString().trim(),
      updatedAt: parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }

  bool get hasValidDownloadUrl {
    final uri = Uri.tryParse(downloadUrl.trim());
    return uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  static int compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();

    final pa = parts(a);
    final pb = parts(b);
    final maxLen = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  bool isUpdateAvailable(AppVersionInfo current) {
    if (!hasValidDownloadUrl) return false;
    if (latestBuildNumber > current.buildNumber) return true;
    return latestBuildNumber == current.buildNumber &&
        compareVersions(latestVersion, current.versionName) > 0;
  }

  bool isForceRequired(AppVersionInfo current) {
    if (!isUpdateAvailable(current)) return false;
    return forceUpdate || current.buildNumber < minSupportedBuildNumber;
  }
}
