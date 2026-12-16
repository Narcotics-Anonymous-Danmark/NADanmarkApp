@Tags(['unit'])
library;

import 'package:adapter_bmlt/adapter_bmlt.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('Requirement: BMLT endpoints', () {
    test('all meetings use the exact Denmark query', () async {
      final fixture = _Fixture();

      final outcome = await fixture.search.denmarkMeetings();

      expect((outcome as Ok<List<Meeting>, Failure>).value, hasLength(3));
      expect(
        fixture.request,
        'https://denmark.example/json/?switcher=GetSearchResults'
        '&sort_keys=weekday_tinyint,start_time',
      );
    });

    test('municipalities use the exact Denmark query', () async {
      final fixture = _Fixture();

      final outcome = await fixture.search.denmarkMunicipalities();

      expect(
        (outcome as Ok<List<MunicipalityName>, Failure>).value,
        hasLength(168),
      );
      expect(
        fixture.request,
        'https://denmark.example/json/?switcher=GetSearchResults'
        '&data_field_key=location_municipality'
        '&sort_keys=location_municipality',
      );
    });

    test('formats in both languages are concatenated', () async {
      final fixture = _Fixture();

      final outcome = await fixture.formats.formatRows();

      final rows = (outcome as Ok<List<FormatRow>, Failure>).value;
      expect(rows, hasLength(54));
      expect(rows.first.language, FormatLanguageCode.danish);
      expect(rows.last.language, FormatLanguageCode.english);
    });

    test('formats are fetched once per language', () async {
      final fixture = _Fixture();

      await fixture.formats.formatRows();

      expect(fixture.requests, [
        'https://denmark.example/json/?switcher=GetFormats&lang_enum=da',
        'https://denmark.example/json/?switcher=GetFormats&lang_enum=en',
      ]);
    });

    test('an empty object means no meetings', () async {
      final fixture = _Fixture.empty();

      final outcome = await fixture.search.denmarkMeetings();

      expect((outcome as Ok<List<Meeting>, Failure>).value, isEmpty);
    });

    test('an empty object means no formats', () async {
      final fixture = _Fixture.empty();

      final outcome = await fixture.formats.formatRows();

      expect((outcome as Ok<List<FormatRow>, Failure>).value, isEmpty);
    });
  });

  group('Failures', () {
    test('an unreachable server is a network failure', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.municipalities: const BmltUnreachable()},
      );

      final outcome = await fixture.search.denmarkMunicipalities();

      expect(
        (outcome as Err<List<MunicipalityName>, Failure>).error,
        isA<NetworkFailure>(),
      );
    });

    test('a server error is a network failure', () async {
      final fixture = _Fixture(
        replies: {
          BmltEndpoint.meetings: const BmltServerError(statusCode: 503),
        },
      );

      final outcome = await fixture.search.denmarkMeetings();

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        const NetworkFailure(
          detail:
              'https://denmark.example/json/?switcher=GetSearchResults'
              '&sort_keys=weekday_tinyint,start_time: badResponse',
        ),
      );
    });

    test('a body that is not JSON is a decode failure', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.meetings: const BmltMalformed()},
      );

      final outcome = await fixture.search.denmarkMeetings();

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });

    test('JSON of the wrong shape is a decode failure', () async {
      final fixture = _Fixture(
        replies: {
          BmltEndpoint.meetings: const BmltServerError(statusCode: 200),
        },
      );

      final outcome = await fixture.search.denmarkMeetings();

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });

    test('one failing language fails the formats fetch', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.formatsEnglish: const BmltUnreachable()},
      );

      final outcome = await fixture.formats.formatRows();

      expect(
        (outcome as Err<List<FormatRow>, Failure>).error,
        isA<NetworkFailure>(),
      );
    });

    test('a malformed formats body is a decode failure', () async {
      final fixture = _Fixture(
        replies: {
          BmltEndpoint.formatsDanish: const BmltServerError(statusCode: 200),
        },
      );

      final outcome = await fixture.formats.formatRows();

      expect(
        (outcome as Err<List<FormatRow>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });
  });

  group('bmltOverrides', () {
    test('binds both ports', () {
      final container = ProviderContainer(
        overrides: bmltOverrides(dio: Dio(), endpoints: _endpoints),
      );
      addTearDown(container.dispose);

      expect(
        container.read(meetingSearchPortProvider),
        isA<DioMeetingSearch>(),
      );
      expect(
        container.read(meetingFormatsPortProvider),
        isA<DioMeetingFormats>(),
      );
    });
  });
}

const BmltEndpoints _endpoints = BmltEndpoints(
  denmark: BmltBaseUrl('https://denmark.example/json/'),
  tomato: BmltBaseUrl('https://tomato.example/json/'),
);

final class _Fixture {
  factory _Fixture({Map<BmltEndpoint, BmltReply> replies = const {}}) {
    final mimic = BmltServerMimic();
    for (final MapEntry(:key, :value) in replies.entries) {
      mimic.serve(endpoint: key, reply: value);
    }
    final dio = Dio()..httpClientAdapter = mimic;
    return _Fixture._(
      mimic: mimic,
      search: DioMeetingSearch(dio: dio, endpoints: _endpoints),
      formats: DioMeetingFormats(dio: dio, endpoints: _endpoints),
    );
  }

  factory _Fixture.empty() => _Fixture(
    replies: {
      for (final endpoint in BmltEndpoint.values)
        endpoint: const BmltNoResults(),
    },
  );

  const _Fixture._({
    required BmltServerMimic mimic,
    required this.search,
    required this.formats,
  }) : _mimic = mimic;

  final BmltServerMimic _mimic;
  final DioMeetingSearch search;
  final DioMeetingFormats formats;

  String get request => '${_mimic.requests.single}';

  Iterable<String> get requests => _mimic.requests.map((uri) => '$uri');
}
