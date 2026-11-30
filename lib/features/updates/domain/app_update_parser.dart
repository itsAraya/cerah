import 'dart:convert';

import 'app_update_models.dart';

/// Parser & validator Pure Dart untuk GitHub Releases API dan pembanding SemVer.
///
/// 100% `int` murni (tanpa `double`) dan nol logging.
class AppUpdateParser {
  const AppUpdateParser._();

  static const Set<String> _allowedHosts = {
    'github.com',
    'objects.githubusercontent.com',
  };

  static final RegExp _markdownLinkRegex =
      RegExp(r'\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)');
  static final RegExp _trailingPrAttributionRegex = RegExp(
    r'\s+by\s+@[\w-]+\s+in\s+https?:\/\/\S+\s*$',
    caseSensitive: false,
  );
  static final RegExp _trailingPrNumberUrlRegex = RegExp(
    r'\s*\(#\d+\)\s*$',
  );
  static final RegExp _bareUrlRegex = RegExp(r'https?:\/\/\S+');
  static final RegExp _leadingBulletRegex =
      RegExp(r'^(?:[-*•]+|\d+[.)])\s+');
  static final RegExp _leadingHeadingRegex = RegExp(r'^#{1,6}\s+');
  static final RegExp _horizontalRuleRegex = RegExp(r'^[-*_]{3,}$');
  static final RegExp _htmlCommentRegex = RegExp(r'<!--.*?-->');
  static final RegExp _multiSpaceRegex = RegExp(r'\s{2,}');

  /// Mem-parse string versi SemVer menjadi `[major, minor, patch]` bertipe `int` murni.
  ///
  /// Mendukung prefix `v`/`V`, strip metadata build (`+1`) & pre-release (`-beta.1`),
  /// serta versi 2 segmen (`1.2` -> `[1, 2, 0]`). Mengembalikan `null` jika tidak valid.
  static List<int>? parseSemVer(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1).trim();
    }
    if (cleaned.isEmpty) return null;

    // Lepaskan build metadata (+...) dan pre-release (-...)
    final plusIndex = cleaned.indexOf('+');
    if (plusIndex >= 0) {
      cleaned = cleaned.substring(0, plusIndex);
    }
    final dashIndex = cleaned.indexOf('-');
    if (dashIndex >= 0) {
      cleaned = cleaned.substring(0, dashIndex);
    }

    cleaned = cleaned.trim();
    if (cleaned.isEmpty) return null;

    final segments = cleaned.split('.');
    if (segments.isEmpty || segments.length > 3) return null;

    final parsed = <int>[];
    for (final segment in segments) {
      if (segment.isEmpty) return null;
      // Pastikan hanya digit ASCII 0-9 (tolak tanda +/- atau huruf)
      for (var i = 0; i < segment.length; i++) {
        final code = segment.codeUnitAt(i);
        if (code < 48 || code > 57) return null;
      }
      final value = int.tryParse(segment);
      if (value == null || value < 0) return null;
      parsed.add(value);
    }

    while (parsed.length < 3) {
      parsed.add(0);
    }
    return parsed;
  }

  /// Memformat string versi menjadi bentuk ringkas `major.minor.patch` bersih.
  static String normalizeVersionName(String raw) {
    final parts = parseSemVer(raw);
    if (parts == null) {
      final trimmed = raw.trim();
      if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
        return trimmed.substring(1).trim();
      }
      return trimmed;
    }
    return '${parts[0]}.${parts[1]}.${parts[2]}';
  }

  /// Membandingkan dua versi SemVer murni menggunakan `int`:
  /// - `< 0` jika `current < latest` (tersedia update)
  /// - `0` jika sama atau salah satu tidak valid
  /// - `> 0` jika `current > latest`
  static int compareSemVer(String current, String latest) {
    final currentParts = parseSemVer(current);
    final latestParts = parseSemVer(latest);
    if (currentParts == null || latestParts == null) return 0;

    for (var i = 0; i < 3; i++) {
      if (currentParts[i] != latestParts[i]) {
        return currentParts[i] < latestParts[i] ? -1 : 1;
      }
    }
    return 0;
  }

  /// Mengembalikan `true` hanya jika `latest` secara ketat lebih baru dari `current`.
  static bool isUpdateAvailable(String current, String latest) {
    return compareSemVer(current, latest) < 0;
  }

  /// Validasi ketat URL eksternal unduhan rilis:
  /// hanya mengizinkan skema `https://` menuju domain resmi `github.com`
  /// atau `objects.githubusercontent.com` tanpa `userInfo`.
  static bool isAllowedExternalReleaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    if (uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    final host = uri.host.toLowerCase();
    return _allowedHosts.contains(host);
  }

  /// Mem-parse respons JSON dari `GET /repos/{owner}/{repo}/releases/latest`.
  ///
  /// - Menolak `draft == true` atau `prerelease == true`.
  /// - Memilih asset `.apk` (`browser_download_url`) terlebih dahulu, fallback ke `html_url`.
  /// - Memvalidasi seluruh URL terhadap whitelist domain GitHub HTTPS.
  static AppReleaseInfo? parseLatestReleaseJson(String jsonBody) {
    if (jsonBody.trim().isEmpty) return null;

    final Object? decoded;
    try {
      decoded = jsonDecode(jsonBody);
    } catch (_) {
      return null;
    }

    if (decoded is! Map<String, dynamic>) return null;

    if (decoded['draft'] == true || decoded['prerelease'] == true) {
      return null;
    }

    final rawTag = decoded['tag_name'];
    if (rawTag is! String || rawTag.trim().isEmpty) return null;
    final tagName = rawTag.trim();
    if (parseSemVer(tagName) == null) return null;

    final rawHtmlUrl = decoded['html_url'];
    if (rawHtmlUrl is! String || !isAllowedExternalReleaseUrl(rawHtmlUrl)) {
      return null;
    }
    final releasePageUrl = rawHtmlUrl.trim();

    String downloadUrl = releasePageUrl;
    final rawAssets = decoded['assets'];
    if (rawAssets is List) {
      for (final asset in rawAssets) {
        if (asset is! Map<String, dynamic>) continue;
        final name = asset['name'];
        final browserUrl = asset['browser_download_url'];
        if (name is String &&
            name.toLowerCase().endsWith('.apk') &&
            browserUrl is String &&
            isAllowedExternalReleaseUrl(browserUrl)) {
          downloadUrl = browserUrl.trim();
          break;
        }
      }
    }

    final rawName = decoded['name'];
    final releaseTitle = (rawName is String && rawName.trim().isNotEmpty)
        ? rawName.trim()
        : tagName;

    final rawBody = decoded['body'] is String ? decoded['body'] as String : '';
    final changelogLines = parseChangelogLines(rawBody);

    final rawPublished = decoded['published_at'];
    final publishedAtIso =
        (rawPublished is String && rawPublished.trim().isNotEmpty)
            ? rawPublished.trim()
            : null;

    return AppReleaseInfo(
      tagName: tagName,
      versionName: normalizeVersionName(tagName),
      releaseTitle: releaseTitle,
      changelogLines: changelogLines,
      rawBody: rawBody,
      downloadUrl: downloadUrl,
      releasePageUrl: releasePageUrl,
      publishedAtIso: publishedAtIso,
    );
  }

  /// Membersihkan body Markdown GitHub Release menjadi daftar poin ringkas
  /// yang rapi dibaca di layar HP.
  static List<String> parseChangelogLines(String rawBody) {
    if (rawBody.trim().isEmpty) return const [];

    final cleanedBody = rawBody.replaceAll(_htmlCommentRegex, '');
    final lines = cleanedBody.split(RegExp(r'\r?\n'));
    final results = <String>[];

    for (final rawLine in lines) {
      var line = rawLine.trim();
      if (line.isEmpty) continue;
      if (_horizontalRuleRegex.hasMatch(line)) continue;

      final lowerLine = line.toLowerCase();
      // Lewati baris boilerplate otomatis GitHub Release
      if (lowerLine.startsWith('**full changelog**') ||
          lowerLine.startsWith('full changelog:') ||
          lowerLine == "## what's changed" ||
          lowerLine == "### what's changed" ||
          lowerLine == "## what's new" ||
          lowerLine == "### what's new" ||
          lowerLine == '## new contributors' ||
          lowerLine == '### new contributors' ||
          lowerLine == '## changelog' ||
          lowerLine == '### changelog') {
        continue;
      }

      // Lewati heading sekunder generik tanpa konten item nyata
      if (line.startsWith('#')) {
        final headingText =
            line.replaceFirst(_leadingHeadingRegex, '').trim().toLowerCase();
        if (headingText.isEmpty ||
            headingText == "what's changed" ||
            headingText == "what's new" ||
            headingText == 'apa yang baru' ||
            headingText == 'perubahan' ||
            headingText == 'changelog') {
          continue;
        }
        line = line.replaceFirst(_leadingHeadingRegex, '').trim();
      }

      // Bersihkan bullet & penomoran di awal
      line = line.replaceFirst(_leadingBulletRegex, '').trim();

      // Ubah tautan Markdown [teks](url) -> teks
      line = line.replaceAllMapped(_markdownLinkRegex, (m) => m.group(1) ?? '');

      // Hapus atribusi otomatis "by @user in https://github.com/.../pull/12"
      line = line.replaceAll(_trailingPrAttributionRegex, '').trim();

      // Hapus nomor PR mentah "(#12)" & sisa URL mentah
      line = line.replaceAll(_trailingPrNumberUrlRegex, '').trim();
      line = line.replaceAll(_bareUrlRegex, '').trim();

      // Hapus penanda bold/code Markdown agar rapi di Text Flutter
      line = line
          .replaceAll('**', '')
          .replaceAll('__', '')
          .replaceAll('`', '')
          .replaceAll(_multiSpaceRegex, ' ')
          .trim();

      // Bersihkan tanda baca gantung di ujung
      while (line.endsWith(':') && line.length <= 2) {
        line = line.substring(0, line.length - 1).trim();
      }

      if (line.isEmpty) continue;
      results.add(line);
    }

    return List<String>.unmodifiable(results);
  }

  /// Memformat timestamp ISO-8601 `published_at` menjadi tanggal ringkas ID/EN
  /// (mis. `30 Nov 2026`).
  static String? formatPublishedDate(String? iso, {required bool isEn}) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(iso.trim());
    if (parsed == null) return null;
    final local = parsed.toLocal();

    const monthsId = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    const monthsEn = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final monthLabel =
        (isEn ? monthsEn : monthsId)[(local.month - 1).clamp(0, 11)];
    return '${local.day} $monthLabel ${local.year}';
  }
}
