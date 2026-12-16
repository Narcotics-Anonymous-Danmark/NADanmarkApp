@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('Gen', () {
    test('is reproducible for the same seed', () {
      final first = Gen(seed: 7);
      final second = Gen(seed: 7);

      final firstValues = List.generate(
        5,
        (index) => first.integer(min: 1, max: 100),
      );
      final secondValues = List.generate(
        5,
        (index) => second.integer(min: 1, max: 100),
      );

      expect(firstValues, secondValues);
    });

    test('integers stay within bounds', () {
      final gen = Gen(seed: 1);

      final values = List.generate(200, (index) => gen.integer(min: 3, max: 5));

      expect(values.every((value) => value >= 3 && value <= 5), isTrue);
    });

    test('decimals stay within bounds', () {
      final gen = Gen(seed: 1);

      expect(gen.decimal(min: 0, max: 1), inInclusiveRange(0, 1));
    });

    test('picks from lists', () {
      final gen = Gen(seed: 1);

      expect(['a', 'b'], contains(gen.pick(from: ['a', 'b'])));
    });

    test('makes words of the asked length', () {
      final gen = Gen(seed: 1);

      expect(gen.word(length: 6), hasLength(6));
    });

    test('describes its seed', () {
      expect(Gen(seed: 1).describe(), 'Gen(seed: 1)');
    });

    test('reads its seed from the environment or falls back', () {
      expect(Gen.fromEnvironment().seed, isA<int>());
    });
  });

  group('KeyValueStoreMimic', () {
    test('records writes and removals', () async {
      final mimic = KeyValueStoreMimic.empty();

      await mimic.write(key: _language, value: 'en');
      await mimic.remove(key: _language);

      expect(mimic.writes, [_language]);
      expect(mimic.removals, [_language]);
    });

    test('a removal empties the snapshot', () async {
      final mimic = KeyValueStoreMimic.empty();

      await mimic.write(key: _language, value: 'en');
      await mimic.remove(key: _language);

      expect(mimic.snapshot, isEmpty);
    });

    test('lists keys by prefix from the seed', () async {
      final mimic = KeyValueStoreMimic(seeded: _seeded);

      final keys = await mimic.keysWithPrefix(prefix: 'mediaResume.');

      expect(keys, [const StorageKey('mediaResume.book.a')]);
    });

    test('reads seeded values', () async {
      final mimic = KeyValueStoreMimic(seeded: _seeded);

      final read = await mimic.read(key: const StorageKey('other'));

      expect(read, const StoredString(value: '2'));
    });

    test('can be told to refuse writes', () async {
      final mimic = KeyValueStoreMimic.empty()..behaviour = WriteBehaviour.fail;

      final outcome = await mimic.write(
        key: const StorageKey('k'),
        value: 'v',
      );

      expect(outcome, isA<Err<StorageKey, StorageFailure>>());
    });
  });

  group('RecordingEventBus', () {
    test('records events by type', () {
      final fixture = _Fixture();

      fixture.bus.publish(event: _migration);

      expect(fixture.bus.recordedOf<LegacyMigrationCompleted>(), hasLength(1));
      expect(fixture.bus.recordedOf<LanguageChanged>(), isEmpty);
    });

    test('forwards events', () async {
      final fixture = _Fixture();
      final forwarded = fixture.bus.all.first;

      fixture.bus.publish(event: _migration);

      expect(await forwarded, isA<LegacyMigrationCompleted>());
    });
  });

  group('FakeClock', () {
    test('reports local time from the test time', () {
      final clock = FakeClock(
        time: TestTime.copenhagen(startAt: anInstant(hour: 8, minute: 30)),
      );

      expect(clock.localTimeNow(), aLocalTime(hour: 10, minute: 30));
    });

    test('reports the zone of the test time', () {
      final clock = FakeClock(time: TestTime.copenhagen(startAt: anInstant()));

      expect(clock.zone(), TimeZoneId.copenhagen);
    });

    test('turns a local date and time into an instant with the offset', () {
      final clock = FakeClock(time: TestTime.copenhagen(startAt: anInstant()));

      final instant = clock.instantOf(
        date: aLocalDate(month: 10, day: 10),
        time: aLocalTime(hour: 10),
      );

      expect(instant, anInstant(month: 10, day: 10, hour: 8));
    });
  });

  group('TestTime', () {
    test('notifies tick listeners until they are forgotten', () {
      final time = TestTime.copenhagen(startAt: anInstant());
      final seen = <Instant>[];
      void listener(Instant now) => seen.add(now);

      time
        ..addTickListener(listener: listener)
        ..advance(by: const Duration(seconds: 1))
        ..removeTickListener(listener: listener)
        ..advance(by: const Duration(seconds: 1));

      expect(seen, [anInstant(second: 1)]);
    });

    test('tick listeners leave no pending actions', () {
      final time = TestTime.copenhagen(startAt: anInstant());
      void listener(Instant now) {}

      time
        ..addTickListener(listener: listener)
        ..advance(by: const Duration(seconds: 1))
        ..removeTickListener(listener: listener)
        ..advance(by: const Duration(seconds: 1));

      expect(time.pendingActions, 0);
    });

    test('builds versions through builders', () {
      expect(anAppVersion().versionCode, 1120000001);
    });

    test('builds dates through builders', () {
      expect(aLocalDate().iso8601, '2026-09-10');
    });
  });

  group('TestContainer', () {
    test('accepts an explicit time', () {
      final fixture = _Fixture();

      expect(fixture.harness.read(clockProvider).now(), anInstant(hour: 6));
    });

    test('accepts seeded storage', () async {
      final fixture = _Fixture();

      final language = await fixture.harness.storage.read(key: _language);

      expect(language, const StoredString(value: 'en'));
    });
  });
}

const StorageKey _language = StorageKey('language');

const Map<String, String> _seeded = {'mediaResume.book.a': '1', 'other': '2'};

const LegacyMigrationCompleted _migration = LegacyMigrationCompleted(
  importedKeys: KeyCount(2),
  skippedKeys: KeyCount(0),
);

final class _Fixture {
  factory _Fixture() {
    final bus = RecordingEventBus();
    addTearDown(bus.dispose);
    final harness = TestContainer.buildAt(
      time: TestTime.copenhagen(startAt: anInstant(hour: 6)),
      storedValues: const {'language': 'en'},
    );
    addTearDown(harness.dispose);
    return _Fixture._(bus: bus, harness: harness);
  }

  const _Fixture._({required this.bus, required this.harness});

  final RecordingEventBus bus;
  final TestContainer harness;
}
