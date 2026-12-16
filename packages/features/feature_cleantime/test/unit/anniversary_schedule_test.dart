@Tags(['unit'])
library;

import 'package:feature_cleantime/feature_cleantime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('AnniversarySchedule', () {
    test('schedules every upcoming anniversary at 10:00 local', () async {
      final clean = september10.plusDays(days: -10);
      final fixture = _Fixture(cleanOn: [clean]);

      final scheduled = await fixture.refresh();

      expect(
        scheduled.map((entry) => entry.at),
        UpcomingAnniversary.within(
          cleanDate: clean,
          today: september10,
        ).map((upcoming) => tenOClock(upcoming.date)),
      );
    });

    test('numbers the notifications from one', () async {
      final fixture = _Fixture(cleanOn: [september10.plusDays(days: -10)]);

      final scheduled = await fixture.refresh();

      expect(scheduled.map((entry) => entry.id), [
        for (var id = 1; id <= 8; id += 1) NotificationId(id),
      ]);
    });

    test('instants that have passed or are too close are skipped', () async {
      final fixture = _Fixture(
        utcHour: const HourOfDay(7),
        cleanOn: [september10.plusDays(days: -30)],
      )..advanceTime(by: const Duration(minutes: 59, seconds: 30));

      final scheduled = await fixture.refresh();

      expect(scheduled.first.at, tenOClock(september10.plusDays(days: 30)));
    });

    test('an anniversary later today is still scheduled', () async {
      final fixture = _Fixture(
        utcHour: const HourOfDay(7),
        cleanOn: [september10.plusDays(days: -30)],
      );

      final scheduled = await fixture.refresh();

      expect(scheduled.first.at, tenOClock(september10));
      expect(
        scheduled.first.body,
        const NotificationBody('Tillykke med 30 dage'),
      );
    });

    test('keeps the first 64', () async {
      final fixture = _Fixture(cleanOn: List.filled(10, september10));

      final scheduled = await fixture.refresh();

      expect(scheduled, hasLength(64));
      expect(scheduled.last.id, const NotificationId(64));
    });

    test('sorts by instant then profile', () async {
      final fixture = _Fixture(cleanOn: List.filled(10, september10));

      final scheduled = await fixture.refresh();

      expect(scheduled.first.title, const NotificationTitle('Mærkedag - P0'));
      expect(scheduled[9].title, const NotificationTitle('Mærkedag - P9'));
      expect(
        scheduled.map((entry) => entry.at.utc),
        scheduled.map((entry) => entry.at.utc).toList()..sort(),
      );
    });
  });

  group('texts', () {
    test('texts follow the stored language', () async {
      final fixture = _Fixture(
        storedValues: _inEnglish,
        cleanOn: [september10.plusDays(days: -80)],
      );

      final first = (await fixture.refresh()).first;

      expect(first.title, const NotificationTitle('Cleanday - P0'));
      expect(first.body, const NotificationBody('Congratulations on 90 days'));
    });

    test('the channel name follows the stored language', () async {
      final fixture = _Fixture(
        storedValues: _inEnglish,
        cleanOn: [september10.plusDays(days: -80)],
      );

      await fixture.refresh();

      expect(fixture.channels.last, const NotificationChannelName('Cleanday'));
    });

    test('singular units in the body', () async {
      final fixture = _Fixture(
        storedValues: _inEnglish,
        cleanOn: [september10],
      );

      final first = (await fixture.refresh()).first;

      expect(first.body, const NotificationBody('Congratulations on 1 day'));
    });
  });

  group('nothing to schedule', () {
    test('an empty plan only cancels and never asks', () async {
      final fixture = _Fixture(
        permission: NotificationPermission.undetermined,
        cleanOn: [const LocalDate(year: 2030, month: 1, day: 1)],
      );

      final scheduled = await fixture.refresh();

      expect(scheduled, isEmpty);
      expect(fixture.replaceCalls, const CallCount(1));
      expect(fixture.promptCalls, const CallCount(0));
    });

    test('no stored profiles only cancels', () async {
      final fixture = _Fixture();

      final scheduled = await fixture.refresh();

      expect(scheduled, isEmpty);
      expect(fixture.replaceCalls, const CallCount(1));
    });

    test('a refused permission schedules nothing', () async {
      final fixture = _Fixture(
        permission: NotificationPermission.undetermined,
        prompt: NotificationPrompt.refuse,
        cleanOn: [september10],
      );

      final scheduled = await fixture.refresh();

      expect(scheduled, isEmpty);
      expect(fixture.promptCalls, const CallCount(1));
    });

    test('an unsupported platform schedules nothing', () async {
      final fixture = _Fixture(
        permission: NotificationPermission.unsupported,
        cleanOn: [september10],
      );

      expect(await fixture.refresh(), isEmpty);
    });
  });

  group('failures', () {
    test('a failure is reported on the event bus', () async {
      final fixture = _Fixture(
        behaviour: ScheduleBehaviour.fail,
        cleanOn: [september10],
      );

      await fixture.refresh();

      expect(fixture.failures, hasLength(1));
    });
  });

  group('overlapping refreshes', () {
    test('overlapping refreshes end with the latest state', () async {
      final fixture = _Fixture(cleanOn: [september10.plusDays(days: -10)]);

      await fixture.refreshWhileLanguageChanges();

      expect(fixture.replaceCalls, const CallCount(2));
      expect(
        fixture.scheduled.first.title,
        const NotificationTitle('Cleanday - P0'),
      );
    });

    test('a later refresh replaces again', () async {
      final fixture = _Fixture(cleanOn: [september10.plusDays(days: -10)]);
      await fixture.refreshWhileLanguageChanges();

      await fixture.refresh();

      expect(fixture.replaceCalls, const CallCount(3));
    });
  });

  group('refresh triggers', () {
    test('showing a page refreshes once', () async {
      final fixture = _Fixture(cleanOn: [september10]);

      await fixture.showPage();

      expect(fixture.replaceCalls, const CallCount(1));
    });

    test('showing a page requests a refresh', () async {
      final fixture = _Fixture(cleanOn: [september10]);

      final refresh = await fixture.showPage();

      expect(refresh, ScheduleRefresh.requested);
    });

    test('the language listener starts listening', () {
      final fixture = _Fixture(cleanOn: [september10]);

      expect(fixture.listenForLanguage(), ScheduleRefresh.listening);
    });

    test('a language change refreshes again', () async {
      final fixture = _Fixture(cleanOn: [september10])..listenForLanguage();

      await fixture.changeLanguage();

      expect(fixture.replaceCalls, const CallCount(1));
    });
  });
}

const Map<String, String> _inEnglish = {'language': 'en'};

final class _Fixture {
  factory _Fixture({
    List<LocalDate> cleanOn = const [],
    Map<String, String> storedValues = const {},
    NotificationPermission permission = NotificationPermission.granted,
    NotificationPrompt prompt = NotificationPrompt.grant,
    ScheduleBehaviour behaviour = ScheduleBehaviour.accept,
    HourOfDay utcHour = const HourOfDay(12),
  }) => _Fixture._(
    harness: cleantimeHarness(
      utcHour: utcHour,
      permission: permission,
      prompt: prompt,
      behaviour: behaviour,
      storedValues: {
        ...storedValues,
        ...switch (cleanOn) {
          [] => const <String, String>{},
          List<LocalDate>() => aStoredCleantimeProfiles(
            entries: List.unmodifiable(
              cleanOn.indexed.map(
                (entry) => aCleantimeProfile(
                  name: ProfileName('P${entry.$1}'),
                  cleanDate: entry.$2,
                ),
              ),
            ),
          ),
        },
      },
    ),
  );

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  AnniversarySchedule get _schedule =>
      _harness.read(anniversaryScheduleProvider);

  List<PlannedNotification> get scheduled => _harness.notifications.scheduled;

  CallCount get replaceCalls => _harness.notifications.replaceCalls;

  CallCount get promptCalls => _harness.notifications.promptCalls;

  List<NotificationChannelName> get channels => _harness.notifications.channels;

  Iterable<NotificationsFailed> get failures =>
      _harness.events.recordedOf<NotificationsFailed>();

  void advanceTime({required Duration by}) => _harness.time.advance(by: by);

  Future<List<PlannedNotification>> refresh() async {
    await _schedule.refresh();
    return scheduled;
  }

  Future<void> refreshWhileLanguageChanges() async {
    final schedule = _schedule;
    final first = schedule.refresh();
    await _harness.storage.write(key: SettingKeys.language, value: 'en');
    final second = schedule.refresh();
    final third = schedule.refresh();
    await Future.wait([first, second, third]);
  }

  Future<ScheduleRefresh> showPage() async {
    final subscription = _harness.container.listen(
      anniversaryRefreshOnShowProvider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    await flush();
    return subscription.read();
  }

  ScheduleRefresh listenForLanguage() =>
      _harness.read(anniversaryLanguageListenerProvider);

  Future<void> changeLanguage() async {
    _harness.events.publish(
      event: const LanguageChanged(language: Language.english),
    );
    await flush();
  }
}
