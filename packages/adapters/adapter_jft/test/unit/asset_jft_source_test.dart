@Tags(['unit'])
library;

import 'package:adapter_jft/adapter_jft.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('the bundled asset', () {
    test('holds one entry for every day of a leap year', () async {
      final fixture = _Fixture.bundled();

      final calendar = await fixture.calendar();

      expect(calendar.entries, hasLength(JftCalendar.expectedEntryCount));
    });

    test('misses no day', () async {
      final fixture = _Fixture.bundled();

      final calendar = await fixture.calendar();

      expect(calendar.missingDays, isEmpty);
    });

    test('starts the year with its first reading', () async {
      final fixture = _Fixture.bundled();

      final calendar = await fixture.calendar();

      expect(
        calendar.entryFor(date: _newYear),
        isA<JftFound>()
            .having((found) => found.entry.title, 'title', 'Årvågenhed')
            .having(
              (found) => found.entry.closing,
              'closing',
              isA<JftClosingWithLead>(),
            ),
      );
    });
  });

  group('a missing asset', () {
    test('is an unavailable failure', () async {
      final fixture = _Fixture.withoutAsset();

      final outcome = await fixture.load();

      expect(
        outcome,
        isA<Err<JftCalendar, Failure>>().having(
          (err) => err.error,
          'error',
          isA<UnavailableFailure>(),
        ),
      );
    });
  });

  group('decode', () {
    test('text that is not JSON is a decode failure', () {
      expect(
        AssetJftSource.decode(text: 'nope'),
        isA<Err<JftCalendar, Failure>>(),
      );
    });

    test('a JSON object is a decode failure', () {
      expect(
        AssetJftSource.decode(text: '{}'),
        isA<Err<JftCalendar, Failure>>(),
      );
    });

    test('a list of numbers is a decode failure', () {
      expect(
        AssetJftSource.decode(text: '[1]'),
        isA<Err<JftCalendar, Failure>>(),
      );
    });

    test('an entry with a malformed date is a decode failure', () {
      expect(
        AssetJftSource.decode(text: '[{"day":"1","month":"may"}]'),
        isA<Err<JftCalendar, Failure>>(),
      );
    });
  });

  group('jftOverrides', () {
    test('binds the port', () {
      final container = ProviderContainer(
        overrides: jftOverrides(bundle: rootBundle),
      );
      addTearDown(container.dispose);

      expect(container.read(jftPortProvider), isA<AssetJftSource>());
    });
  });
}

const LocalDate _newYear = LocalDate(year: 2026, month: 1, day: 1);

final class _Fixture {
  factory _Fixture.bundled() {
    TestWidgetsFlutterBinding.ensureInitialized();
    return _Fixture._(
      source: AssetJftSource(bundle: RepoAssetBundle.locate()),
    );
  }

  factory _Fixture.withoutAsset() {
    TestWidgetsFlutterBinding.ensureInitialized();
    return _Fixture._(source: AssetJftSource(bundle: EmptyAssetBundleMimic()));
  }

  const _Fixture._({required AssetJftSource source}) : _source = source;

  final AssetJftSource _source;

  Future<Outcome<JftCalendar, Failure>> load() => _source.load();

  Future<JftCalendar> calendar() async => switch (await _source.load()) {
    Ok(:final value) => value,
    Err(:final error) => fail('asset failed to load: $error'),
  };
}
