@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('FakeScheduler', () {
    test('advancing fires due actions in order', () {
      final fixture = _Fixture(startAt: anInstant(hour: 10));
      final log = <String>[];
      fixture.scheduler
        ..after(delay: const Duration(seconds: 5), action: () => log.add('b'))
        ..after(delay: const Duration(seconds: 1), action: () => log.add('a'));

      fixture.time.advance(by: const Duration(seconds: 10));

      expect(log, ['a', 'b']);
    });

    test('periodic actions repeat until cancelled', () {
      final fixture = _Fixture(startAt: anInstant());
      var count = 0;
      final cancellation = fixture.scheduler.periodic(
        period: const Duration(seconds: 1),
        action: () => count++,
      );

      fixture.time.advance(by: const Duration(milliseconds: 3500));
      cancellation.cancel();
      fixture.time.advance(by: const Duration(seconds: 10));

      expect(count, 3);
    });

    test('debounce keeps only the last action inside the window', () {
      final fixture = _Fixture(startAt: anInstant());
      final debouncer = fixture.scheduler.debounce(
        window: const Duration(milliseconds: 300),
      );
      final log = <String>[];

      debouncer(action: () => log.add('first'));
      fixture.time.advance(by: const Duration(milliseconds: 100));
      debouncer(action: () => log.add('second'));
      fixture.time.advance(by: const Duration(seconds: 1));

      expect(log, ['second']);
    });
  });

  group('FakeClock', () {
    test('advancing moves the clock', () {
      final fixture = _Fixture(startAt: anInstant(hour: 10));

      fixture.time.advance(by: const Duration(seconds: 10));

      expect(fixture.clock.now(), anInstant(hour: 10, second: 10));
    });

    test('today follows the local offset', () {
      final fixture = _Fixture(startAt: anInstant(hour: 23));

      expect(fixture.clock.today(), aLocalDate(day: 11));
    });
  });

  group('FakeTicker', () {
    test('emits the current instant each period', () async {
      final fixture = _Fixture(startAt: anInstant());
      final ticks = <Instant>[];
      final subscription = fixture.ticker
          .every(period: const Duration(seconds: 1))
          .listen(ticks.add);

      fixture.time.advance(by: const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      expect(ticks, [anInstant(second: 1), anInstant(second: 2)]);
    });
  });

  group('TestContainer', () {
    test('binds the event bus to a recording fake', () {
      final fixture = _Fixture(startAt: anInstant());

      fixture.harness
          .read(eventBusProvider)
          .publish(event: const LanguageChanged(language: Language.english));

      expect(
        fixture.harness.events.recordedOf<LanguageChanged>(),
        hasLength(1),
      );
    });

    test('binds the key-value store to an empty fake', () async {
      final fixture = _Fixture(startAt: anInstant());

      final read = await fixture.harness
          .read(keyValueStorePortProvider)
          .read(key: const StorageKey('missing'));

      expect(read, const NothingStored());
    });
  });
}

final class _Fixture {
  factory _Fixture({required Instant startAt}) {
    final time = TestTime.copenhagen(startAt: startAt);
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    return _Fixture._(
      time: time,
      scheduler: FakeScheduler(time: time),
      clock: FakeClock(time: time),
      ticker: FakeTicker(time: time),
      harness: harness,
    );
  }

  const _Fixture._({
    required this.time,
    required this.scheduler,
    required this.clock,
    required this.ticker,
    required this.harness,
  });

  final TestTime time;
  final FakeScheduler scheduler;
  final FakeClock clock;
  final FakeTicker ticker;
  final TestContainer harness;
}
