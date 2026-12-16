@Tags(['unit'])
library;

import 'package:adapter_bmlt/adapter_bmlt.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('Requirement: BMLT endpoints', () {
    test('Radius query carries the exact parameters', () async {
      final fixture = _Fixture(reply: aNearbyBmltResponse());

      final outcome = await fixture.searchAround();

      expect((outcome as Ok<List<Meeting>, Failure>).value, hasLength(3));
      expect(
        fixture.request,
        'https://tomato.example/json/?switcher=GetSearchResults'
        '&geo_width_km=15&long_val=8.4606976&lat_val=55.476224'
        '&sort_keys=longitude,latitude&callingApp=bmlt_search_3_ionic',
      );
    });

    test('coordinates keep their shortest decimal form', () async {
      final fixture = _Fixture();

      await fixture.searchAround(
        centre: aGeoPoint(
          latitude: const Latitude(56.15),
          longitude: const Longitude(10.2),
        ),
        radius: const Km(30),
      );

      expect(
        fixture.request,
        'https://tomato.example/json/?switcher=GetSearchResults'
        '&geo_width_km=30&long_val=10.2&lat_val=56.15'
        '&sort_keys=longitude,latitude&callingApp=bmlt_search_3_ionic',
      );
    });

    test('Empty object means no meetings', () async {
      final fixture = _Fixture();

      final outcome = await fixture.searchAround();

      expect((outcome as Ok<List<Meeting>, Failure>).value, isEmpty);
    });
  });

  group('Failures', () {
    test('an unreachable server is a network failure', () async {
      final fixture = _Fixture(reply: const BmltUnreachable());

      final outcome = await fixture.searchAround();

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        isA<NetworkFailure>(),
      );
    });

    test('a body that is not JSON is a decode failure', () async {
      final fixture = _Fixture(reply: const BmltMalformed());

      final outcome = await fixture.searchAround();

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });

    test('JSON of the wrong shape is a decode failure', () async {
      final fixture = _Fixture(reply: const BmltServerError(statusCode: 200));

      final outcome = await fixture.searchAround();

      expect(
        (outcome as Err<List<Meeting>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });
  });
}

final class _Fixture {
  factory _Fixture({BmltReply reply = const BmltNoResults()}) {
    final mimic = BmltServerMimic()
      ..serve(endpoint: BmltEndpoint.nearby, reply: reply);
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

  const _Fixture._({
    required BmltServerMimic mimic,
    required DioMeetingSearch search,
  }) : _mimic = mimic,
       _search = search;

  final BmltServerMimic _mimic;
  final DioMeetingSearch _search;

  String get request => '${_mimic.requests.single}';

  Future<Outcome<List<Meeting>, Failure>> searchAround({
    GeoPoint centre = GeoPoint.searchFallback,
    Km radius = const Km(15),
  }) => _search.nearbyMeetings(centre: centre, radius: radius);
}
