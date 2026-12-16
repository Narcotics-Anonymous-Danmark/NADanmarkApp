@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/dates.dart';

void main() {
  group('profiles', () {
    test('cleantime profiles keep their calendar date', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna],
        },
      );

      expect(fixture.profiles, [
        CleantimeProfile(
          name: const ProfileName('Anna'),
          cleanDate: aDate(year: 2020, month: 5, day: 3),
        ),
      ]);
    });

    test('imported profiles are counted', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna],
        },
      );

      expect(fixture.translation.importedKeys, [
        LegacyCleantimeTranslator.legacyProfilesKey,
      ]);
      expect(fixture.translation.skippedKeys, isEmpty);
    });

    test('picker-written clean date', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_bo],
        },
      );

      expect(fixture.profiles, [
        CleantimeProfile(
          name: const ProfileName('Bo'),
          cleanDate: aDate(year: 2019, month: 11, day: 30),
        ),
      ]);
    });

    test('unparseable entries are dropped', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [
            _anna,
            {'name': 'X', 'cleandate': 'soon'},
            {'name': 'Y'},
            {'name': 'Z', 'cleandate': '2020-02-30T00:00:00.000Z'},
            'text',
          ],
        },
      );

      expect(fixture.profiles.map((entry) => entry.name), [
        const ProfileName('Anna'),
      ]);
    });

    test('unnamed profile keeps its date', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [
            _anna,
            {'name': ' ', 'cleandate': '2021-01-02T00:00:00.000+01:00'},
          ],
        },
      );

      expect(fixture.profiles, [
        CleantimeProfile(
          name: const ProfileName('Anna'),
          cleanDate: aDate(year: 2020, month: 5, day: 3),
        ),
        CleantimeProfile(
          name: const ProfileName('Profil 2'),
          cleanDate: aDate(year: 2021, month: 1, day: 2),
        ),
      ]);
    });

    test('profiles stored as JSON text are read', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles':
              '[{"name":"Anna","cleandate":"2020-05-03T00:00:00.000+02:00"}]',
        },
      );

      expect(fixture.profiles, hasLength(1));
    });
  });

  group('active index', () {
    test('active index is clamped', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna, _bo],
          'activeProfile': '5',
        },
      );

      expect(fixture.active, const ProfileIndex(1));
    });

    test('a clamped active index is counted as imported', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna, _bo],
          'activeProfile': '5',
        },
      );

      expect(fixture.translation.importedKeys, [
        LegacyCleantimeTranslator.legacyProfilesKey,
        LegacyCleantimeTranslator.legacyActiveKey,
      ]);
    });

    test('numeric active index', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna, _bo],
          'activeProfile': 1,
        },
      );

      expect(fixture.active, const ProfileIndex(1));
    });

    test('an unparseable active index selects the first', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna, _bo],
          'activeProfile': 'x',
        },
      );

      expect(fixture.active, const ProfileIndex(0));
    });

    test('an unparseable active index counts as skipped', () {
      final fixture = _Fixture(
        dump: const {
          'cleanDateProfiles': [_anna, _bo],
          'activeProfile': 'x',
        },
      );

      expect(fixture.translation.skippedKeys, [
        LegacyCleantimeTranslator.legacyActiveKey,
      ]);
    });
  });

  group('skipping', () {
    test('one bad value skips the profiles', () {
      final fixture = _Fixture(dump: _badProfiles);

      expect(fixture.translation.import, const SkipCleantime());
      expect(fixture.translation.importedKeys, isEmpty);
    });

    test('one bad value counts the profiles and their index as skipped', () {
      final fixture = _Fixture(dump: _badProfiles);

      expect(fixture.translation.skippedKeys, [
        LegacyCleantimeTranslator.legacyProfilesKey,
        LegacyCleantimeTranslator.legacyActiveKey,
      ]);
    });

    test('no legacy cleantime keys means nothing to import', () {
      final fixture = _Fixture(dump: const {'language': 'en'});

      expect(fixture.translation.import, const SkipCleantime());
    });

    test('no legacy cleantime keys means nothing to count', () {
      final fixture = _Fixture(dump: const {'language': 'en'});

      expect(fixture.translation.importedKeys, isEmpty);
      expect(fixture.translation.skippedKeys, isEmpty);
    });
  });

  group('value semantics', () {
    test('translation is a pure function', () {
      expect(
        _Fixture(dump: _twoProfiles).translation,
        _Fixture(dump: _twoProfiles).translation,
      );
    });

    test('equal translations hash alike', () {
      expect(
        _Fixture(dump: _twoProfiles).translation.hashCode,
        _Fixture(dump: _twoProfiles).translation.hashCode,
      );
    });

    test('a translation describes its profiles', () {
      final fixture = _Fixture(dump: _twoProfiles);

      expect(fixture.translation.toString(), contains('Anna'));
    });

    test('skipping describes itself', () {
      expect(const SkipCleantime().toString(), 'SkipCleantime()');
    });

    test('skips hash alike', () {
      expect(const SkipCleantime().hashCode, const SkipCleantime().hashCode);
    });
  });
}

const WireObject _anna = {
  'name': 'Anna',
  'cleandate': '2020-05-03T00:00:00.000+02:00',
};

const WireObject _bo = {
  'name': 'Bo',
  'cleandate': '2019-11-30T23:30:00.000Z',
};

const WireObject _badProfiles = {
  'cleanDateProfiles': 'oops',
  'activeProfile': '0',
};

const WireObject _twoProfiles = {
  'cleanDateProfiles': [_anna, _bo],
  'activeProfile': '1',
};

final class _Fixture {
  _Fixture({required WireObject dump})
    : translation = _translator.translate(
        dump: LegacyStoreDumpDto.fromJson(dump),
        unnamed: (index) => ProfileName('Profil ${index.position + 1}'),
      );

  static const LegacyCleantimeTranslator _translator =
      LegacyCleantimeTranslator();

  final LegacyCleantimeTranslation translation;

  List<CleantimeProfile> get profiles => switch (translation.import) {
    ImportCleantime(:final profiles) => profiles.entries,
    SkipCleantime() => const [],
  };

  ProfileIndex get active => switch (translation.import) {
    ImportCleantime(:final profiles) => profiles.active,
    SkipCleantime() => const ProfileIndex(-1),
  };
}
