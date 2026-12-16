@Tags(['unit'])
library;

import 'dart:convert';

import 'package:na_cli/src/process/command_line.dart';
import 'package:na_cli/src/process/exit_code.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/process_runner_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';

void main() {
  group('emulator start', () {
    test('succeeds once the emulator has booted', () async {
      final fixture = _Fixture.bootingEmulator();

      final code = await fixture.cli(arguments: ['emulator', 'start']);

      expect(code.value, 0);
    });

    test('boots the AVD', () async {
      final fixture = _Fixture.bootingEmulator();

      await fixture.cli(arguments: ['emulator', 'start']);

      expect(fixture.commands, contains('flutter emulators --launch na_avd'));
    });

    test('waits for boot', () async {
      final fixture = _Fixture.bootingEmulator();

      await fixture.cli(arguments: ['emulator', 'start']);

      expect(fixture.sleeps, hasLength(1));
    });

    test('reports the ready emulator', () async {
      final fixture = _Fixture.bootingEmulator();

      await fixture.cli(arguments: ['emulator', 'start']);

      expect(fixture.output.last, 'emulator ready: emulator-5554');
    });
  });

  group('emulator stop', () {
    test('kills adb emulators', () async {
      final fixture = _Fixture();

      await fixture.cli(arguments: ['emulator', 'stop']);

      expect(fixture.commands, [
        '/home/tester/Android/Sdk/platform-tools/adb emu kill',
      ]);
    });
  });

  group('run', () {
    test('succeeds with a physical device', () async {
      final fixture = _Fixture(devices: _Devices.emulatorAndPhone);

      final code = await fixture.cli(arguments: ['run', '--', '--verbose']);

      expect(code.value, 0);
    });

    test('picks the physical device and passes args', () async {
      final fixture = _Fixture(devices: _Devices.emulatorAndPhone);

      await fixture.cli(arguments: ['run', '--', '--verbose']);

      expect(
        fixture.flutterRun.display,
        'flutter run -d phone --dart-define-from-file=../env/dev.json '
        '--verbose',
      );
    });

    test('passes the dev environment', () async {
      final fixture = _Fixture(devices: _Devices.emulatorAndPhone);

      await fixture.cli(arguments: ['run', '--', '--verbose']);

      expect(fixture.flutterRun.environment, {
        'GOOGLE_MAPS_API_KEY': 'dev-key',
      });
    });

    test('writes Secrets.xcconfig', () async {
      final fixture = _Fixture(devices: _Devices.emulatorAndPhone);

      await fixture.cli(arguments: ['run', '--', '--verbose']);

      expect(
        fixture.files['/repo/app/ios/Flutter/Secrets.xcconfig'],
        'GOOGLE_MAPS_API_KEY = dev-key\n',
      );
    });

    test('--device fails when only emulators exist', () async {
      final fixture = _Fixture(devices: _Devices.emulatorOnly);

      final code = await fixture.cli(arguments: ['run', '--device']);

      expect(code.value, 1);
    });

    test('--device explains that no physical device is connected', () async {
      final fixture = _Fixture(devices: _Devices.emulatorOnly);

      await fixture.cli(arguments: ['run', '--device']);

      expect(
        fixture.errors.single,
        contains('no physical device connected'),
      );
    });
  });
}

enum _Devices { none, emulatorOnly, emulatorAndPhone }

final class _Fixture {
  factory _Fixture({_Devices devices = _Devices.none}) => _Fixture._(
    responses: [
      whenRun(
        match: 'flutter devices --machine',
        stdout: aDevicesJson(
          devices: switch (devices) {
            _Devices.none => const [],
            _Devices.emulatorOnly => [aDevice()],
            _Devices.emulatorAndPhone => [
              aDevice(),
              aDevice(id: 'phone', emulator: false),
            ],
          },
        ),
      ),
    ],
  );

  factory _Fixture.bootingEmulator() => _Fixture._(
    responses: [
      whenRunSequence(
        match: 'flutter devices --machine',
        outcomes: [
          anOutcome(stdout: aDevicesJson()),
          anOutcome(stdout: aDevicesJson(devices: [aDevice()])),
        ],
      ),
      whenRunSequence(
        match:
            '/home/tester/Android/Sdk/platform-tools/adb shell getprop '
            'sys.boot_completed',
        outcomes: [
          anOutcome(stdout: ''),
          anOutcome(stdout: '1\n'),
        ],
      ),
    ],
  );

  _Fixture._({required List<ScriptedResponse> responses})
    : _runner = ProcessRunnerMimic(responses: responses);

  final ProcessRunnerMimic _runner;
  final ConsoleMimic _console = ConsoleMimic();
  final SleeperMimic _sleeper = SleeperMimic();
  final FileSystemMimic _files = FileSystemMimic(
    files: {
      '$testRoot/tool/toolchain.env': 'ANDROID_AVD_NAME=na_avd\n',
      '/repo/env/dev.json': jsonEncode({'GOOGLE_MAPS_API_KEY': 'dev-key'}),
    },
  );

  List<String> get commands => _runner.displays;

  CommandLine get flutterRun => _runner.passedThrough.single;

  List<Duration> get sleeps => _sleeper.sleeps;

  List<String> get output => _console.outLines;

  List<String> get errors => _console.errLines;

  Map<String, String> get files => _files.texts;

  Future<ExitCode> cli({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      processes: _runner,
      sleeper: _sleeper,
    ),
    arguments: arguments,
  );
}
