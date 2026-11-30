import 'package:flutter/foundation.dart' show listEquals;

/// Informasi rilis terbaru yang di-parse dari GitHub Releases API secara read-only.
class AppReleaseInfo {
  final String tagName;
  final String versionName;
  final String releaseTitle;
  final List<String> changelogLines;
  final String rawBody;
  final String downloadUrl;
  final String releasePageUrl;
  final String? publishedAtIso;

  const AppReleaseInfo({
    required this.tagName,
    required this.versionName,
    required this.releaseTitle,
    required this.changelogLines,
    required this.rawBody,
    required this.downloadUrl,
    required this.releasePageUrl,
    this.publishedAtIso,
  });

  bool get isDirectApkDownload => downloadUrl.toLowerCase().endsWith('.apk');

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppReleaseInfo &&
          runtimeType == other.runtimeType &&
          tagName == other.tagName &&
          versionName == other.versionName &&
          releaseTitle == other.releaseTitle &&
          listEquals(changelogLines, other.changelogLines) &&
          rawBody == other.rawBody &&
          downloadUrl == other.downloadUrl &&
          releasePageUrl == other.releasePageUrl &&
          publishedAtIso == other.publishedAtIso;

  @override
  int get hashCode =>
      tagName.hashCode ^
      versionName.hashCode ^
      releaseTitle.hashCode ^
      Object.hashAll(changelogLines) ^
      rawBody.hashCode ^
      downloadUrl.hashCode ^
      releasePageUrl.hashCode ^
      publishedAtIso.hashCode;
}

/// Status hasil pemeriksaan pembaruan aplikasi.
enum UpdateCheckStatus {
  /// Ditemukan versi rilis lebih baru yang siap diunduh.
  updateAvailable,

  /// Aplikasi sudah berada pada versi terbaru (atau belum ada rilis lebih baru).
  upToDate,

  /// Versi terbaru pernah dipilih user untuk dilewati (hanya berlaku pada auto-check).
  skipped,

  /// Auto-check ditunda karena baru saja dijalankan dalam 24 jam terakhir.
  throttled,

  /// Perangkat sedang offline, timeout, rate limit, atau respons tidak valid.
  offlineOrError,
}

/// Hasil terstruktur pemeriksaan pembaruan aplikasi.
class AppUpdateCheckResult {
  final UpdateCheckStatus status;
  final String currentVersion;
  final AppReleaseInfo? release;

  const AppUpdateCheckResult({
    required this.status,
    required this.currentVersion,
    this.release,
  });

  bool get hasAvailableUpdate =>
      status == UpdateCheckStatus.updateAvailable && release != null;
}
