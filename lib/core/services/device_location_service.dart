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

  /// Mengambil nama lokasi saat ini (mis. `"Purworejo"`, `"Wonosobo"`).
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
