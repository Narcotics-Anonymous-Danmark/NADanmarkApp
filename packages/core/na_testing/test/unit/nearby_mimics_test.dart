@Tags(['unit'])
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('GeolocationMimic', () {
    test('reports the access it is built with', () async {
      final fixture = _Fixture(access: LocationAccess.askable);

      final access = await fixture.geolocation.access();

      expect(access, LocationAccess.askable);
    });

    test('reports the fix it is built with', () async {
      final fixture = _Fixture(access: LocationAccess.askable);

      final fix = await fixture.geolocation.currentPosition();

      expect(fix, const NoFix());
    });

    test('counts every call', () async {
      final fixture = _Fixture(access: LocationAccess.askable);

      await fixture.geolocation.access();
      await fixture.geolocation.currentPosition();

      expect(fixture.geolocation.accessCalls, const CallCount(1));
      expect(fixture.geolocation.positionCalls, const CallCount(1));
      expect(fixture.geolocation.calls, const CallCount(2));
    });

    test('a granted prompt grants access from then on', () async {
      final fixture = _Fixture(access: LocationAccess.askable);

      final answer = await fixture.geolocation.requestAccess();
      final later = await fixture.geolocation.access();

      expect(answer, LocationAccess.granted);
      expect(later, LocationAccess.granted);
      expect(fixture.geolocation.requestCalls, const CallCount(1));
    });

    test('a refused prompt refuses access from then on', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        answer: PromptAnswer.refuse,
      );

      final answer = await fixture.geolocation.requestAccess();
      final later = await fixture.geolocation.access();

      expect(answer, LocationAccess.refused);
      expect(later, LocationAccess.refused);
    });

    test('an ignored prompt never answers', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        answer: PromptAnswer.ignore,
      );
      var answered = 0;

      unawaited(
        fixture.geolocation.requestAccess().then((access) => answered += 1),
      );
      await Future<void>.delayed(Duration.zero);

      expect(answered, 0);
    });

    test('a fix that never comes leaves the call pending', () async {
      final fixture = _Fixture(delivery: const FixNever());
      var answered = 0;

      unawaited(
        fixture.geolocation.currentPosition().then((fix) => answered += 1),
      );
      await Future<void>.delayed(Duration.zero);

      expect(answered, 0);
    });
  });

  group('GeolocationMimic delayed fix', () {
    test('does not arrive before the test time reaches it', () async {
      final fixture = _Fixture(delivery: _fixAfter12Seconds);
      final fixes = fixture.collectFix();

      await fixture.advance(by: const Duration(seconds: 11));

      expect(fixes, isEmpty);
    });

    test('arrives when the test time reaches it', () async {
      final fixture = _Fixture(delivery: _fixAfter12Seconds);
      final fixes = fixture.collectFix();

      await fixture.advance(by: const Duration(seconds: 11));
      await fixture.advance(by: const Duration(seconds: 1));

      expect(fixes, [Located(point: _aarhus)]);
    });
  });

  group('TestContainer geolocation', () {
    test('binds the mimic', () {
      final fixture = _Fixture();

      expect(
        fixture.harness.read(geolocationPortProvider),
        same(fixture.harness.geolocation),
      );
    });

    test('grants access', () async {
      final fixture = _Fixture();

      final access = await fixture.harness.geolocation.access();

      expect(access, LocationAccess.granted);
    });

    test('has a fix', () async {
      final fixture = _Fixture();

      final fix = await fixture.harness.geolocation.currentPosition();

      expect(fix, Located(point: aGeoPoint()));
    });
  });

  group('MeetingSearchMimic nearby', () {
    test('serves the recorded meetings for any radius', () async {
      final fixture = _Fixture();

      final standard = await fixture.searchNearby(radius: const Km(15));

      expect((standard as Ok<List<Meeting>, Failure>).value, hasLength(3));
    });

    test('serves what it is told for a radius', () async {
      final fixture = _Fixture(
        searchNearby: const {Km(30): Ok(value: [])},
      );

      final wide = await fixture.searchNearby(radius: const Km(30));

      expect((wide as Ok<List<Meeting>, Failure>).value, isEmpty);
    });

    test('records each query', () async {
      final fixture = _Fixture();

      await fixture.searchNearby(radius: const Km(15));
      await fixture.searchNearby(radius: const Km(30));

      expect(fixture.search.nearbyQueries, [
        NearbyQuery(centre: aGeoPoint(), radius: const Km(15)),
        NearbyQuery(centre: aGeoPoint(), radius: const Km(30)),
      ]);
    });

    test('a query prints its radius and hashes by value', () async {
      final fixture = _Fixture();

      await fixture.searchNearby(radius: const Km(15));

      final query = fixture.search.nearbyQueries.single;
      expect(query.toString(), contains('15 km'));
      expect(
        query.hashCode,
        NearbyQuery(centre: aGeoPoint(), radius: const Km(15)).hashCode,
      );
    });

    test('a held nearby search answers only after its gate opens', () async {
      final fixture = _Fixture();
      final gate = fixture.search.holdNearby();
      var answered = 0;
      final pending = fixture
          .searchNearby(radius: const Km(15))
          .then((outcome) => answered += 1);

      await Future<void>.delayed(Duration.zero);
      final before = answered;
      gate.open();
      await pending;

      expect(before, 0);
      expect(answered, 1);
    });
  });

  group('BmltServerMimic nearby', () {
    test('serves the nearby rows for a radius query', () async {
      final fixture = _Fixture(
        serving: {BmltEndpoint.nearby: aNearbyBmltResponse()},
      );

      final rows = await fixture.nearbyRowCount(radius: const Km(15));

      expect(rows, const RowCount(3));
    });

    test('routes radius queries apart from the full Denmark list', () async {
      final fixture = _Fixture(
        serving: {BmltEndpoint.nearby: aNearbyBmltResponse()},
      );

      await fixture.nearbyRowCount(radius: const Km(15));

      expect(
        fixture.server.requestsTo(endpoint: BmltEndpoint.nearby).single,
        fixture.nearbyUri(radius: const Km(15)),
      );
      expect(
        fixture.server.requestsTo(endpoint: BmltEndpoint.meetings),
        isEmpty,
      );
    });

    test('serves different rows per radius, released out of order', () async {
      final fixture = _Fixture(
        servingNearby: {
          const Km(15): aNearbyBmltResponse(count: const RowCount(1)),
          const Km(30): aNearbyBmltResponse(count: const RowCount(2)),
        },
      );
      final narrow = fixture.server.holdNearby(radius: const Km(15));
      final wide = fixture.server.holdNearby(radius: const Km(30));
      final order = <RowCount>[];
      final first = fixture
          .nearbyRowCount(radius: const Km(15))
          .then(order.add);
      final second = fixture
          .nearbyRowCount(radius: const Km(30))
          .then(order.add);

      await Future<void>.delayed(Duration.zero);
      wide.release();
      await second;
      narrow.release();
      await first;

      expect(order, const [RowCount(2), RowCount(1)]);
    });

    test('an unknown radius falls back to the nearby reply', () async {
      final fixture = _Fixture(
        serving: const {BmltEndpoint.nearby: BmltNoResults()},
      );

      final response = await fixture.getNearby(radius: const Km(42));

      expect(response.data, '{}');
    });
  });
}

final GeoPoint _aarhus = aGeoPoint(
  latitude: const Latitude(56.15),
  longitude: const Longitude(10.2),
);

final FixAfter _fixAfter12Seconds = FixAfter(
  delay: const Duration(seconds: 12),
  fix: Located(point: _aarhus),
);

final class _Fixture {
  factory _Fixture({
    LocationAccess access = LocationAccess.granted,
    PromptAnswer answer = PromptAnswer.grant,
    FixDelivery delivery = const FixAtOnce(fix: NoFix()),
    Map<Km, Outcome<List<Meeting>, Failure>> searchNearby = const {},
    Map<BmltEndpoint, BmltReply> serving = const {},
    Map<Km, BmltReply> servingNearby = const {},
  }) {
    final time = TestTime.copenhagen(startAt: anInstant());
    final search = MeetingSearchMimic.recorded();
    searchNearby.forEach(
      (radius, result) => search.serveNearby(radius: radius, result: result),
    );
    final server = BmltServerMimic();
    serving.forEach(
      (endpoint, reply) => server.serve(endpoint: endpoint, reply: reply),
    );
    servingNearby.forEach(
      (radius, reply) => server.serveNearby(radius: radius, reply: reply),
    );
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    return _Fixture._(
      time: time,
      geolocation: GeolocationMimic(
        time: time,
        currentAccess: access,
        promptAnswer: answer,
        delivery: delivery,
      ),
      search: search,
      server: server,
      dio: Dio()..httpClientAdapter = server,
      harness: harness,
    );
  }

  const _Fixture._({
    required TestTime time,
    required this.geolocation,
    required this.search,
    required this.server,
    required Dio dio,
    required this.harness,
  }) : _time = time,
       _dio = dio;

  final TestTime _time;
  final GeolocationMimic geolocation;
  final MeetingSearchMimic search;
  final BmltServerMimic server;
  final Dio _dio;
  final TestContainer harness;

  List<PositionFix> collectFix() {
    final fixes = <PositionFix>[];
    unawaited(geolocation.currentPosition().then(fixes.add));
    return fixes;
  }

  Future<void> advance({required Duration by}) async {
    _time.advance(by: by);
    await Future<void>.delayed(Duration.zero);
  }

  Future<Outcome<List<Meeting>, Failure>> searchNearby({required Km radius}) =>
      search.nearbyMeetings(centre: aGeoPoint(), radius: radius);

  Uri nearbyUri({required Km radius}) => Uri.parse(
    'https://tomato.example/json/?switcher=GetSearchResults'
    '&geo_width_km=${radius.value}'
    '&long_val=8.4606976&lat_val=55.476224'
    '&sort_keys=longitude,latitude&callingApp=bmlt_search_3_ionic',
  );

  Future<Response<String>> getNearby({required Km radius}) =>
      _dio.getUri<String>(nearbyUri(radius: radius));

  Future<RowCount> nearbyRowCount({required Km radius}) async =>
      switch (jsonDecode((await getNearby(radius: radius)).data ?? '')) {
        final List<Object?> rows => RowCount(rows.length),
        final Object? other => fail('not a list: $other'),
      };
}
