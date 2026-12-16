@Tags(['unit'])
library;

import 'package:feature_events/feature_events.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('loading the events', () {
    test('starts loading', () {
      final fixture = _Fixture();

      expect(fixture.state, const Loading<List<CalendarEvent>>());
    });

    test('maps the feed in order', () async {
      final fixture = _Fixture();

      final state = await fixture.load();

      expect(eventsIn(state), calendarEventsOf(dtos: sampleCalendar));
    });

    test('asks the feed for recovery events', () async {
      final fixture = _Fixture();

      await fixture.load();

      expect(fixture.categories, [EventCategory.recovery]);
    });

    test('the feed is fetched once per session', () async {
      final fixture = _Fixture();

      await fixture.load();
      await fixture.load();
      await fixture.showHome();

      expect(fixture.loads, const CallCount(1));
    });

    test('the fetch starts a loading-events busy span', () async {
      final fixture = _Fixture();

      await fixture.load();

      expect(fixture.busyStarted, [BusyActivity.loadingEvents]);
    });

    test('the fetch ends the loading-events busy span', () async {
      final fixture = _Fixture();

      await fixture.load();

      expect(fixture.busyEnded, [BusyActivity.loadingEvents]);
    });

    test('home takes the first three events', () async {
      final fixture = _Fixture();
      await fixture.load();

      final home = fixture.home;

      expect(eventsIn(home).map((event) => event.name), const [
        EventName('KOKNA 31'),
        EventName('Julemøde i Aarhus'),
        EventName('Nytårsfest'),
      ]);
    });
  });

  group('failure', () {
    test('a failure is kept', () async {
      final fixture = _Fixture(feed: _Feed.fails);

      final state = await fixture.load();

      expect(state, const Failed<List<CalendarEvent>>(failure: offline));
    });

    test('a retry is loading until it completes', () async {
      final fixture = _Fixture(feed: _Feed.fails);
      await fixture.load();

      final retry = fixture.retryServingOneEvent();

      expect(fixture.state, const Loading<List<CalendarEvent>>());
      await retry;
    });

    test('a retry fetches again', () async {
      final fixture = _Fixture(feed: _Feed.fails);
      await fixture.load();

      await fixture.retryServingOneEvent();

      expect(eventsIn(fixture.state), [aCalendarEvent()]);
      expect(fixture.loads, const CallCount(2));
    });

    test('retry does nothing while loading', () async {
      final fixture = _Fixture();
      final hold = fixture.startLoadingHeld();

      await fixture.retry();
      await fixture.finish(hold: hold);

      expect(fixture.loads, const CallCount(1));
    });

    test('retry does nothing once loaded', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.retry();

      expect(fixture.loads, const CallCount(1));
    });
  });

  group('EventTexts', () {
    test('Row with time in Danish', () {
      expect(
        EventTexts(language: Language.danish).calendar(event: _timed),
        const EventLine('03. okt. 2026 19:30'),
      );
    });

    test('Row with time in English', () {
      expect(
        EventTexts(language: Language.english).calendar(event: _timed),
        const EventLine('03. Oct 2026 19:30'),
      );
    });

    test('Row without time', () {
      expect(
        EventTexts(language: Language.danish).calendar(event: _untimed),
        const EventLine('03. okt. 2026'),
      );
    });
  });
}

final CalendarEvent _timed = aCalendarEvent(
  date: const WireText('2026-10-03'),
  time: const WireText('19:30:00'),
);

final CalendarEvent _untimed = aCalendarEvent(
  date: const WireText('2026-10-03'),
  time: const WireText(''),
);

enum _Feed { serves, fails }

final class _Fixture {
  factory _Fixture({_Feed feed = _Feed.serves}) {
    final harness = eventsHarness();
    switch (feed) {
      case _Feed.serves:
        break;
      case _Feed.fails:
        harness.eventsFeed.outcome = const Err(error: offline);
    }
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  EventsState get state => _harness.read(eventsProvider);

  EventsState get home => _harness.read(homeEventsProvider);

  CallCount get loads => _harness.eventsFeed.loads;

  List<EventCategory> get categories => _harness.eventsFeed.categories;

  Iterable<BusyActivity> get busyStarted =>
      _harness.events.recordedOf<BusyStarted>().map((event) => event.activity);

  Iterable<BusyActivity> get busyEnded =>
      _harness.events.recordedOf<BusyEnded>().map((event) => event.activity);

  Future<EventsState> load() => loadedEvents(_harness);

  Future<void> showHome() async {
    _harness.read(homeEventsProvider);
    await flush();
  }

  EventsFeedHold startLoadingHeld() {
    final hold = _harness.eventsFeed.hold();
    _harness.read(eventsProvider);
    return hold;
  }

  Future<void> finish({required EventsFeedHold hold}) async {
    hold.release();
    await flush();
  }

  Future<void> retry() => _harness.read(eventsProvider.notifier).retry();

  Future<void> retryServingOneEvent() {
    _harness.eventsFeed.outcome = Ok(value: [aCalendarEvent()]);
    return retry();
  }
}
