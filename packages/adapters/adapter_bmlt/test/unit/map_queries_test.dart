@Tags(['unit'])
library;

import 'package:adapter_bmlt/adapter_bmlt.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('Requirement: Auto radius', () {
    test('Pins query carries the exact parameters', () async {
      final fixture = _Fixture();

      await fixture.search.meetingSpots(
        centre: GeoPoint.searchFallback,
        radius: const MapRadius(21.99999999),
      );

      expect(
        fixture.request,
        'https://tomato.example/json/?switcher=GetSearchResults'
        '&data_field_key=longitude,latitude,id_bigint&geo_width_km=22'
        '&long_val=8.4606976&lat_val=55.476224'
        '&sort_keys=longitude,latitude&callingApp=bmlt_search_3_ionic',
      );
    });

    test('the recorded rows decode to spots', () async {
      final fixture = _Fixture();

      final outcome = await fixture.spots();

      final spots = (outcome as Ok<List<MeetingSpot>, Failure>).value;
      expect(spots, hasLength(12));
      expect(spots.first.id, const MeetingId(43394));
    });

    test('an empty object is no spots', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.spots: const BmltNoResults()},
      );

      final outcome = await fixture.spots();

      expect((outcome as Ok<List<MeetingSpot>, Failure>).value, isEmpty);
    });

    test('an unreachable server keeps the network failure', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.spots: const BmltUnreachable()},
      );

      final outcome = await fixture.spots();

      expect(
        (outcome as Err<List<MeetingSpot>, Failure>).error,
        isA<NetworkFailure>(),
      );
    });

    test('a malformed body keeps the decode failure', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.spots: const BmltMalformed()},
      );

      final outcome = await fixture.spots();

      expect(
        (outcome as Err<List<MeetingSpot>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });
  });

  group('Requirement: Meeting details modal', () {
    test('By-id query carries every id', () async {
      final fixture = _Fixture();

      await fixture.search.meetingsById(
        ids: const [MeetingId(123), MeetingId(456)],
      );

      final request = fixture.sentRequest;
      expect(request.queryParametersAll['meeting_ids[]'], ['123', '456']);
      expect(request.queryParameters['switcher'], 'GetSearchResults');
    });

    test('the meetings come back in the server order', () async {
      final fixture = _Fixture(
        replies: {
          BmltEndpoint.byId: BmltRows.meetings(
            meetings: [aBmltMeetingDto(id: 456), aBmltMeetingDto(id: 123)],
          ),
        },
      );

      final outcome = await fixture.search.meetingsById(
        ids: const [MeetingId(123), MeetingId(456)],
      );

      expect(
        (outcome as Ok<List<Meeting>, Failure>).value.map((m) => m.id),
        const [MeetingId(456), MeetingId(123)],
      );
    });

    test('the default reply only holds the requested meetings', () async {
      final fixture = _Fixture();

      final outcome = await fixture.search.meetingsById(
        ids: const [MeetingId(115)],
      );

      expect(
        (outcome as Ok<List<Meeting>, Failure>).value.map((m) => m.id),
        const [MeetingId(115)],
      );
    });

    test('an unreachable server is a network failure', () async {
      final fixture = _Fixture(
        replies: {BmltEndpoint.byId: const BmltUnreachable()},
      );

      final outcome = await fixture.search.meetingsById(
        ids: const [MeetingId(1)],
      );

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        isA<NetworkFailure>(),
      );
    });
  });
}

final class _Fixture {
  factory _Fixture({Map<BmltEndpoint, BmltReply> replies = const {}}) {
    final mimic = BmltServerMimic();
    for (final MapEntry(:key, :value) in replies.entries) {
      mimic.serve(endpoint: key, reply: value);
    }
    return _Fixture._(
      mimic: mimic,
      search: DioMeetingSearch(
        dio: Dio()..httpClientAdapter = mimic,
        endpoints: const BmltEndpoints(
          denmark: BmltBaseUrl('https://denmark.example/json/'),
          tomato: BmltBaseUrl('https://tomato.example/json/'),
        ),
      ),
    );
  }

  const _Fixture._({required BmltServerMimic mimic, required this.search})
    : _mimic = mimic;

  final BmltServerMimic _mimic;
  final DioMeetingSearch search;

  String get request => '$sentRequest';

  Uri get sentRequest => _mimic.requests.single;

  Future<Outcome<List<MeetingSpot>, Failure>> spots() =>
      search.meetingSpots(centre: aGeoPoint(), radius: const MapRadius(5));
}
