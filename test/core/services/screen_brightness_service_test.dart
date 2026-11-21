import 'package:cerah/core/services/screen_brightness_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const brightnessChannel = MethodChannel(ScreenBrightnessService.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(brightnessChannel, null);
  });

  group('ScreenBrightnessService Unit Tests', () {
    test(
      'Guard non-Android mengembalikan false tanpa pernah memanggil MethodChannel',
      () async {
        var channelInvoked = false;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(brightnessChannel, (_) async {
          channelInvoked = true;
          return true;
        });

        const desktopService = ScreenBrightnessService(
          debugIsAndroidOverride: false,
        );

        expect(desktopService.isAndroidPlatform, isFalse);
        expect(await desktopService.boostForQris(), isFalse);
        expect(await desktopService.setBrightness(0.8), isFalse);
        expect(await desktopService.restoreBrightness(), isFalse);
        expect(channelInvoked, isFalse);
      },
    );

    test(
      'Mode Android memanggil setBrightness (clamped 0.0-1.0, menolak NaN) dan resetBrightness',
      () async {
        final recordedCalls = <(String, Object?)>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(brightnessChannel, (call) async {
          recordedCalls.add((call.method, call.arguments));
          return true;
        });

        const androidService = ScreenBrightnessService(
          debugIsAndroidOverride: true,
        );

        expect(androidService.isAndroidPlatform, isTrue);
        expect(await androidService.boostForQris(), isTrue);
        expect(await androidService.setBrightness(1.7), isTrue);
        expect(await androidService.setBrightness(-0.5), isTrue);
        expect(await androidService.setBrightness(double.nan), isFalse);
        expect(await androidService.restoreBrightness(), isTrue);

        expect(recordedCalls.length, equals(4));
        expect(recordedCalls[0].$1, equals('setBrightness'));
        expect(
          (recordedCalls[0].$2! as Map<Object?, Object?>)['brightness'],
          equals(1.0),
        );
        expect(
          (recordedCalls[1].$2! as Map<Object?, Object?>)['brightness'],
          equals(1.0),
        );
        expect(
          (recordedCalls[2].$2! as Map<Object?, Object?>)['brightness'],
          equals(0.0),
        );
        expect(recordedCalls[3].$1, equals('resetBrightness'));
      },
    );

    test(
      'Menangani MissingPluginException dan PlatformException secara aman tanpa crash',
      () async {
        const customChannel = MethodChannel('com.cerah.app/unregistered_test');
        const unimplementedService = ScreenBrightnessService(
          channel: customChannel,
          debugIsAndroidOverride: true,
        );
        expect(await unimplementedService.boostForQris(), isFalse);
        expect(await unimplementedService.restoreBrightness(), isFalse);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(brightnessChannel, (_) async {
          throw PlatformException(code: 'ERR', message: 'Window unavailable');
        });

        const failingService = ScreenBrightnessService(
          debugIsAndroidOverride: true,
        );
        expect(await failingService.boostForQris(), isFalse);
        expect(await failingService.restoreBrightness(), isFalse);
      },
    );
  });
}
