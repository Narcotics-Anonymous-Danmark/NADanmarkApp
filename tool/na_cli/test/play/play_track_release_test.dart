@Tags(['unit'])
library;

import 'dart:convert';

import 'package:na_cli/src/notes/release_notes.dart';
import 'package:na_cli/src/play/play_track_release.dart';
import 'package:na_cli/src/play/service_account.dart';
import 'package:test/test.dart';

import '../support/builders.dart';
import '../support/json_shapes.dart';

void main() {
  group('track body', () {
    test('names the release', () {
      expect(_completed['name'], '2.0.0 (3)');
    });

    test('lists the version code', () {
      expect(_completed['versionCodes'], ['1120000003']);
    });

    test('carries the status', () {
      expect(_completed['status'], 'completed');
    });

    test('has no release notes without notes', () {
      expect(_completed.keys, isNot(contains('releaseNotes')));
    });
  });

  group('localised release notes', () {
    test('carry the language', () {
      expect(_draftNotes['language'], 'da-DK');
    });

    test('are truncated to 500 characters', () {
      expect(_draftNotes['text'], hasLength(500));
    });

    test('keep the draft status', () {
      expect(_draft['status'], 'draft');
    });
  });

  group('release notes', () {
    test('are cut out between the markers', () {
      expect(
        const ReleaseNotes().extract(
          text:
              'intro\n<!-- release-notes:start -->\nHello\n'
              '<!-- release-notes:end -->\ntail',
        ),
        'Hello',
      );
    });

    test('are the trimmed text without markers', () {
      expect(
        const ReleaseNotes().extract(text: '  whole text  '),
        'whole text',
      );
    });

    test('truncate to the maximum length', () {
      expect(
        const ReleaseNotes().truncate(text: 'abcdef', maxLength: 3),
        'abc',
      );
    });
  });

  group('service account', () {
    test('accepts raw json', () {
      expect(
        ServiceAccount.parse(raw: aServiceAccountJson()),
        isA<ServiceAccountParsed>().having(
          (final parsed) => parsed.account.clientEmail,
          'client email',
          'ci@project.iam.gserviceaccount.com',
        ),
      );
    });

    test('accepts base64 json', () {
      expect(
        ServiceAccount.parse(
          raw: base64Encode(utf8.encode(aServiceAccountJson())),
        ),
        isA<ServiceAccountParsed>(),
      );
    });

    test('rejects json without the account fields', () {
      expect(ServiceAccount.parse(raw: '{}'), isA<ServiceAccountRejected>());
    });

    test('rejects nonsense', () {
      expect(
        ServiceAccount.parse(raw: 'nonsense'),
        isA<ServiceAccountRejected>(),
      );
    });
  });
}

final Map<String, Object?> _completed = singleObjectIn(
  list: objectIn(
    value: jsonDecode(
      PlayTrackRelease(
        version: anAppVersion(build: 3),
        status: PlayReleaseStatus.completed,
        notes: const NoNotes(),
      ).render(),
    ),
  )['releases'],
);

final Map<String, Object?> _draft = singleObjectIn(
  list: PlayTrackRelease(
    version: anAppVersion(),
    status: PlayReleaseStatus.draft,
    notes: LocalisedNotes(language: 'da-DK', text: 'x' * 600),
  ).toJson()['releases'],
);

final Map<String, Object?> _draftNotes = singleObjectIn(
  list: _draft['releaseNotes'],
);
