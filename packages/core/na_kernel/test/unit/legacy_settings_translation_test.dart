@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('valid settings', () {
    test('are copied', () {
      final fixture = _Fixture(dump: _validDump);

      final result = fixture.translate();

      expect(
        result.settings,
        const Settings(
          language: Language.english,
          firstDayOfWeek: FirstDayOfWeek.sunday,
          cleanTimeUnitOrder: CleanTimeUnitOrder.daysMonthsYears,
          searchRadius: Km(30),
        ),
      );
    });

    test('are counted as imported', () {
      final fixture = _Fixture(dump: _validDump);

      final result = fixture.translate();

      expect(result.importedKeys, [
        SettingKeys.language,
        SettingKeys.firstDayOfWeek,
        SettingKeys.searchRadius,
        SettingKeys.cleanTimeUnitOrder,
      ]);
    });

    test('skip nothing', () {
      final fixture = _Fixture(dump: _validDump);

      final result = fixture.translate();

      expect(result.skippedKeys, isEmpty);
    });
  });

  group('one bad value', () {
    test('does not block the rest', () {
      final fixture = _Fixture(dump: _partlyBadDump);

      final result = fixture.translate();

      expect(result.settings.language, Language.english);
      expect(result.importedKeys, [SettingKeys.language]);
    });

    test('falls back to the defaults', () {
      final fixture = _Fixture(dump: _partlyBadDump);

      final result = fixture.translate();

      expect(result.settings.searchRadius, const Km(15));
      expect(result.settings.firstDayOfWeek, FirstDayOfWeek.monday);
    });

    test('is counted as skipped', () {
      final fixture = _Fixture(dump: _partlyBadDump);

      final result = fixture.translate();

      expect(result.skippedKeys, [
        SettingKeys.firstDayOfWeek,
        SettingKeys.searchRadius,
      ]);
    });
  });

  group('theme and unknown keys', () {
    test('leave the defaults', () {
      final fixture = _Fixture(dump: _themeDump);

      final result = fixture.translate();

      expect(result.settings, Settings.defaults);
      expect(result.importedKeys, isEmpty);
    });

    test('theme is dropped and counted as skipped', () {
      final fixture = _Fixture(dump: _themeDump);

      final result = fixture.translate();

      expect(result.skippedKeys, [LegacySettingsTranslator.legacyThemeKey]);
    });
  });

  group('search ranges', () {
    test('numeric strings count', () {
      final fixture = _Fixture(dump: const {'searchRange': '25'});

      final result = fixture.translate();

      expect(result.settings.searchRadius, const Km(25));
    });

    test('integral doubles count', () {
      final fixture = _Fixture(dump: const {'searchRange': 40.0});

      final result = fixture.translate();

      expect(result.settings.searchRadius, const Km(40));
    });

    test('unsupported ranges are skipped', () {
      final fixture = _Fixture(dump: const {'searchRange': 60});

      final result = fixture.translate();

      expect(result.skippedKeys, [SettingKeys.searchRadius]);
    });
  });

  test('translation is a pure function', () {
    final fixture = _Fixture(
      dump: const {'language': 'da', 'firstday': 'mo', 'theme': 'x'},
    );

    final first = fixture.translate();
    final second = fixture.translate();

    expect(first, second);
  });
}

const WireObject _validDump = {
  'language': 'en',
  'firstday': 'su',
  'searchRange': 30,
  'cleanTimeUnitSort': 'dmy',
};

const WireObject _partlyBadDump = {
  'language': 'en',
  'searchRange': 'oops',
  'firstday': 42,
};

const WireObject _themeDump = {
  'theme': 'dark',
  'cleanDateProfiles': <String>[],
  'x': 1,
};

final class _Fixture {
  _Fixture({required WireObject dump})
    : _dump = LegacyStoreDumpDto.fromJson(dump);

  static const LegacySettingsTranslator _translator =
      LegacySettingsTranslator();

  final LegacyStoreDumpDto _dump;

  LegacySettingsTranslation translate() => _translator.translate(dump: _dump);
}
