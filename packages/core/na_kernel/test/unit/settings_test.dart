@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Settings', () {
    test('defaults to Danish', () {
      expect(Settings.defaults.language, Language.danish);
    });

    test('defaults to Monday', () {
      expect(Settings.defaults.firstDayOfWeek, FirstDayOfWeek.monday);
    });

    test('defaults to years, months, days', () {
      expect(
        Settings.defaults.cleanTimeUnitOrder,
        CleanTimeUnitOrder.yearsMonthsDays,
      );
    });

    test('defaults to 15 km', () {
      expect(Settings.defaults.searchRadius, const Km(15));
    });

    test('with-methods replace one field each', () {
      expect(_changed.stored, {
        SettingKeys.language: 'en',
        SettingKeys.firstDayOfWeek: 'su',
        SettingKeys.cleanTimeUnitOrder: 'dmy',
        SettingKeys.searchRadius: '30',
      });
    });

    test('changed settings differ from the defaults', () {
      expect(_changed, isNot(Settings.defaults));
    });

    test('settings describe their search radius', () {
      expect(_changed.toString(), contains('30 km'));
    });

    test('search radius is clamped up to 5', () {
      expect(
        Settings.defaults
            .withSearchRadius(searchRadius: const Km(2))
            .searchRadius,
        const Km(5),
      );
    });

    test('search radius is clamped down to 50', () {
      expect(
        Settings.defaults
            .withSearchRadius(searchRadius: const Km(99))
            .searchRadius,
        const Km(50),
      );
    });
  });

  group('codes', () {
    test('language parses its code', () {
      expect(
        Language.parse(code: 'en'),
        const Ok<Language, DecodeFailure>(value: Language.english),
      );
    });

    test('language rejects unknown codes', () {
      expect(Language.parse(code: 'xx'), isA<Err<Language, DecodeFailure>>());
    });

    test('first day parses its code', () {
      expect(
        FirstDayOfWeek.parse(code: 'su'),
        const Ok<FirstDayOfWeek, DecodeFailure>(value: FirstDayOfWeek.sunday),
      );
    });

    test('first day rejects unknown codes', () {
      expect(
        FirstDayOfWeek.parse(code: 'tu'),
        isA<Err<FirstDayOfWeek, DecodeFailure>>(),
      );
    });

    test('unit order parses its code', () {
      expect(
        CleanTimeUnitOrder.parse(code: 'dmy'),
        const Ok<CleanTimeUnitOrder, DecodeFailure>(
          value: CleanTimeUnitOrder.daysMonthsYears,
        ),
      );
    });

    test('unit order rejects unknown codes', () {
      expect(
        CleanTimeUnitOrder.parse(code: 'mdy'),
        isA<Err<CleanTimeUnitOrder, DecodeFailure>>(),
      );
    });

    test('search radius parses an integer inside the range', () {
      expect(
        Km.parseSearchRadius(text: '30'),
        const Ok<Km, DecodeFailure>(value: Km(30)),
      );
    });

    test('search radius parses padded text', () {
      expect(
        Km.parseSearchRadius(text: ' 5 '),
        const Ok<Km, DecodeFailure>(value: Km(5)),
      );
    });

    test('search radius rejects a radius above the maximum', () {
      expect(
        Km.parseSearchRadius(text: '51'),
        isA<Err<Km, DecodeFailure>>(),
      );
    });

    test('search radius rejects a non-numeric radius', () {
      expect(
        Km.parseSearchRadius(text: 'abc'),
        isA<Err<Km, DecodeFailure>>(),
      );
    });

    test('search radius rejects a fractional radius', () {
      expect(
        Km.parseSearchRadius(text: '4.5'),
        isA<Err<Km, DecodeFailure>>(),
      );
    });
  });

  group('LegacyMigrationMarker', () {
    test('round-trips through the marker codec', () {
      final text = _markerCodec.encode(marker: _marker);

      expect(
        _markerCodec.decode(text: text),
        Ok<LegacyMigrationMarker, DecodeFailure>(value: _marker),
      );
    });

    test('describes its counts', () {
      expect(_marker.toString(), contains('imported: 3'));
    });

    test('rejects text that is not json', () {
      expect(
        _markerCodec.decode(text: 'nope'),
        isA<Err<LegacyMigrationMarker, DecodeFailure>>(),
      );
    });

    test('rejects a list instead of an object', () {
      expect(
        _markerCodec.decode(text: '[]'),
        isA<Err<LegacyMigrationMarker, DecodeFailure>>(),
      );
    });

    test('rejects an unparsable completion time', () {
      expect(
        _markerCodec.decode(
          text:
              '{"version":"2.0.0","completedAt":"x",'
              '"imported":1,"skipped":0}',
        ),
        isA<Err<LegacyMigrationMarker, DecodeFailure>>(),
      );
    });
  });
}

const MigrationMarkerCodec _markerCodec = MigrationMarkerCodec();

final Settings _changed = Settings.defaults
    .withLanguage(language: Language.english)
    .withFirstDayOfWeek(firstDayOfWeek: FirstDayOfWeek.sunday)
    .withCleanTimeUnitOrder(
      cleanTimeUnitOrder: CleanTimeUnitOrder.daysMonthsYears,
    )
    .withSearchRadius(searchRadius: const Km(30));

final LegacyMigrationMarker _marker = LegacyMigrationMarker(
  appVersion: const VersionName('2.0.0'),
  completedAt: Instant(DateTime.utc(2026, 9, 10, 12)),
  importedKeys: const KeyCount(3),
  skippedKeys: const KeyCount(1),
);
