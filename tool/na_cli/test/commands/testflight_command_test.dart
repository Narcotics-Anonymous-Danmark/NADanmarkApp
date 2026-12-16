@Tags(['unit'])
library;

import 'dart:convert';

import 'package:na_cli/src/http/http_call.dart';
import 'package:na_cli/src/http/http_reply.dart';
import 'package:na_cli/src/process/exit_code.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/json_shapes.dart';
import '../support/process_runner_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';
import '../support/test_keys.dart';

void main() {
  group('a processed upload', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.publishWithNotes();

      expect(code.value, 0);
    });

    test('uploads with altool', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(fixture.passedThrough, [_altoolUpload]);
    });

    test('installs the private key for altool', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(fixture.commands, contains('chmod 600 $_privateKey'));
      expect(
        fixture.files[_privateKey],
        startsWith('-----BEGIN PRIVATE KEY-----\n'),
      );
    });

    test('waits for VALID', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(fixture.sleeps, hasLength(2));
    });

    test('authorises with a bearer token', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(fixture.calls[0].headers['authorization'], startsWith('Bearer '));
    });

    test('finds the app by its bundle id', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(
        fixture.appLookup,
        contains('filter[bundleId]=dk.nadanmark.ios.app'),
      );
    });

    test('finds the build by app, build and version', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(
        fixture.buildLookup,
        contains(
          'filter[app]=app-1&filter[version]=1'
          '&filter[preReleaseVersion.version]=2.0.0',
        ),
      );
    });

    test('posts what to test', () async {
      final fixture = _Fixture();

      await fixture.publishWithNotes();

      expect(
        fixture.calls[5].url.toString(),
        endsWith('/v1/betaBuildLocalizations'),
      );
      expect(fixture.whatToTest['attributes'], {
        'whatsNew': 'What to test',
        'locale': 'en-US',
      });
    });
  });

  group('a failing altool', () {
    test('falls back to iTMSTransporter', () async {
      final fixture = _Fixture(altool: _Altool.fails);

      final code = await fixture.publishWithoutWaiting();

      expect(code.value, 0);
      expect(
        fixture.passedThrough[1],
        startsWith(
          'xcrun iTMSTransporter -m upload -assetFile /repo/dist/app.ipa',
        ),
      );
    });

    test('honours --no-wait', () async {
      final fixture = _Fixture(altool: _Altool.fails);

      await fixture.publishWithoutWaiting();

      expect(fixture.calls, isEmpty);
    });
  });

  group('failures', () {
    test('an unreadable App Store Connect response fails', () async {
      final fixture = _Fixture(appStore: _AppStore.unreadable);

      final code = await fixture.publish();

      expect(code.value, 1);
      expect(fixture.errors.single, contains('unreadable response'));
    });

    test('an INVALID build fails', () async {
      final fixture = _Fixture(appStore: _AppStore.invalidBuild);

      final code = await fixture.publish();

      expect(code.value, 1);
      expect(fixture.errors.single, contains('INVALID'));
    });

    test('times out when the build never becomes valid', () async {
      final fixture = _Fixture(appStore: _AppStore.neverProcessing);

      final code = await fixture.publishWaitingOneMinute();

      expect(code.value, 1);
      expect(
        fixture.errors.single,
        contains('not processed within 1 minutes'),
      );
    });
  });
}

const String _altoolUpload =
    'xcrun altool --upload-app -f /repo/dist/app.ipa -t ios '
    '--apiKey KEY1 --apiIssuer issuer-1';

const String _privateKey =
    '/home/tester/.appstoreconnect/private_keys/AuthKey_KEY1.p8';

enum _AppStore {
  processingThenValid,
  unreadable,
  invalidBuild,
  neverProcessing,
}

enum _Altool { succeeds, fails }

final class _Fixture {
  factory _Fixture({
    _AppStore appStore = _AppStore.processingThenValid,
    _Altool altool = _Altool.succeeds,
  }) {
    final clock = FixedClock(current: DateTime.utc(2026, 9, 10, 12));
    return _Fixture._(
      clock: clock,
      sleeper: switch (appStore) {
        _AppStore.neverProcessing => SleeperMimic(
          onSleep: () =>
              clock.current = clock.current.add(const Duration(minutes: 10)),
        ),
        _AppStore.processingThenValid ||
        _AppStore.unreadable ||
        _AppStore.invalidBuild => SleeperMimic(),
      },
      http: HttpTransportMimic(replies: _replies(appStore: appStore)),
      runner: ProcessRunnerMimic(
        responses: switch (altool) {
          _Altool.succeeds => const [],
          _Altool.fails => [whenRun(match: 'xcrun altool', exitCode: 1)],
        },
      ),
    );
  }

  _Fixture._({
    required FixedClock clock,
    required SleeperMimic sleeper,
    required HttpTransportMimic http,
    required ProcessRunnerMimic runner,
  }) : _clock = clock,
       _sleeper = sleeper,
       _http = http,
       _runner = runner;

  static const HttpStatus _ok = HttpStatus(200);
  static const HttpReply _app = HttpReply(
    status: _ok,
    body: '{"data":[{"id":"app-1"}]}',
  );

  final FixedClock _clock;
  final SleeperMimic _sleeper;
  final HttpTransportMimic _http;
  final ProcessRunnerMimic _runner;
  final ConsoleMimic _console = ConsoleMimic();
  final FileSystemMimic _files = FileSystemMimic(
    files: {
      appPubspecPath: aPubspec(name: 'na_app', version: '2.0.0+1120000001'),
      '/repo/dist/app.ipa': 'IPA',
      '/repo/notes.txt': 'What to test',
    },
  );

  List<String> get passedThrough => _runner.passedThroughDisplays;

  List<String> get commands => _runner.displays;

  Map<String, String> get files => _files.texts;

  List<Duration> get sleeps => _sleeper.sleeps;

  List<HttpCall> get calls => _http.calls;

  List<String> get errors => _console.errLines;

  Map<String, Object?> get whatToTest => objectIn(
    value: objectIn(
      value: jsonDecode(utf8.decode(calls[5].body)),
    )['data'],
  );

  String get appLookup => Uri.decodeFull(calls[0].url.toString());

  String get buildLookup => Uri.decodeFull(calls[1].url.toString());

  Future<ExitCode> publishWithNotes() =>
      publish(extra: const ['--notes', 'notes.txt']);

  Future<ExitCode> publishWithoutWaiting() =>
      publish(extra: const ['--no-wait']);

  Future<ExitCode> publishWaitingOneMinute() =>
      publish(extra: const ['--wait-minutes', '1']);

  Future<ExitCode> publish({List<String> extra = const []}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      processes: _runner,
      http: _http,
      sleeper: _sleeper,
      clock: _clock,
      environment: {
        'GITHUB_ACTIONS': 'true',
        'APP_STORE_CONNECT_KEY_ID': 'KEY1',
        'APP_STORE_CONNECT_ISSUER_ID': 'issuer-1',
        'APP_STORE_CONNECT_PRIVATE_KEY': ecPkcs8Pem.replaceAll('\n', r'\n'),
      },
    ),
    arguments: ['publish', 'testflight', '--ipa', 'dist/app.ipa', ...extra],
  );

  static List<HttpReply> _replies({required _AppStore appStore}) =>
      switch (appStore) {
        _AppStore.processingThenValid => const [
          _app,
          HttpReply(status: _ok, body: '{"data":[]}'),
          HttpReply(
            status: _ok,
            body:
                '{"data":[{"id":"build-9",'
                '"attributes":{"processingState":"PROCESSING"}}]}',
          ),
          HttpReply(
            status: _ok,
            body:
                '{"data":[{"id":"build-9",'
                '"attributes":{"processingState":"VALID"}}]}',
          ),
          HttpReply(status: _ok, body: '{"data":[]}'),
          HttpReply(status: _ok, body: '{"data":{"id":"loc-1"}}'),
        ],
        _AppStore.unreadable => const [
          HttpReply(status: _ok, body: '<html>'),
        ],
        _AppStore.invalidBuild => const [
          _app,
          HttpReply(
            status: _ok,
            body:
                '{"data":[{"id":"b",'
                '"attributes":{"processingState":"INVALID"}}]}',
          ),
        ],
        _AppStore.neverProcessing => const [_app],
      };
}
