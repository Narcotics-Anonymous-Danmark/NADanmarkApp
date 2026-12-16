@Tags(['acceptance'])
library;

import 'package:adapter_wordpress/adapter_wordpress.dart';
import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/cleantime.dart';
import '../support/events.dart';
import '../support/media.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Calendar feed', () {
    testWidgets('Request carries basic auth', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        credentials: _userPass,
        endpoints: const WordPressEndpoints(
          base: WordPressBaseUrl('https://www.nadanmark.dk'),
          credentials: BasicAuth(credentials: BasicCredentials('user:pass')),
        ),
      );

      final request = fixture.calendarRequests.single;

      expect(
        request.uri.toString(),
        'https://www.nadanmark.dk/wp-json/wp/v2/calendar'
        '?category-slug=bedringsarrangement',
      );
      expect(_userPass.header, 'Basic dXNlcjpwYXNz');
      expect(request.authorisation, Authorisation.accepted);
      expect(request.contentType, const MimicContentType('application/json'));
    });

    testWidgets('Second page visit uses the cached list', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openFromMenu(page: const NaLabel('Settings'));
      await fixture.openFromMenu(page: const NaLabel('Events'));

      expect(pageText('KOKNA 31'), findsOneWidget);
      expect(fixture.calendarRequests, hasLength(1));
    });

    testWidgets('Malformed events are skipped', (tester) async {
      await _Fixture.serving(
        tester: tester,
        calendar: CalendarEvents(
          events: [
            aCalendarEventDto(
              slug: const EventSlug('first'),
              name: const WireText('First'),
            ),
            aCalendarEventDto(
              slug: const EventSlug('second'),
              name: const WireText('Second'),
              date: const WireText('soon'),
            ),
            aCalendarEventDto(
              slug: const EventSlug('third'),
              name: const WireText('Third'),
            ),
          ],
        ),
      );

      expect(pageText('First'), findsOneWidget);
      expect(pageText('Second'), findsNothing);
      expect(pageText('Third'), findsOneWidget);
    });
  });

  group('Requirement: Events page list', () {
    testWidgets('Row with time', (tester) async {
      await _Fixture.serving(
        tester: tester,
        storedValues: inDanish,
        calendar: CalendarEvents(
          events: [
            aCalendarEventDto(
              slug: _eventX,
              date: const WireText('2026-10-03'),
              time: const WireText('19:30:00'),
            ),
          ],
        ),
      );

      expect(
        find.descendant(
          of: eventRow(_eventX),
          matching: find.text('03. okt. 2026 19:30'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Row without time or thumbnail', (tester) async {
      await _Fixture.serving(
        tester: tester,
        calendar: CalendarEvents(
          events: [
            aCalendarEventDto(
              slug: _eventX,
              date: const WireText('2026-10-03'),
              time: const WireText(''),
            ),
          ],
        ),
      );

      final row = eventRow(_eventX);

      expect(
        find.descendant(of: row, matching: find.text('03. Oct 2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byKey(const Key('thumbnail-fallback')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byKey(const Key('thumbnail-remote')),
        ),
        findsNothing,
      );
    });

    testWidgets('Loading bar while fetching', (tester) async {
      final fixture = await _Fixture.openHeld(tester: tester);

      expect(fixture.loadingStatus, 'Loading events…');
      expect(find.byKey(const Key('events-loading')), findsOneWidget);

      await fixture.releaseCalendar();

      expect(find.byKey(_loadingBar), findsNothing);
      expect(pageText('KOKNA 31'), findsOneWidget);
    });

    testWidgets('Empty feed', (tester) async {
      await _Fixture.serving(
        tester: tester,
        calendar: const CalendarEvents(events: []),
      );

      expect(pageText('No upcoming events'), findsOneWidget);
    });
  });

  group('Requirement: Open event', () {
    testWidgets('Tap opens the event page', (tester) async {
      final fixture = await _Fixture.serving(
        tester: tester,
        calendar: const CalendarEvents(
          events: [
            CalendarEventDto(
              eventName: 'X',
              eventStartDate: '2026-10-03',
              url: 'https://nadanmark.dk/event/x',
            ),
          ],
        ),
      );

      await fixture.tapEvent(name: const NaLabel('X'));

      expect(fixture.openedInApp, [Uri.parse('https://nadanmark.dk/event/x')]);
    });
  });

  group('Requirement: Home preview', () {
    testWidgets('First three events', (tester) async {
      await _Fixture.open(tester: tester, location: eventsHomePath);

      expect(homeEventNames(tester), const [
        EventName('KOKNA 31'),
        EventName('Julemøde i Aarhus'),
        EventName('Nytårsfest'),
      ]);
    });

    testWidgets('Card opens the Events page', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: eventsHomePath,
      );

      await fixture.openFirstHomeCard();

      expect(
        find.descendant(
          of: find.byType(NaHeaderBar),
          matching: find.text('Events'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('events-list')), findsOneWidget);
    });

    testWidgets('No events on Home', (tester) async {
      await _Fixture.serving(
        tester: tester,
        location: eventsHomePath,
        calendar: const CalendarEvents(events: []),
      );

      expect(find.byKey(_homeEvents), findsNothing);
    });
  });

  group('Requirement: Failure handling', () {
    testWidgets('Offline events page', (tester) async {
      final fixture = await _Fixture.serving(
        tester: tester,
        calendar: const WordPressUnreachable(),
      );

      expect(pageText('Could not load the events'), findsOneWidget);
      expect(pageText('TRY AGAIN'), findsOneWidget);

      await fixture.retryServing(
        calendar: CalendarEvents(events: [aCalendarEventDto()]),
      );

      expect(fixture.calendarRequests, hasLength(2));
      expect(pageText('Konvent'), findsOneWidget);
    });

    testWidgets('Offline Home', (tester) async {
      await _Fixture.serving(
        tester: tester,
        location: eventsHomePath,
        calendar: const WordPressError(status: HttpStatus(500)),
        storedValues: {
          ...inEnglish,
          ...storedProfiles(entries: [aCleantimeProfile()]),
        },
      );

      expect(find.byKey(const Key('welcome-title')), findsOneWidget);
      expect(find.byKey(homeCarousel), findsOneWidget);
      expect(find.byKey(const Key('jft-preview-card')), findsOneWidget);
      expect(find.byKey(_homeEvents), findsNothing);
    });
  });
}

const EventSlug _eventX = EventSlug('x');

const MimicCredentials _userPass = MimicCredentials('user:pass');

const Key _loadingBar = Key('global-loading-bar');

const Key _homeEvents = Key('home-events-carousel');

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required EventsApp page,
  }) : _tester = tester,
       _page = page;

  final WidgetTester _tester;
  final EventsApp _page;

  static Future<_Fixture> open({
    required WidgetTester tester,
    RoutePath location = eventsPath,
    WordPressEndpoints endpoints = testWordPressEndpoints,
    MimicCredentials credentials = testWordPressCredentials,
  }) => _open(
    tester: tester,
    wordpress: WordPressMimic(credentials: credentials),
    location: location,
    endpoints: endpoints,
  );

  static Future<_Fixture> serving({
    required WidgetTester tester,
    required WordPressReply calendar,
    RoutePath location = eventsPath,
    Map<String, String> storedValues = inEnglish,
  }) => _open(
    tester: tester,
    wordpress: WordPressMimic()..calendar = calendar,
    location: location,
    storedValues: storedValues,
  );

  static Future<_Fixture> openHeld({required WidgetTester tester}) {
    final wordpress = WordPressMimic()..holdCalendar();
    return _open(
      tester: tester,
      wordpress: wordpress,
      settleWith: AppSettle.frames,
    );
  }

  static Future<_Fixture> _open({
    required WidgetTester tester,
    required WordPressMimic wordpress,
    RoutePath location = eventsPath,
    Map<String, String> storedValues = inEnglish,
    WordPressEndpoints endpoints = testWordPressEndpoints,
    AppSettle settleWith = AppSettle.idle,
  }) async {
    final page = await pumpEventsApp(
      tester: tester,
      wordpress: wordpress,
      location: location,
      storedValues: storedValues,
      endpoints: endpoints,
      settleWith: settleWith,
    );
    return _Fixture._(tester: tester, page: page);
  }

  List<WordPressRequest> get calendarRequests =>
      _page.wordpress.calendarRequests;

  List<Uri> get openedInApp => _page.app.links.openedInApp;

  String get loadingStatus =>
      _tester.widget<NaIndeterminateBar>(find.byKey(_loadingBar)).statusText;

  Future<void> openFromMenu({required NaLabel page}) async {
    await openMenu(_tester);
    await _tester.tap(inMenu(find.text(page.value)));
    await drain(_tester);
    await settle(_tester);
  }

  Future<void> releaseCalendar() async {
    switch (_page.wordpress.calendar) {
      case final WordPressHeld held:
        held.release();
      case WordPressReply():
        fail('the calendar is not held');
    }
    await drain(_tester);
    await settle(_tester);
  }

  Future<void> retryServing({required WordPressReply calendar}) async {
    _page.wordpress.calendar = calendar;
    await _tester.tap(pageText('TRY AGAIN'));
    await drain(_tester);
    await settle(_tester);
  }

  Future<void> tapEvent({required NaLabel name}) async {
    await _tester.tap(pageText(name.value));
    await _tester.pump();
  }

  Future<void> openFirstHomeCard() async {
    final card = homeEventCard(const CardPosition(0));
    await _tester.scrollUntilVisible(
      card,
      200,
      scrollable: inPage(find.byType(Scrollable)).first,
    );
    await _tester.tap(card);
    await settle(_tester);
  }
}
