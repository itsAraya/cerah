import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

enum DeviceLocationStatus {
  success,
  permissionDenied,
  unavailable,
  unsupportedPlatform,
}

class DeviceLocationResult {
  final DeviceLocationStatus status;
  final String? locationName;

  const DeviceLocationResult({
    required this.status,
    this.locationName,
  });

  bool get hasLocation =>
      status == DeviceLocationStatus.success &&
      locationName != null &&
      locationName!.trim().isNotEmpty;
}

typedef LocationFetchOverride = Future<DeviceLocationResult> Function({
  required bool requestPermission,
});

/// Service lintas-platform untuk membaca nama lokasi kota/kabupaten saat ini
/// dari GPS + Geocoder native Android (`MethodChannel('com.cerah.app/location')`).
///
/// Seluruh pemanggilan native dibungkus guard `if (!kIsWeb && Platform.isAndroid)`
/// agar Desktop (Linux/Windows/macOS) tetap dapat di-compile & dijalankan mulus.
class DeviceLocationService {
  static const MethodChannel _channel = MethodChannel('com.cerah.app/location');

  final bool? debugIsAndroidOverride;
  final LocationFetchOverride? customFetcher;
  final Future<bool> Function()? customHasPermissionChecker;

  const DeviceLocationService({
    this.debugIsAndroidOverride,
    this.customFetcher,
    this.customHasPermissionChecker,
  });

  bool get isAndroidSupported =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Mengecek tanpa popup apakah izin lokasi Android sudah pernah diberikan.
  Future<bool> hasLocationPermission() async {
    if (customHasPermissionChecker != null) {
      return await customHasPermissionChecker!();
    }
    if (!isAndroidSupported) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('hasLocationPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static final RegExp _adminPrefixRegex = RegExp(
    r'^(Kabupaten|Kab\.|Kota Administrasi|Kota|Kecamatan|Kec\.|Kelurahan|Kel\.|Desa|Kalurahan)\s+',
    caseSensitive: false,
  );
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');
  static final RegExp _rtRwRegex = RegExp(
    r'^(RT|RW)\s*\d+.*$',
    caseSensitive: false,
  );

  static String? _cleanAdminAreaPart(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final cleaned = trimmed.replaceFirst(_adminPrefixRegex, '').trim();
    final candidate = cleaned.isNotEmpty ? cleaned : trimmed;
    if (_digitsOnlyRegex.hasMatch(candidate) || _rtRwRegex.hasMatch(candidate)) {
      return null;
    }
    return candidate;
  }

  /// Memformat komponen alamat Geocoder menjadi label ringkas & spesifik
  /// berpola `"<Kabupaten/Kota>, <Kelurahan/Desa atau Kecamatan>"`
  /// (mis. `"Sleman, Condongcatur"` atau `"Purworejo, Kutoarjo"`).
  static String? formatLocationLabel({
    String? subAdminArea,
    String? locality,
    String? subLocality,
    String? adminArea,
  }) {
    final cityOrRegency = _cleanAdminAreaPart(subAdminArea);
    final district = _cleanAdminAreaPart(locality);
    final subDistrict = _cleanAdminAreaPart(subLocality);
    final province = _cleanAdminAreaPart(adminArea);

    final primary = cityOrRegency ?? district ?? subDistrict ?? province;
    if (primary == null) return null;

    String? specific;
    for (final candidate in <String?>[subDistrict, district]) {
      if (candidate != null &&
          candidate.toLowerCase() != primary.toLowerCase()) {
        specific = candidate;
        break;
      }
    }

    return specific != null ? '$primary, $specific' : primary;
  }

  /// Mengambil nama lokasi saat ini (mis. `"Sleman, Condongcatur"`).
  /// Jika [requestPermission] false, hanya mengambil jika izin sudah aktif
  /// (cocok untuk silent auto-fill saat membuka form transaksi).
  Future<DeviceLocationResult> fetchCurrentLocationName({
    bool requestPermission = true,
  }) async {
    if (customFetcher != null) {
      return await customFetcher!(requestPermission: requestPermission);
    }
    if (!isAndroidSupported) {
      return const DeviceLocationResult(
        status: DeviceLocationStatus.unsupportedPlatform,
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getCurrentLocationName',
        <String, dynamic>{'requestPermission': requestPermission},
      );
      if (raw == null) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.unavailable,
        );
      }

      final statusStr = (raw['status'] as String?) ?? 'unavailable';
      final name = (raw['locationName'] as String?)?.trim();

      switch (statusStr) {
        case 'success':
          if (name != null && name.isNotEmpty) {
            return DeviceLocationResult(
              status: DeviceLocationStatus.success,
              locationName: name,
            );
          }
          return const DeviceLocationResult(
            status: DeviceLocationStatus.unavailable,
          );
        case 'permission_denied':
          return const DeviceLocationResult(
            status: DeviceLocationStatus.permissionDenied,
          );
        default:
          return const DeviceLocationResult(
            status: DeviceLocationStatus.unavailable,
          );
      }
    } on MissingPluginException {
      return const DeviceLocationResult(
        status: DeviceLocationStatus.unsupportedPlatform,
      );
    } on PlatformException {
      return const DeviceLocationResult(
        status: DeviceLocationStatus.unavailable,
      );
    } catch (_) {
      return const DeviceLocationResult(
        status: DeviceLocationStatus.unavailable,
      );
    }
  }
}
