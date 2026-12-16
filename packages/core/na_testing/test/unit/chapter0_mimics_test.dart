@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('settings mimic', () {
    test('reads the defaults from an empty store', () async {
      final fixture = _Fixture();

      final settings = await fixture.settings.read();

      expect(settings, Settings.defaults);
    });

    test('a write succeeds', () async {
      final fixture = _Fixture();

      final written = await fixture.settings.write(settings: _english30);

      expect(written, isA<Ok<Settings, StorageFailure>>());
    });

    test('a write persists through the key-value mimic', () async {
      final fixture = _Fixture();

      await fixture.settings.write(settings: _english30);

      expect(fixture.stored['language'], 'en');
      expect(fixture.stored['searchRange'], '30');
    });

    test('written settings are read back', () async {
      final fixture = _Fixture();

      await fixture.settings.write(settings: _english30);

      expect((await fixture.settings.read()).searchRadius, const Km(30));
    });

    test('reports storage failures', () async {
      final fixture = _Fixture(writes: WriteBehaviour.fail);

      final written = await fixture.settings.write(settings: aSettings());

      expect(written, isA<Err<Settings, StorageFailure>>());
    });
  });

  group('legacy store mimic', () {
    test('serves the read it is built with', () async {
      final fixture = _Fixture(
        legacyStore: LegacyStoreFound(dump: aLegacyStoreDump()),
      );

      final read = await fixture.readLegacy();

      expect(read, isA<LegacyStoreFound>());
    });

    test('serves a replaced read and counts reads', () async {
      final fixture = _Fixture(
        legacyStore: LegacyStoreFound(dump: aLegacyStoreDump()),
      );
      await fixture.readLegacy();
      fixture.legacyStore.read = const LegacyStoreAbsent();

      final read = await fixture.readLegacy();

      expect(read, const LegacyStoreAbsent());
      expect(fixture.legacyStore.reads, 2);
    });
  });

  group('jft mimic', () {
    test('serves the full calendar', () async {
      final fixture = _Fixture();

      final calendar = await fixture.loadJft();

      expect(
        calendar.map(transform: (c) => c.entries.length),
        const Ok<int, Failure>(value: 366),
      );
    });

    test('serves a replaced outcome and counts loads', () async {
      final fixture = _Fixture();
      await fixture.loadJft();
      fixture.jft.outcome = const Err(
        error: UnavailableFailure(what: 'asset'),
      );

      final calendar = await fixture.loadJft();

      expect(calendar, isA<Err<JftCalendar, Failure>>());
      expect(fixture.jft.loads, 2);
    });
  });

  group('links and app info', () {
    test('the links mimic opens and records links', () async {
      final fixture = _Fixture();
      final uri = Uri.parse('https://nadanmark.dk/');

      final opening = await fixture.open(uri: uri);

      expect(opening, LinkOpening.opened);
      expect(fixture.opened, [uri]);
    });

    test('the app info is the test app info', () {
      final fixture = _Fixture();

      expect(fixture.appInfo, anAppInfo());
    });
  });

  group('builders carry realistic defaults', () {
    test('a JFT calendar misses no days', () {
      expect(aJftCalendar().missingDays, isEmpty);
    });

    test('a JFT entry closes with a lead', () {
      expect(aJftEntry().closing, isA<JftClosingWithLead>());
    });

    test('a legacy dump uses the light theme', () {
      expect(aLegacyStoreDump().theme, 'light');
    });

    test('a migration marker counts four keys', () {
      expect(aMigrationMarker().importedKeys, const KeyCount(4));
    });

    test('app info takes the build type', () {
      expect(anAppInfo(buildType: 'dev').buildType, const BuildType('dev'));
    });
  });
}

final Settings _english30 = aSettings(
  language: Language.english,
  searchRadiusKm: 30,
);

final class _Fixture {
  factory _Fixture({
    LegacyStoreRead legacyStore = const LegacyStoreAbsent(),
    WriteBehaviour writes = WriteBehaviour.succeed,
  }) {
    final harness = TestContainer.build(legacyStore: legacyStore);
    addTearDown(harness.dispose);
    harness.storage.behaviour = writes;
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  SettingsPort get settings => _harness.read(settingsPortProvider);

  Map<String, String> get stored => _harness.storage.snapshot;

  LegacyStoreMimic get legacyStore => _harness.legacyStore;

  JftMimic get jft => _harness.jft;

  List<Uri> get opened => _harness.links.opened;

  AppInfo get appInfo => _harness.read(appInfoProvider);

  Future<LegacyStoreRead> readLegacy() =>
      _harness.read(legacyStorePortProvider).readAll();

  Future<Outcome<JftCalendar, Failure>> loadJft() =>
      _harness.read(jftPortProvider).load();

  Future<LinkOpening> open({required Uri uri}) =>
      _harness.read(externalLinksPortProvider).open(uri: uri);
}
