@Tags(['widget'])
library;

import 'package:feature_events/feature_events.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadNaFonts);

  group('EventsBody', () {
    testWidgets('lists every event with its calendar and town lines', (
      tester,
    ) async {
      final fixture = _Fixture(tester: tester);

      await fixture.showList();

      expect(find.text('KOKNA 31'), findsOneWidget);
      expect(find.text('05. dec. 2026 10:00'), findsOneWidget);
      expect(find.text('København'), findsOneWidget);
      expect(find.text('31. dec. 2026'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'events_list');
      await expectAccessible(tester);
    });

    testWidgets('a tapped row opens the event page in the app', (
      tester,
    ) async {
      final fixture = _Fixture(tester: tester);
      await fixture.showList();

      await fixture.tapRow(slug: _julemode);

      expect(fixture.openedInApp, [Uri.parse(_julemode.page)]);
      expect(fixture.openedOutside, isEmpty);
    });
  });

  group('EventsBody while loading', () {
    testWidgets('loading shows placeholder rows', (tester) async {
      final fixture = _Fixture(tester: tester)..holdFeed();

      await fixture.showList();

      expect(find.byKey(const Key('events-loading')), findsOneWidget);
    });

    testWidgets('the loaded list replaces the placeholders', (tester) async {
      final fixture = _Fixture(tester: tester);
      final hold = fixture.holdFeed();
      await fixture.showList();

      await fixture.release(hold: hold);

      expect(find.byKey(const Key('events-list')), findsOneWidget);
    });
  });

  group('EventsBody on failure', () {
    testWidgets('a failure offers to try again', (tester) async {
      final fixture = _Fixture(tester: tester, feed: _Feed.fails);

      await fixture.showList();

      expect(find.text('Kunne ikke hente arrangementer'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'events_error');
      await expectAccessible(tester);
    });

    testWidgets('trying again shows the events', (tester) async {
      final fixture = _Fixture(tester: tester, feed: _Feed.fails);
      await fixture.showList();

      await fixture.tryAgainServingOneEvent();

      expect(find.text('Konvent'), findsOneWidget);
    });
  });

  group('EventsBody without events', () {
    testWidgets('an empty feed says there are no upcoming events', (
      tester,
    ) async {
      final fixture = _Fixture(tester: tester, feed: _Feed.empty);

      await fixture.showList(language: Language.english);

      expect(find.text('No upcoming events'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'events_empty');
      await expectAccessible(tester);
    });
  });

  group('EventsHomeCards', () {
    testWidgets('shows the first three events', (tester) async {
      final fixture = _Fixture(tester: tester);

      await fixture.showHomeCards();

      expect(find.byKey(_firstHomeCard), findsOneWidget);
      expect(fixture.homeCardNames, const [
        EventName('KOKNA 31'),
        EventName('Julemøde i Aarhus'),
        EventName('Nytårsfest'),
      ]);
      expect(find.text('Arrangementer'), findsWidgets);
      await expectGolden(finder: goldenTarget, name: 'events_home_card');
      await expectAccessible(tester);
    });

    testWidgets('reports taps', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.showHomeCards();

      await tester.tap(find.byKey(_firstHomeCard));

      expect(fixture.taps, const CallCount(1));
    });

    testWidgets('renders nothing for a failure', (tester) async {
      final fixture = _Fixture(tester: tester, feed: _Feed.fails);

      await fixture.showHomeCards();

      expect(find.byType(HomeEventCard), findsNothing);
    });

    testWidgets('renders nothing for an empty feed', (tester) async {
      final fixture = _Fixture(tester: tester, feed: _Feed.empty);

      await fixture.showHomeCards();

      expect(find.byType(HomeEventCard), findsNothing);
    });
  });
}

const EventSlug _julemode = EventSlug('julemode-aarhus');

const Key _firstHomeCard = Key('home-event-card-0');

const Widget _page = SizedBox(height: 520, child: EventsBody());

enum _Feed { serves, fails, empty }

final class _Fixture {
  factory _Fixture({
    required WidgetTester tester,
    _Feed feed = _Feed.serves,
  }) {
    final harness = eventsHarness();
    switch (feed) {
      case _Feed.serves:
        break;
      case _Feed.fails:
        harness.eventsFeed.outcome = const Err(error: offline);
      case _Feed.empty:
        harness.eventsFeed.outcome = Ok(value: List.unmodifiable([]));
    }
    return _Fixture._(
      tester: tester,
      harness: harness,
      taps: TapRecorderMimic(),
    );
  }

  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
    required TapRecorderMimic taps,
  }) : _tester = tester,
       _harness = harness,
       _taps = taps;

  final WidgetTester _tester;
  final TestContainer _harness;
  final TapRecorderMimic _taps;

  CallCount get taps => _taps.taps;

  List<Uri> get openedInApp => _harness.links.openedInApp;

  List<Uri> get openedOutside => _harness.links.opened;

  Iterable<EventName> get homeCardNames => _tester
      .widget<NaCarousel>(find.byType(NaCarousel))
      .pages
      .whereType<HomeEventCard>()
      .map((card) => card.event.name);

  EventsFeedHold holdFeed() => _harness.eventsFeed.hold();

  Future<void> showList({Language language = Language.danish}) => pumpEvents(
    tester: _tester,
    harness: _harness,
    child: _page,
    language: language,
  );

  Future<void> showHomeCards() => pumpEvents(
    tester: _tester,
    harness: _harness,
    child: EventsHomeCards(onTap: _taps.record),
  );

  Future<void> tapRow({required EventSlug slug}) async {
    await _tester.tap(find.byKey(Key('event-row-${slug.page}')));
    await _tester.pump();
  }

  Future<void> release({required EventsFeedHold hold}) async {
    hold.release();
    await _settle();
  }

  Future<void> tryAgainServingOneEvent() async {
    _harness.eventsFeed.outcome = Ok(value: [aCalendarEvent()]);
    await _tester.tap(find.text('PRØV IGEN'));
    await _settle();
  }

  Future<void> _settle() async {
    await _tester.runAsync(flush);
    await _tester.pumpAndSettle();
  }
}
