@Tags(['unit'])
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('sample calendar', () {
    test('has five events in feed order', () {
      final events = calendarEventsOf(dtos: sampleCalendar);

      expect(events.map((event) => event.name), const [
        EventName('KOKNA 31'),
        EventName('Julemøde i Aarhus'),
        EventName('Nytårsfest'),
        EventName('Servicekonference'),
        EventName('NA Camp 2027'),
      ]);
    });

    test('has events with and without thumbnails and times', () {
      final events = calendarEventsOf(dtos: sampleCalendar);

      expect(events.first.thumbnail, isA<ThumbnailAt>());
      expect(events[2].start, const NoStartTime());
    });

    test('builders default to one timed event', () {
      final event = aCalendarEvent();

      expect(event.name, const EventName('Konvent'));
      expect(event.page, const EventSlug('konvent').pageUrl);
      expect(event.thumbnail, const NoThumbnail());
    });
  });

  group('EventsFeedMimic', () {
    test('serves the sample', () async {
      final fixture = _Fixture();

      final outcome = await fixture.feed.events(
        category: EventCategory.recovery,
      );

      expect(outcome, isA<Ok<List<CalendarEvent>, Failure>>());
    });

    test('records every load and its category', () async {
      final fixture = _Fixture();

      await fixture.feed.events(category: EventCategory.recovery);

      expect(fixture.feed.loads, const CallCount(1));
      expect(fixture.feed.categories, [EventCategory.recovery]);
    });

    test('a held feed answers only after release', () async {
      final fixture = _Fixture();
      final hold = fixture.feed.hold();
      final answers = <Outcome<List<CalendarEvent>, Failure>>[];
      unawaited(
        fixture.feed.events(category: EventCategory.recovery).then(answers.add),
      );

      await Future<void>.delayed(Duration.zero);
      final before = List.of(answers);
      hold.release();
      await Future<void>.delayed(Duration.zero);

      expect(before, isEmpty);
      expect(answers, hasLength(1));
    });
  });

  group('WordPressMimic calendar', () {
    test('serves the sample calendar', () async {
      final fixture = _Fixture();

      final response = await fixture.getCalendar();

      expect(response.statusCode, 200);
      expect(response.data, contains('"event_name":"KOKNA 31"'));
    });

    test('records the request', () async {
      final fixture = _Fixture();

      await fixture.getCalendar();

      final request = fixture.wordPress.calendarRequests.single;
      expect(request.authorisation, Authorisation.accepted);
      expect(request.contentType, const MimicContentType('application/json'));
    });

    test('rejects wrong credentials', () async {
      final fixture = _Fixture();

      final forbidden = await fixture.getCalendar(
        credentials: const MimicCredentials('wrong:wrong'),
      );

      expect(forbidden.statusCode, 401);
    });

    test('rejects unknown categories', () async {
      final fixture = _Fixture();

      final unknown = await fixture.getCalendar(
        url: const _CalendarUrl(
          'https://wp.test/wp-json/wp/v2/calendar?category-slug=other',
        ),
      );

      expect(unknown.statusCode, 404);
    });

    test('serves a replaced calendar', () async {
      final fixture = _Fixture(calendar: _Calendar.oneKonvent);

      final served = await fixture.getCalendar();

      expect(served.data, contains('"event_name":"Konvent"'));
    });

    test('a held calendar answers only after release', () async {
      final fixture = _Fixture(calendar: _Calendar.oneKonvent);
      final held = fixture.wordPress.holdCalendar();
      final answers = <Response<String>>[];
      unawaited(fixture.getCalendar().then(answers.add));

      await Future<void>.delayed(const Duration(milliseconds: 10));
      final before = List.of(answers);
      held.release();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(before, isEmpty);
      expect(answers.single.data, contains('"event_name":"Konvent"'));
    });
  });
}

extension type const _CalendarUrl(String value) {}

const _CalendarUrl _recoveryCalendar = _CalendarUrl(
  'https://wp.test/wp-json/wp/v2/calendar?category-slug=bedringsarrangement',
);

enum _Calendar { sample, oneKonvent }

final class _Fixture {
  factory _Fixture({_Calendar calendar = _Calendar.sample}) {
    final wordPress = WordPressMimic();
    switch (calendar) {
      case _Calendar.sample:
        break;
      case _Calendar.oneKonvent:
        wordPress.calendar = CalendarEvents(events: [aCalendarEventDto()]);
    }
    return _Fixture._(
      wordPress: wordPress,
      dio: Dio()..httpClientAdapter = wordPress,
    );
  }

  _Fixture._({required this.wordPress, required Dio dio}) : _dio = dio;

  final WordPressMimic wordPress;
  final Dio _dio;
  final EventsFeedMimic feed = EventsFeedMimic.sample();

  Future<Response<String>> getCalendar({
    MimicCredentials credentials = testWordPressCredentials,
    _CalendarUrl url = _recoveryCalendar,
  }) => _dio.get<String>(
    url.value,
    options: Options(
      responseType: ResponseType.plain,
      contentType: Headers.jsonContentType,
      headers: {'Authorization': credentials.header},
      validateStatus: (status) => true,
    ),
  );
}
