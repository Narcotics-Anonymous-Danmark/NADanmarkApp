@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_clock/adapter_clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {
  group('SystemClock now', () {
    test('is not behind the device time', () {
      final before = DateTime.now().toUtc();

      final now = _clock.now();

      expect(
        now.utc.isBefore(before.subtract(const Duration(seconds: 5))),
        isFalse,
      );
    });

    test('today is in the current year', () {
      expect(_clock.today().year, DateTime.now().year);
    });

    test('the local time has an hour of the day', () {
      expect(_clock.localTimeNow().hour, inInclusiveRange(0, 23));
    });

    test('reports its zone', () {
      expect(_clock.zone(), TimeZoneId.copenhagen);
    });
  });

  group('SystemClock instantOf', () {
    test('keeps the local time on the spring-forward day', () {
      final local = _clock
          .instantOf(date: _springForward, time: _ten)
          .utc
          .toLocal();

      expect(
        (local.year, local.month, local.day, local.hour, local.minute),
        (2026, 3, 29, 10, 0),
      );
    });

    test('keeps the local time on the fall-back day', () {
      final local = _clock.instantOf(date: _fallBack, time: _ten).utc.toLocal();

      expect(
        (local.year, local.month, local.day, local.hour, local.minute),
        (2026, 10, 25, 10, 0),
      );
    });

    test('keeps the local time on a leap day', () {
      final local = _clock.instantOf(date: _leapDay, time: _ten).utc.toLocal();

      expect(
        (local.year, local.month, local.day, local.hour, local.minute),
        (2024, 2, 29, 10, 0),
      );
    });
  });

  group('DartTicker', () {
    test('emits the clock instant every period', () {
      fakeAsync((async) {
        final ticks = <Instant>[];
        const ticker = DartTicker(clock: SystemClock(zoneName: TimeZoneId.utc));
        final subscription = ticker
            .every(period: const Duration(seconds: 1))
            .listen(ticks.add);

        async.elapse(const Duration(milliseconds: 2500));
        unawaited(subscription.cancel());

        expect(ticks, hasLength(2));
      });
    });
  });

  group('clockOverrides', () {
    test('binds clock, ticker and scheduler', () {
      final container = ProviderContainer(
        overrides: clockOverrides(zone: TimeZoneId.copenhagen),
      );
      addTearDown(container.dispose);

      expect(container.read(clockProvider).zone(), TimeZoneId.copenhagen);
      expect(container.read(tickerProvider), isA<DartTicker>());
      expect(container.read(schedulerProvider), isA<DartScheduler>());
    });
  });
}

const SystemClock _clock = SystemClock(zoneName: TimeZoneId.copenhagen);

const LocalTime _ten = LocalTime(
  hour: HourOfDay(10),
  minute: MinuteOfHour(0),
);

const LocalDate _springForward = LocalDate(year: 2026, month: 3, day: 29);

const LocalDate _fallBack = LocalDate(year: 2026, month: 10, day: 25);

const LocalDate _leapDay = LocalDate(year: 2024, month: 2, day: 29);
