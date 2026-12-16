@Tags(['unit'])
library;

import 'package:na_cli/src/devices/device_selector.dart';
import 'package:na_cli/src/devices/flutter_device.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('parsing flutter devices --machine output', () {
    test('maps the target platforms', () {
      final fixture = _Fixture(connected: _Connected.everyKind);

      expect(fixture.devices.map((final d) => d.platform), [
        DevicePlatform.android,
        DevicePlatform.android,
        DevicePlatform.ios,
        DevicePlatform.other,
      ]);
    });

    test('marks physical devices', () {
      final fixture = _Fixture(connected: _Connected.everyKind);

      expect(fixture.devices[1].origin, DeviceOrigin.physical);
    });

    test('malformed json yields no devices', () {
      expect(FlutterDevice.parseList(json: 'not json'), isEmpty);
    });
  });

  group('any device', () {
    test('prefers a physical device when any is present', () {
      final fixture = _Fixture(connected: _Connected.emulatorAndPhone);

      final choice = fixture.select(preference: const AnyDevice());

      expect(
        choice,
        isA<UseDevice>().having(
          (final choice) => choice.device.id,
          'id',
          const DeviceId('phone'),
        ),
      );
    });

    test('falls back to a running emulator', () {
      final fixture = _Fixture(connected: _Connected.emulator);

      final choice = fixture.select(preference: const AnyDevice());

      expect(
        choice,
        isA<UseDevice>().having(
          (final choice) => choice.device.id,
          'id',
          const DeviceId('emulator-5554'),
        ),
      );
    });

    test('boots an emulator when nothing runs', () {
      final fixture = _Fixture(connected: _Connected.none);

      final choice = fixture.select(preference: const AnyDevice());

      expect(choice, isA<BootEmulator>());
    });
  });

  group('--device', () {
    test('requires a physical device', () {
      final fixture = _Fixture(connected: _Connected.emulator);

      final choice = fixture.select(preference: const PreferPhysical());

      expect(choice, isA<NoDeviceMatches>());
    });
  });

  group('--emulator', () {
    test('ignores physical devices', () {
      final fixture = _Fixture(connected: _Connected.phone);

      final choice = fixture.select(preference: const PreferEmulator());

      expect(choice, isA<BootEmulator>());
    });
  });

  group('--target', () {
    test('picks the exact id across platforms', () {
      final fixture = _Fixture(connected: _Connected.iosSimulator);

      final choice = fixture.select(
        preference: const ExactTarget(id: DeviceId('ios-sim')),
      );

      expect(choice, isA<UseDevice>());
    });

    test('matches nothing for an unknown id', () {
      final fixture = _Fixture(connected: _Connected.none);

      final choice = fixture.select(
        preference: const ExactTarget(id: DeviceId('nope')),
      );

      expect(choice, isA<NoDeviceMatches>());
    });
  });
}

enum _Connected {
  none,
  emulator,
  phone,
  emulatorAndPhone,
  iosSimulator,
  everyKind,
}

final class _Fixture {
  _Fixture({required _Connected connected})
    : devices = FlutterDevice.parseList(
        json: aDevicesJson(
          devices: switch (connected) {
            _Connected.none => const [],
            _Connected.emulator => [aDevice()],
            _Connected.phone => [aDevice(id: 'phone', emulator: false)],
            _Connected.emulatorAndPhone => [
              aDevice(),
              aDevice(id: 'phone', emulator: false),
            ],
            _Connected.iosSimulator => [
              aDevice(id: 'ios-sim', targetPlatform: 'ios'),
            ],
            _Connected.everyKind => [
              aDevice(),
              aDevice(
                id: 'R58M',
                targetPlatform: 'android-arm64',
                emulator: false,
              ),
              aDevice(id: 'ios-sim', targetPlatform: 'ios', emulator: true),
              aDevice(
                id: 'linux',
                targetPlatform: 'linux-x64',
                emulator: false,
              ),
            ],
          },
        ),
      );

  final List<FlutterDevice> devices;

  DeviceChoice select({required DevicePreference preference}) =>
      const DeviceSelector().select(
        devices: devices,
        platform: DevicePlatform.android,
        preference: preference,
      );
}
