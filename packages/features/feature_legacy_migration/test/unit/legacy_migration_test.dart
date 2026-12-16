@Tags(['unit'])
library;

import 'package:feature_legacy_migration/feature_legacy_migration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('a valid legacy store', () {
    test('runs and counts the imported and skipped keys', () async {
      final fixture = _Fixture(legacy: _Legacy.valid);

      final run = await fixture.migrate();

      expect(
        run,
        MigrationRan(
          importedKeys: const KeyCount(4),
          skippedKeys: const KeyCount(1),
          source: _Legacy.valid.read,
        ),
      );
    });

    test('imports the settings', () async {
      final fixture = _Fixture(legacy: _Legacy.valid);

      await fixture.migrate();

      expect(fixture.stored['language'], 'en');
      expect(fixture.stored['firstday'], 'su');
      expect(fixture.stored['searchRange'], '30');
      expect(fixture.stored['cleanTimeUnitSort'], 'dmy');
    });

    test('writes the marker', () async {
      final fixture = _Fixture(legacy: _Legacy.valid);

      await fixture.migrate();

      expect(
        fixture.marker,
        Ok<LegacyMigrationMarker, DecodeFailure>(
          value: LegacyMigrationMarker(
            appVersion: const VersionName('2.0.0'),
            completedAt: anInstant(),
            importedKeys: const KeyCount(4),
            skippedKeys: const KeyCount(1),
          ),
        ),
      );
    });

    test('publishes the completion with its counts', () async {
      final fixture = _Fixture(legacy: _Legacy.valid);

      await fixture.migrate();

      expect(fixture.completions.single.importedKeys, const KeyCount(4));
      expect(fixture.completions.single.skippedKeys, const KeyCount(1));
    });
  });

  group('a present marker', () {
    test('prevents a second run', () async {
      final fixture = _Fixture(
        stored: {'legacyMigration.completed': aStoredMigrationMarker()},
        legacy: _Legacy.valid,
      );

      final run = await fixture.migrate();

      expect(run, const MigrationAlreadyDone());
    });

    test('leaves the legacy store unread and imports nothing', () async {
      final fixture = _Fixture(
        stored: {'legacyMigration.completed': aStoredMigrationMarker()},
        legacy: _Legacy.valid,
      );

      await fixture.migrate();

      expect(fixture.legacyReads, const CallCount(0));
      expect(fixture.stored.containsKey('language'), isFalse);
    });
  });

  group('no database', () {
    test('runs without importing anything', () async {
      final fixture = _Fixture();

      final run = await fixture.migrate();

      expect(run, _Fixture.ranEmpty(source: _Legacy.absent));
    });

    test('ends with only the marker set', () async {
      final fixture = _Fixture();

      await fixture.migrate();

      expect(fixture.stored.keys, ['legacyMigration.completed']);
      expect(fixture.completions, hasLength(1));
    });
  });

  group('a corrupt database', () {
    test('runs without importing anything', () async {
      final fixture = _Fixture(legacy: _Legacy.corrupt);

      final run = await fixture.migrate();

      expect(run, _Fixture.ranEmpty(source: _Legacy.corrupt));
    });

    test('ends with only the marker set', () async {
      final fixture = _Fixture(legacy: _Legacy.corrupt);

      await fixture.migrate();

      expect(fixture.stored.keys, ['legacyMigration.completed']);
      expect(fixture.completions, hasLength(1));
    });
  });

  group('bad values', () {
    test('one bad value does not block the rest', () async {
      final fixture = _Fixture(legacy: _Legacy.badValues);

      final run = await fixture.migrate();

      expect(run, isA<MigrationRan>());
      expect(fixture.stored['language'], 'en');
    });

    test('bad values are not imported', () async {
      final fixture = _Fixture(legacy: _Legacy.badValues);

      await fixture.migrate();

      expect(fixture.stored.containsKey('firstday'), isFalse);
      expect(fixture.stored.containsKey('cleantimeProfiles'), isFalse);
    });

    test('bad values are counted as skipped', () async {
      final fixture = _Fixture(legacy: _Legacy.badValues);

      final run = await fixture.migrate();

      expect(
        run,
        isA<MigrationRan>().having(
          (ran) => ran.skippedKeys,
          'skipped',
          const KeyCount(2),
        ),
      );
    });
  });

  group('cleantime profiles', () {
    test('profiles and their index are imported', () async {
      final fixture = _Fixture(legacy: _Legacy.twoProfiles);

      await fixture.migrate();

      expect(
        fixture.stored['cleantimeProfiles'],
        '[{"name":"Anna","cleanDate":"2020-05-03"},'
        '{"name":"Profil 2","cleanDate":"2021-01-02"}]',
      );
      expect(fixture.stored['activeCleantimeProfile'], '1');
    });

    test('profiles and their index are counted as imported', () async {
      final fixture = _Fixture(legacy: _Legacy.twoProfiles);

      final run = await fixture.migrate();

      expect(
        run,
        isA<MigrationRan>().having(
          (ran) => ran.importedKeys,
          'imported',
          const KeyCount(2),
        ),
      );
    });

    test('unnamed profiles are named in the imported language', () async {
      final fixture = _Fixture(legacy: _Legacy.unnamedProfile);

      await fixture.migrate();

      expect(
        fixture.stored['cleantimeProfiles'],
        '[{"name":"Profile 1","cleanDate":"2021-01-02"}]',
      );
    });

    test('existing cleantime profiles are never overwritten', () async {
      final fixture = _Fixture(
        stored: aStoredCleantimeProfiles(
          entries: [aCleantimeProfile(name: const ProfileName('Bo'))],
        ),
        legacy: _Legacy.cleantime,
      );

      await fixture.migrate();

      expect(fixture.stored['cleantimeProfiles'], contains('Bo'));
    });
  });

  group('existing new-format values', () {
    test('are never overwritten', () async {
      final fixture = _Fixture(
        stored: const {'language': 'da'},
        legacy: _Legacy.english,
      );

      await fixture.migrate();

      expect(fixture.stored['language'], 'da');
    });

    test('do not block the other values', () async {
      final fixture = _Fixture(
        stored: const {'language': 'da'},
        legacy: _Legacy.english,
      );

      await fixture.migrate();

      expect(fixture.stored['firstday'], 'su');
    });
  });

  group('run results', () {
    test('already done hashes by value', () {
      expect(
        const MigrationAlreadyDone().hashCode,
        const MigrationAlreadyDone().hashCode,
      );
    });

    test('ran hashes by value', () {
      expect(
        _ranOnce.hashCode,
        const MigrationRan(
          importedKeys: KeyCount(1),
          skippedKeys: KeyCount(2),
          source: LegacyStoreAbsent(),
        ).hashCode,
      );
    });

    test('ran describes itself', () {
      expect(_ranOnce.toString(), contains('imported: 1'));
    });

    test('ran differs from already done', () {
      expect(_ranOnce, isNot(const MigrationAlreadyDone()));
    });
  });

  group('meeting formats cache', () {
    test('a cache with rows is copied', () async {
      final fixture = _Fixture(legacy: _Legacy.oneFormat);

      await fixture.migrate();

      expect(
        fixture.stored['meetingFormatsCache'],
        startsWith('{"fetchedAt":1757500000000,"formats":[{'),
      );
    });

    test('a cache with rows is counted as imported', () async {
      final fixture = _Fixture(legacy: _Legacy.oneFormat);

      final run = await fixture.migrate();

      expect(
        run,
        isA<MigrationRan>().having(
          (ran) => ran.importedKeys,
          'imported',
          const KeyCount(1),
        ),
      );
    });

    test('an empty cache is dropped', () async {
      final fixture = _Fixture(legacy: _Legacy.noFormats);

      await fixture.migrate();

      expect(fixture.stored.containsKey('meetingFormatsCache'), isFalse);
    });

    test('an empty cache is counted as skipped', () async {
      final fixture = _Fixture(legacy: _Legacy.noFormats);

      final run = await fixture.migrate();

      expect(
        run,
        isA<MigrationRan>().having(
          (ran) => ran.skippedKeys,
          'skipped',
          const KeyCount(1),
        ),
      );
    });

    test('an existing cache is never overwritten', () async {
      final fixture = _Fixture(
        stored: const {'meetingFormatsCache': 'already here'},
        legacy: _Legacy.oneFormat,
      );

      await fixture.migrate();

      expect(fixture.stored['meetingFormatsCache'], 'already here');
    });
  });

  group('resume points', () {
    test('points are counted as imported and skipped', () async {
      final fixture = _Fixture(legacy: _Legacy.resumePoints);

      final run = await fixture.migrate();

      expect(
        run,
        isA<MigrationRan>()
            .having((ran) => ran.importedKeys, 'imported', const KeyCount(2))
            .having((ran) => ran.skippedKeys, 'skipped', const KeyCount(1)),
      );
    });

    test('valid points are imported', () async {
      final fixture = _Fixture(legacy: _Legacy.resumePoints);

      await fixture.migrate();

      expect(
        fixture.stored['mediaResume.book.basic-text'],
        const ResumeCodec().encodePoint(point: aResumePoint()),
      );
      expect(
        fixture.stored.containsKey('mediaResume.speak.${_speak.value}'),
        isTrue,
      );
    });

    test('points without a track are not imported', () async {
      final fixture = _Fixture(legacy: _Legacy.resumePoints);

      await fixture.migrate();

      expect(
        fixture.stored.containsKey('mediaResume.book.how-and-why'),
        isFalse,
      );
    });

    test('both indexes are imported', () async {
      final fixture = _Fixture(legacy: _Legacy.resumePoints);

      await fixture.migrate();

      expect(fixture.indexedPlaylists(index: _Index.book), [
        const PlaylistId('basic-text'),
      ]);
      expect(fixture.indexedPlaylists(index: _Index.speak), [_speak]);
    });

    test('existing points are never overwritten', () async {
      final existing = aStoredResumePoint(
        point: aResumePoint(position: const Duration(seconds: 9)),
      );
      final fixture = _Fixture(
        stored: existing,
        legacy: _Legacy.resumePoint,
      );

      await fixture.migrate();

      expect(
        fixture.stored['mediaResume.book.basic-text'],
        existing['mediaResume.book.basic-text'],
      );
      expect(
        fixture.stored['mediaResume.index.book'],
        existing['mediaResume.index.book'],
      );
    });

    test('no legacy store imports no points', () async {
      final fixture = _Fixture();

      await fixture.migrate();

      expect(
        fixture.stored.keys.where((key) => key.startsWith('mediaResume.')),
        isEmpty,
      );
    });
  });
}

const MigrationRan _ranOnce = MigrationRan(
  importedKeys: KeyCount(1),
  skippedKeys: KeyCount(2),
  source: LegacyStoreAbsent(),
);

const PlaylistId _speak = PlaylistId('https://x.dk/a.mp3');

enum _Legacy {
  absent,
  corrupt,
  valid,
  english,
  badValues,
  twoProfiles,
  unnamedProfile,
  cleantime,
  oneFormat,
  noFormats,
  resumePoints,
  resumePoint
  ;

  LegacyStoreRead get read => switch (this) {
    _Legacy.absent => const LegacyStoreAbsent(),
    _Legacy.corrupt => const LegacyStoreUnreadable(detail: 'corrupt'),
    _Legacy.valid => LegacyStoreFound(dump: aLegacyStoreDump()),
    _Legacy.english => LegacyStoreFound(dump: aLegacyStoreDump(language: 'en')),
    _Legacy.badValues => LegacyStoreFound(
      dump: LegacyStoreDumpDto.fromJson(const {
        'language': 'en',
        'cleanDateProfiles': 'oops',
        'firstday': 7,
      }),
    ),
    _Legacy.twoProfiles => LegacyStoreFound(
      dump: aLegacyCleantimeDump(
        profiles: [
          aLegacyCleanDateProfile(),
          aLegacyCleanDateProfile(
            name: ' ',
            cleandate: '2021-01-02T00:00:00.000+01:00',
          ),
        ],
        activeProfile: '4',
      ),
    ),
    _Legacy.unnamedProfile => LegacyStoreFound(
      dump: LegacyStoreDumpDto.fromJson(const {
        'language': 'en',
        'cleanDateProfiles': [
          {'name': '', 'cleandate': '2021-01-02T00:00:00.000+01:00'},
        ],
      }),
    ),
    _Legacy.cleantime => LegacyStoreFound(dump: aLegacyCleantimeDump()),
    _Legacy.oneFormat => LegacyStoreFound(
      dump: aLegacyDumpWithFormats(formats: [aBmltFormatDto()]),
    ),
    _Legacy.noFormats => LegacyStoreFound(dump: aLegacyDumpWithFormats()),
    _Legacy.resumePoints => LegacyStoreFound(
      dump: aLegacyResumeDump(
        entries: {
          'mediaResume.book.basic-text': const ResumeCodec().dtoOf(
            point: aResumePoint(),
          ),
          'mediaResume.speak.${_speak.value}': const ResumeCodec().dtoOf(
            point: aResumePoint(trackIndex: const TrackIndex(0)),
          ),
          'mediaResume.book.how-and-why': const ResumePointDto(position: 5),
        },
      ),
    ),
    _Legacy.resumePoint => LegacyStoreFound(dump: aLegacyResumeDump()),
  };
}

enum _Index {
  book(key: StorageKey('mediaResume.index.book')),
  speak(key: StorageKey('mediaResume.index.speak'))
  ;

  const _Index({required this.key});

  final StorageKey key;
}

final class _Fixture {
  factory _Fixture({
    _Legacy legacy = _Legacy.absent,
    Map<String, String> stored = const {},
  }) {
    final harness = TestContainer.build(
      storedValues: stored,
      legacyStore: legacy.read,
    );
    addTearDown(harness.dispose);
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  Map<String, String> get stored => _harness.storage.snapshot;

  CallCount get legacyReads => CallCount(_harness.legacyStore.reads);

  Iterable<LegacyMigrationCompleted> get completions =>
      _harness.events.recordedOf<LegacyMigrationCompleted>();

  Outcome<LegacyMigrationMarker, DecodeFailure> get marker =>
      const MigrationMarkerCodec().decode(
        text: stored['legacyMigration.completed'] ?? '',
      );

  Iterable<PlaylistId> indexedPlaylists({required _Index index}) =>
      const ResumeCodec()
          .decodeIndex(
            text: stored[index.key.name] ?? '',
            fallbackTime: anInstant(),
          )
          .points
          .keys;

  static MigrationRan ranEmpty({required _Legacy source}) => MigrationRan(
    importedKeys: const KeyCount(0),
    skippedKeys: const KeyCount(0),
    source: source.read,
  );

  Future<MigrationRun> migrate() =>
      _harness.read(legacyMigrationProvider).runIfNeeded();
}
