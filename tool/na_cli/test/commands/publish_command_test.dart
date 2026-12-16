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
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';
import '../support/test_keys.dart';

void main() {
  group('outside CI', () {
    test('refuses to publish without --yes', () async {
      final fixture = _Fixture(environment: _Environment.local);

      final code = await fixture.publish(
        arguments: ['play', '--aab', 'dist/app.aab'],
      );

      expect(code.value, 64);
    });
  });

  group('play upload', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.publishDraft();

      expect(code.value, 0);
    });

    test('goes through the edits API and commits', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(fixture.requests, [
        'post https://oauth2.googleapis.com/token',
        'post $_v3/applications/dk.nadanmark.app/edits',
        'post $_bundles?uploadType=media',
        'put $_v3/applications/dk.nadanmark.app/edits/edit-1/tracks/internal',
        'post $_v3/applications/dk.nadanmark.app/edits/edit-1:commit',
      ]);
    });

    test('exchanges a signed JWT for the token', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(
        fixture.tokenRequest['grant_type'],
        'urn:ietf:params:oauth:grant-type:jwt-bearer',
      );
      expect(fixture.tokenRequest['assertion'], isNotEmpty);
    });

    test('authorises with the token', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(fixture.calls[1].headers['authorization'], 'Bearer tok');
    });

    test('uploads the bundle bytes', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(utf8.decode(fixture.calls[2].body), 'BUNDLE');
      expect(
        fixture.calls[2].headers['content-type'],
        'application/octet-stream',
      );
    });

    test('releases a draft', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(fixture.release['status'], 'draft');
    });

    test('releases the app version code', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(fixture.release['versionCodes'], ['1120000001']);
    });

    test('releases the notes in the configured language', () async {
      final fixture = _Fixture();

      await fixture.publishDraft();

      expect(fixture.release['releaseNotes'], [
        {'language': 'da-DK', 'text': 'Fixed things'},
      ]);
    });
  });

  group('a failing track update', () {
    test('fails', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.failingTrackUpdate,
      );

      final code = await fixture.publishConfirmed();

      expect(code.value, 1);
    });

    test('deletes the edit', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.failingTrackUpdate,
      );

      await fixture.publishConfirmed();

      expect(fixture.calls.last.method, HttpMethod.delete);
      expect(fixture.calls.last.url.toString(), endsWith('/edits/edit-1'));
    });

    test('reports the failed request', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.failingTrackUpdate,
      );

      await fixture.publishConfirmed();

      expect(
        fixture.errors.single,
        contains('tracks/internal failed (400)'),
      );
    });
  });

  group('an unusable token or edit response', () {
    test('stops on a token without an access token', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.tokenWithoutAccessToken,
      );

      final code = await fixture.publishConfirmed();

      expect(code.value, 1);
      expect(
        fixture.errors.single,
        anyOf(contains('token response'), contains('edit response')),
      );
    });

    test('stops on a token that is not an object', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.tokenNotAnObject,
      );

      final code = await fixture.publishConfirmed();

      expect(code.value, 1);
      expect(
        fixture.errors.single,
        anyOf(contains('token response'), contains('edit response')),
      );
    });

    test('stops on an edit without an id', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.editWithoutId,
      );

      final code = await fixture.publishConfirmed();

      expect(code.value, 1);
      expect(
        fixture.errors.single,
        anyOf(contains('token response'), contains('edit response')),
      );
    });

    test('stops on an edit that is not JSON', () async {
      final fixture = _Fixture.ciWithoutNotesLanguage(
        play: _Play.editNotJson,
      );

      final code = await fixture.publishConfirmed();

      expect(code.value, 1);
      expect(
        fixture.errors.single,
        anyOf(contains('token response'), contains('edit response')),
      );
    });
  });
}

const String _v3 =
    'https://androidpublisher.googleapis.com/androidpublisher/v3';

const String _bundles =
    'https://androidpublisher.googleapis.com/upload/androidpublisher/v3'
    '/applications/dk.nadanmark.app/edits/edit-1/bundles';

enum _Environment { local, ci, ciWithoutNotesLanguage }

enum _Play {
  accepting,
  failingTrackUpdate,
  tokenWithoutAccessToken,
  tokenNotAnObject,
  editWithoutId,
  editNotJson,
}

final class _Fixture {
  factory _Fixture({
    _Environment environment = _Environment.ci,
    _Play play = _Play.accepting,
  }) => _Fixture._(
    environment: environment,
    http: HttpTransportMimic(replies: _replies(play: play)),
  );

  factory _Fixture.ciWithoutNotesLanguage({required _Play play}) =>
      _Fixture(environment: _Environment.ciWithoutNotesLanguage, play: play);

  _Fixture._({
    required _Environment environment,
    required HttpTransportMimic http,
  }) : _environment = environment,
       _http = http;

  final _Environment _environment;
  final HttpTransportMimic _http;
  final ConsoleMimic _console = ConsoleMimic();
  final FileSystemMimic _files = FileSystemMimic(
    files: {
      appPubspecPath: aPubspec(name: 'na_app', version: '2.0.0+1120000001'),
      '/repo/dist/app.aab': 'BUNDLE',
      '/repo/NOTES.md':
          'x\n<!-- release-notes:start -->\nFixed things\n'
          '<!-- release-notes:end -->\n',
    },
  );

  List<HttpCall> get calls => _http.calls;

  Iterable<String> get requests =>
      calls.map((final call) => '${call.method.name} ${call.url}');

  Map<String, String> get tokenRequest =>
      Uri.splitQueryString(utf8.decode(calls[0].body));

  Map<String, Object?> get release => singleObjectIn(
    list: objectIn(value: jsonDecode(utf8.decode(calls[3].body)))['releases'],
  );

  List<String> get errors => _console.errLines;

  Future<ExitCode> publishDraft() => publish(
    arguments: [
      'play',
      '--aab',
      'dist/app.aab',
      '--notes',
      'NOTES.md',
      '--draft',
    ],
  );

  Future<ExitCode> publishConfirmed() =>
      publish(arguments: ['play', '--aab', 'dist/app.aab', '--yes']);

  Future<ExitCode> publish({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      http: _http,
      environment: _environmentValues,
    ),
    arguments: ['publish', ...arguments],
  );

  Map<String, String> get _environmentValues => switch (_environment) {
    _Environment.local => const {},
    _Environment.ci => {..._ciValues, 'PLAY_RELEASE_NOTES_LANGUAGE': 'da-DK'},
    _Environment.ciWithoutNotesLanguage => _ciValues,
  };

  static const HttpStatus _ok = HttpStatus(200);

  static Map<String, String> get _ciValues => {
    'CI': 'true',
    'PLAY_SERVICE_ACCOUNT_JSON': jsonEncode({
      'client_email': 'ci@x.iam.gserviceaccount.com',
      'private_key': rsaPkcs8Pem,
    }),
  };

  static List<HttpReply> _replies({required _Play play}) => switch (play) {
    _Play.accepting => const [
      HttpReply(status: _ok, body: '{"access_token":"tok"}'),
      HttpReply(status: _ok, body: '{"id":"edit-1"}'),
      HttpReply(status: _ok, body: '{}'),
      HttpReply(status: _ok, body: '{}'),
      HttpReply(status: _ok, body: '{}'),
    ],
    _Play.failingTrackUpdate => const [
      HttpReply(status: _ok, body: '{"access_token":"tok"}'),
      HttpReply(status: _ok, body: '{"id":"edit-1"}'),
      HttpReply(status: _ok, body: '{}'),
      HttpReply(status: HttpStatus(400), body: 'bad'),
    ],
    _Play.tokenWithoutAccessToken => const [
      HttpReply(status: _ok, body: '{"token":"x"}'),
    ],
    _Play.tokenNotAnObject => const [HttpReply(status: _ok, body: '[]')],
    _Play.editWithoutId => const [
      HttpReply(status: _ok, body: '{"access_token":"tok"}'),
      HttpReply(status: _ok, body: '{"name":"no id"}'),
    ],
    _Play.editNotJson => const [
      HttpReply(status: _ok, body: '{"access_token":"tok"}'),
      HttpReply(status: _ok, body: '<html>'),
    ],
  };
}
