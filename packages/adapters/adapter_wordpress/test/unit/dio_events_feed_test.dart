@Tags(['unit'])
library;

import 'package:adapter_wordpress/adapter_wordpress.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('Requirement: Calendar feed', () {
    group('request', () {
      test('Request carries basic auth', () async {
        final fixture = _Fixture(
          endpoints: const WordPressEndpoints(
            base: WordPressBaseUrl('https://www.nadanmark.dk'),
            credentials: BasicAuth(credentials: BasicCredentials('user:pass')),
          ),
          credentials: _userPass,
        );

        final outcome = await fixture.load();

        expect(outcome, isA<Ok<List<CalendarEvent>, Failure>>());
        expect(
          fixture.request.uri.toString(),
          'https://www.nadanmark.dk/wp-json/wp/v2/calendar'
          '?category-slug=bedringsarrangement',
        );
        expect(fixture.request.authorisation, Authorisation.accepted);
        expect(
          fixture.request.contentType,
          const MimicContentType('application/json'),
        );
      });

      test('basic credentials encode as a Basic header', () {
        expect(_userPass.header, 'Basic dXNlcjpwYXNz');
      });

      test('empty credentials send no Authorization header', () async {
        final fixture = _Fixture(
          endpoints: const WordPressEndpoints(
            base: WordPressBaseUrl('https://wp.test'),
            credentials: NoCredentials(),
          ),
        );

        final outcome = await fixture.load();

        expect(outcome, isA<Err<List<CalendarEvent>, Failure>>());
        expect(fixture.request.authorisation, Authorisation.missing);
      });
    });

    group('mapping', () {
      test('maps the sample calendar in feed order', () async {
        final fixture = _Fixture();

        final events = await fixture.loadEvents();

        expect(events, calendarEventsOf(dtos: sampleCalendar));
      });

      test('{} is empty', () async {
        final fixture = _Fixture.replying(
          calendar: const WordPressEmptyObject(),
        );

        final events = await fixture.loadEvents();

        expect(events, isEmpty);
      });
    });

    group('failures', () {
      test('server errors are network failures', () async {
        final fixture = _Fixture.replying(
          calendar: const WordPressError(status: HttpStatus(500)),
        );

        final outcome = await fixture.load();

        expect(outcome, _Fixture.failedWith(failure: isA<NetworkFailure>()));
      });

      test('unreachable servers are network failures', () async {
        final fixture = _Fixture.replying(
          calendar: const WordPressUnreachable(),
        );

        final outcome = await fixture.load();

        expect(outcome, _Fixture.failedWith(failure: isA<NetworkFailure>()));
      });

      test('malformed bodies are decode failures', () async {
        final fixture = _Fixture.replying(
          calendar: const WordPressMalformed(),
        );

        final outcome = await fixture.load();

        expect(outcome, _Fixture.failedWith(failure: isA<DecodeFailure>()));
      });
    });

    group('wordpressOverrides', () {
      test('binds the events feed', () {
        final container = ProviderContainer(
          overrides: wordpressOverrides(dio: Dio(), endpoints: _endpoints),
        );
        addTearDown(container.dispose);

        expect(container.read(eventsFeedPortProvider), isA<DioEventsFeed>());
      });
    });
  });
}

const WordPressEndpoints _endpoints = WordPressEndpoints(
  base: WordPressBaseUrl('https://wp.test/'),
  credentials: BasicAuth(credentials: BasicCredentials('test:test')),
);

const MimicCredentials _userPass = MimicCredentials('user:pass');

final class _Fixture {
  factory _Fixture({
    WordPressEndpoints endpoints = _endpoints,
    MimicCredentials credentials = testWordPressCredentials,
  }) {
    final mimic = WordPressMimic(credentials: credentials);
    return _Fixture._(
      mimic: mimic,
      feed: DioEventsFeed(
        dio: Dio()..httpClientAdapter = mimic,
        endpoints: endpoints,
      ),
    );
  }

  factory _Fixture.replying({required WordPressReply calendar}) {
    final fixture = _Fixture();
    fixture._mimic.calendar = calendar;
    return fixture;
  }

  const _Fixture._({
    required WordPressMimic mimic,
    required DioEventsFeed feed,
  }) : _mimic = mimic,
       _feed = feed;

  final WordPressMimic _mimic;
  final DioEventsFeed _feed;

  static Matcher failedWith({required Matcher failure}) =>
      isA<Err<List<CalendarEvent>, Failure>>().having(
        (err) => err.error,
        'error',
        failure,
      );

  WordPressRequest get request => _mimic.calendarRequests.single;

  Future<Outcome<List<CalendarEvent>, Failure>> load() =>
      _feed.events(category: EventCategory.recovery);

  Future<List<CalendarEvent>> loadEvents() async => switch (await load()) {
    Ok(:final value) => value,
    Err(:final error) => throw StateError('$error'),
  };
}
