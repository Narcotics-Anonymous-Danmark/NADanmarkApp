@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('decoding', () {
    test('decodes stored codes', () {
      final settings = _codec.decode(stored: _partlyMalformed);

      expect(settings.language, Language.english);
    });

    test('falls back per malformed key', () {
      final settings = _codec.decode(stored: _partlyMalformed);

      expect(settings.firstDayOfWeek, FirstDayOfWeek.monday);
      expect(settings.searchRadius, const Km(15));
    });

    test('falls back for missing keys', () {
      final settings = _codec.decode(stored: _partlyMalformed);

      expect(settings.cleanTimeUnitOrder, CleanTimeUnitOrder.yearsMonthsDays);
    });
  });

  group('encoding', () {
    test('encode and decode round-trip', () {
      const settings = Settings(
        language: Language.english,
        firstDayOfWeek: FirstDayOfWeek.sunday,
        cleanTimeUnitOrder: CleanTimeUnitOrder.daysMonthsYears,
        searchRadius: Km(42),
      );

      final stored = _codec.encode(settings: settings);

      expect(_codec.decode(stored: stored), settings);
    });
  });

  group('app info', () {
    test('compares by value', () {
      expect(
        _info,
        const AppInfo(
          version: VersionName('2.0.0'),
          buildType: BuildType('release'),
          approval: BuildApproval.approved,
        ),
      );
    });

    test('describes its build type', () {
      expect(_info.toString(), contains('release'));
    });
  });
}

const SettingsCodec _codec = SettingsCodec();

const Map<StorageKey, String> _partlyMalformed = {
  SettingKeys.language: 'en',
  SettingKeys.firstDayOfWeek: 'xx',
  SettingKeys.searchRadius: 'abc',
};

const AppInfo _info = AppInfo(
  version: VersionName('2.0.0'),
  buildType: BuildType('release'),
  approval: BuildApproval.approved,
);
