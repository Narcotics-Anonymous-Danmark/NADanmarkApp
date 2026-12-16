@Tags(['unit'])
library;

import 'package:feature_meetings/feature_meetings.dart';
import 'package:feature_meetings_map/feature_meetings_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('Initial camera', () {
    test('the camera is placed while locating', () async {
      final fixture = _Fixture(delivery: _aarhusAfterThreeSeconds);

      await fixture.open();

      expect(fixture.state.stage, const PlacingCamera());
      expect(fixture.started, [BusyActivity.locating]);
    });

    test('a position in time centres the map at zoom 8', () async {
      final fixture = _Fixture(delivery: _aarhusAfterThreeSeconds);
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 3));

      expect(
        fixture.state.stage,
        const MapDrawn(
          initial: MapCamera(target: _aarhus, zoom: MapZoom.initial),
          myLocation: MyLocationLayer.shown,
        ),
      );
      expect(fixture.ended, [BusyActivity.locating]);
    });

    test('the camera waits up to ten seconds for a fix', () async {
      final fixture = _Fixture(delivery: const FixNever());
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 9));

      expect(fixture.state.stage, const PlacingCamera());
    });

    test('a timeout draws the default coordinates', () async {
      final fixture = _Fixture(delivery: const FixNever());
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 9));
      await fixture.advance(by: const Duration(seconds: 1));

      expect(
        fixture.state.stage,
        const MapDrawn(
          initial: _fallbackCamera,
          myLocation: MyLocationLayer.shown,
        ),
      );
      expect(fixture.ended, [BusyActivity.locating]);
    });

    test('a fix after the timeout is ignored', () async {
      final fixture = _Fixture(
        delivery: const FixAfter(
          delay: Duration(seconds: 15),
          fix: Located(point: _aarhus),
        ),
      );
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 20));

      expect((fixture.state.stage as MapDrawn).initial, _fallbackCamera);
    });

    test('a failed fix draws the default coordinates at once', () async {
      final fixture = _Fixture();

      await fixture.open();

      expect((fixture.state.stage as MapDrawn).initial, _fallbackCamera);
    });

    test('without permission the map draws without a prompt', () async {
      final fixture = _Fixture(access: LocationAccess.askable);

      await fixture.open();

      expect(
        fixture.state.stage,
        const MapDrawn(
          initial: _fallbackCamera,
          myLocation: MyLocationLayer.hidden,
        ),
      );
      expect(fixture.permissionRequests, const CallCount(0));
      expect(fixture.positionRequests, const CallCount(0));
      expect(fixture.started, isEmpty);
    });
  });

  group('Searching', () {
    test('the first idle searches with the auto radius', () async {
      final fixture = _Fixture();
      await fixture.open();

      await fixture.drawSurface(viewport: _fortyKmTall);

      expect(fixture.queries.single.centre, GeoPoint.searchFallback);
      expect(fixture.queries.single.radius.code, '22');
    });

    test('the first search succeeds', () async {
      final fixture = _Fixture();
      await fixture.open();

      await fixture.drawSurface(viewport: _fortyKmTall);

      expect(fixture.state.status, MapSearchStatus.searched);
    });

    test('the first search shows the loading activity once', () async {
      final fixture = _Fixture();
      await fixture.open();

      await fixture.drawSurface(viewport: _fortyKmTall);

      expect(fixture.findingMeetingsStarted, hasLength(1));
      expect(fixture.findingMeetingsEnded, hasLength(1));
    });

    test('a small pan keeps the pins', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface(viewport: _fortyKmTall);

      await fixture.moveTo(
        map: map,
        camera: MapCamera(
          target: GeoPoint.searchFallback.shifted(north: const _KmShift(1)),
          zoom: MapZoom.initial,
        ),
      );

      expect(fixture.queries, hasLength(1));
    });

    test('a large pan searches again', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface(viewport: _fortyKmTall);

      await fixture.moveTo(
        map: map,
        camera: MapCamera(
          target: GeoPoint.searchFallback.shifted(north: const _KmShift(3)),
          zoom: MapZoom.initial,
        ),
      );

      expect(fixture.queries, hasLength(2));
    });

    test('zooming in does not search again', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.moveTo(
        map: map,
        camera: const MapCamera(
          target: GeoPoint.searchFallback,
          zoom: MapZoom(9),
        ),
      );

      expect(fixture.queries, hasLength(1));
    });

    test('zooming out searches again', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.moveTo(
        map: map,
        camera: const MapCamera(
          target: GeoPoint.searchFallback,
          zoom: MapZoom(7),
        ),
      );

      expect(fixture.queries, hasLength(2));
    });

    test('pins are placed for visible spots only', () async {
      final fixture = _Fixture(
        spots: [
          MeetingSpot(
            id: const MeetingId(1),
            point: GeoPoint.searchFallback.shifted(north: const _KmShift(5)),
          ),
          MeetingSpot(
            id: const MeetingId(2),
            point: GeoPoint.searchFallback.shifted(east: const _KmShift(30)),
          ),
          MeetingSpot(
            id: const MeetingId(3),
            point: GeoPoint.searchFallback.shifted(north: const _KmShift(900)),
          ),
        ],
      );
      await fixture.open();

      await fixture.drawSurface();

      expect(fixture.markerKeys, ['pin-1', 'pin-2']);
    });

    test('close pins are clustered', () async {
      final fixture = _Fixture(spots: _closeSpots);
      await fixture.open();

      await fixture.drawSurface();

      expect(fixture.markerKeys, ['cluster-1']);
    });

    test('pins re-cluster after a zoom without a new search', () async {
      final fixture = _Fixture(spots: _closeSpots);
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.moveTo(
        map: map,
        camera: const MapCamera(
          target: GeoPoint.searchFallback,
          zoom: MapZoom.clusteringLimit,
        ),
      );

      expect(fixture.queries, hasLength(1));
      expect(fixture.markerKeys, ['pin-1', 'pin-2', 'pin-3']);
    });

    test('a failure shows the error', () async {
      final fixture = _Fixture(spots: _oneSpot, search: _Search.failsOnce);
      await fixture.open();

      await fixture.drawSurface();

      expect(fixture.state.status, MapSearchStatus.failed);
      expect(fixture.findingMeetingsEnded, hasLength(1));
    });

    test('retry after a failure searches again', () async {
      final fixture = _Fixture(spots: _oneSpot, search: _Search.failsOnce);
      await fixture.open();
      await fixture.drawSurface();

      await fixture.retry();

      expect(fixture.state.status, MapSearchStatus.searched);
      expect(fixture.markerKeys, ['pin-1']);
    });

    test('a newer search shows its pins while an older one waits', () async {
      final fixture = _Fixture(search: _Search.olderThenNewer)..holdSpots();
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.moveTo(map: map, camera: _thirtyKmNorth);

      expect(fixture.markerKeys, ['pin-2']);
    });

    test('an older result is discarded', () async {
      final fixture = _Fixture(search: _Search.olderThenNewer);
      final gate = fixture.holdSpots();
      await fixture.open();
      final map = await fixture.drawSurface();
      await fixture.moveTo(map: map, camera: _thirtyKmNorth);

      gate.open();
      await _Fixture.flush();

      expect(fixture.markerKeys, ['pin-2']);
    });

    test('leaving during a search ends the loading activity', () async {
      final fixture = _Fixture()..holdSpots();
      final map = await fixture.watchMapOnly();
      await fixture.drawSurface();

      map.close();
      await _Fixture.flush();

      expect(fixture.started, contains(BusyActivity.findingMeetings));
      expect(fixture.ended, contains(BusyActivity.findingMeetings));
    });
  });

  group('Taps', () {
    test('a pin asks for the details of all its meetings', () async {
      final fixture = _Fixture(
        spots: const [
          MeetingSpot(id: MeetingId(7), point: GeoPoint.searchFallback),
          MeetingSpot(id: MeetingId(8), point: GeoPoint.searchFallback),
        ],
      );
      await fixture.open();
      await fixture.drawSurface();

      fixture.tap(marker: const MarkerKey('pin-7'));

      expect(
        (fixture.state.details as DetailsFor).meetings,
        MeetingIds(ids: const [MeetingId(7), MeetingId(8)]),
      );
    });

    test('a cluster fits its pins', () async {
      final fixture = _Fixture(spots: _closeSpots);
      await fixture.open();
      final map = await fixture.drawSurface();

      fixture.tap(marker: const MarkerKey('cluster-1'));
      await _Fixture.flush();

      expect(
        map.fits.single,
        MapBounds(
          southWest: GeoPoint.searchFallback.shifted(
            north: const _KmShift(0.2),
          ),
          northEast: GeoPoint.searchFallback.shifted(
            north: const _KmShift(0.6),
          ),
        ),
      );
      expect(fixture.state.details, const NoDetails());
    });

    test('an unknown key does nothing', () async {
      final fixture = _Fixture();
      await fixture.open();
      await fixture.drawSurface();

      fixture.tap(marker: const MarkerKey('pin-404'));

      expect(fixture.state.details, const NoDetails());
    });
  });

  group('Places', () {
    test('choosing a place moves to zoom 10', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.choose(prediction: aarhusPlace.prediction);

      expect(map.moves, [
        MapCamera(target: aarhusPlace.point, zoom: MapZoom.place),
      ]);
    });

    test('choosing a place drops a marker', () async {
      final fixture = _Fixture();
      await fixture.open();
      await fixture.drawSurface();

      await fixture.choose(prediction: aarhusPlace.prediction);

      expect(
        fixture.state.markers.last,
        PlaceMarker(
          description: aarhusPlace.description,
          point: aarhusPlace.point,
        ),
      );
    });

    test('choosing a place opens its info window', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.choose(prediction: aarhusPlace.prediction);

      expect(map.infoWindows[MarkerKey.place], InfoWindowState.shown);
    });

    test('choosing a place fills the query and hides suggestions', () async {
      final fixture = _Fixture();
      await fixture.open();
      await fixture.drawSurface();

      await fixture.choose(prediction: aarhusPlace.prediction);

      expect(
        fixture.placeSearch,
        PlaceSearchState(
          query: PlaceQuery(aarhusPlace.description.value),
          suggestions: const NoSuggestions(),
        ),
      );
    });

    test('choosing a place searches around it', () async {
      final fixture = _Fixture();
      await fixture.open();
      await fixture.drawSurface();

      await fixture.choose(prediction: aarhusPlace.prediction);

      expect(fixture.queries, hasLength(2));
    });

    test('tapping the place marker hides its info window', () async {
      final fixture = _Fixture();
      await fixture.open();
      final map = await fixture.drawSurface();
      await fixture.choose(prediction: aarhusPlace.prediction);

      fixture.tap(marker: MarkerKey.place);
      await _Fixture.flush();

      expect(map.infoWindows[MarkerKey.place], InfoWindowState.hidden);
    });

    test('typing waits 300 ms before asking', () async {
      final fixture = _Fixture();
      await fixture.open();
      fixture.places
        ..type(query: const PlaceQuery('A'))
        ..type(query: const PlaceQuery('Aa'))
        ..type(query: const PlaceQuery('Aar'));

      await fixture.advance(by: const Duration(milliseconds: 299));

      expect(fixture.predictionQueries, isEmpty);
    });

    test('typing asks in the app language', () async {
      final fixture = _Fixture(storedValues: {'language': 'en'});
      await fixture.open();
      fixture.places
        ..type(query: const PlaceQuery('A'))
        ..type(query: const PlaceQuery('Aa'))
        ..type(query: const PlaceQuery('Aar'));

      await fixture.advance(by: const Duration(milliseconds: 299));
      await fixture.advance(by: const Duration(milliseconds: 1));

      expect(fixture.predictionQueries, const [
        PredictionsQuery(query: PlaceQuery('Aar'), language: Language.english),
      ]);
    });

    test('the predictions become the suggestions', () async {
      final fixture = _Fixture();
      await fixture.open();
      fixture.places.type(query: const PlaceQuery('Aar'));

      await fixture.advance(by: const Duration(milliseconds: 300));

      expect(
        fixture.placeSearch.suggestions,
        Suggestions(
          predictions: [aarhusPlace.prediction, aarhusCentrePlace.prediction],
        ),
      );
    });

    test('an empty query hides the suggestions', () async {
      final fixture = _Fixture();
      await fixture.open();
      fixture.places.type(query: const PlaceQuery('Aar'));
      await fixture.advance(by: const Duration(milliseconds: 300));

      fixture.places.type(query: PlaceQuery.empty);

      expect(fixture.placeSearch.suggestions, const NoSuggestions());
    });

    test('clearing before the pause sends nothing', () async {
      final fixture = _Fixture();
      await fixture.open();
      fixture.places
        ..type(query: const PlaceQuery('Aar'))
        ..type(query: PlaceQuery.empty);

      await fixture.advance(by: const Duration(seconds: 1));

      expect(fixture.predictionQueries, isEmpty);
    });

    test('an older answer never replaces a newer one', () async {
      final fixture = _Fixture();
      await fixture.open();
      final gate = fixture.holdPredictions();
      fixture.places.type(query: const PlaceQuery('Aar'));
      await fixture.advance(by: const Duration(milliseconds: 300));
      fixture.places.type(query: const PlaceQuery('Ode'));
      await fixture.advance(by: const Duration(milliseconds: 300));

      gate.open();
      await _Fixture.flush();

      expect(
        fixture.placeSearch.suggestions,
        Suggestions(predictions: [odensePlace.prediction]),
      );
    });

    test('a failed lookup shows no suggestions', () async {
      final fixture = _Fixture(places: PlacesAnswer.failing);
      await fixture.open();
      await fixture.drawSurface();
      fixture.places.type(query: const PlaceQuery('Aar'));

      await fixture.advance(by: const Duration(milliseconds: 300));

      expect(fixture.placeSearch.suggestions, const NoSuggestions());
    });

    test('a failed place lookup leaves the map', () async {
      final fixture = _Fixture(places: PlacesAnswer.failing);
      await fixture.open();
      final map = await fixture.drawSurface();

      await fixture.choose(prediction: aarhusPlace.prediction);

      expect(map.moves, isEmpty);
      expect(fixture.state.markers.whereType<PlaceMarker>(), isEmpty);
    });
  });
}

extension type const _KmShift(double value) {}

extension on GeoPoint {
  static const double _degreesPerKm = 0.008993203354928916;

  GeoPoint shifted({
    _KmShift north = const _KmShift(0),
    _KmShift east = const _KmShift(0),
  }) => GeoPoint(
    latitude: Latitude(latitude.value + north.value * _degreesPerKm),
    longitude: Longitude(
      longitude.value + east.value * _degreesPerKm * 1.77,
    ),
  );
}

const GeoPoint _aarhus = GeoPoint(
  latitude: Latitude(56.15),
  longitude: Longitude(10.2),
);

const MapCamera _fallbackCamera = MapCamera(
  target: GeoPoint.searchFallback,
  zoom: MapZoom.initial,
);

const FixDelivery _aarhusAfterThreeSeconds = FixAfter(
  delay: Duration(seconds: 3),
  fix: Located(point: _aarhus),
);

const List<MeetingSpot> _oneSpot = [
  MeetingSpot(id: MeetingId(1), point: GeoPoint.searchFallback),
];

final ViewportScript _fortyKmTall = ViewportFixed(
  bounds: MapBounds(
    southWest: GeoPoint.searchFallback.shifted(north: const _KmShift(-20)),
    northEast: GeoPoint.searchFallback.shifted(north: const _KmShift(20)),
  ),
);

final List<MeetingSpot> _closeSpots = [
  MeetingSpot(
    id: const MeetingId(1),
    point: GeoPoint.searchFallback.shifted(north: const _KmShift(0.2)),
  ),
  MeetingSpot(
    id: const MeetingId(2),
    point: GeoPoint.searchFallback.shifted(north: const _KmShift(0.4)),
  ),
  MeetingSpot(
    id: const MeetingId(3),
    point: GeoPoint.searchFallback.shifted(north: const _KmShift(0.6)),
  ),
];

final MapCamera _thirtyKmNorth = MapCamera(
  target: GeoPoint.searchFallback.shifted(north: const _KmShift(30)),
  zoom: MapZoom.initial,
);

enum _Search { answers, failsOnce, olderThenNewer }

final class _Fixture {
  factory _Fixture({
    LocationAccess access = LocationAccess.granted,
    FixDelivery delivery = const FixAtOnce(fix: NoFix()),
    List<MeetingSpot> spots = const [],
    _Search search = _Search.answers,
    PlacesAnswer places = PlacesAnswer.known,
    Map<String, String> storedValues = const {},
  }) {
    final harness = TestContainer.build(storedValues: storedValues);
    addTearDown(harness.dispose);
    harness.geolocation
      ..currentAccess = access
      ..delivery = delivery;
    harness.meetingSearch.spots = Ok(value: spots);
    switch (search) {
      case _Search.answers:
        break;
      case _Search.failsOnce:
        harness.meetingSearch.queueSpots(
          result: const Err(error: NetworkFailure(detail: 'down')),
        );
      case _Search.olderThenNewer:
        harness.meetingSearch
          ..queueSpots(result: const Ok(value: _oneSpot))
          ..queueSpots(
            result: Ok(
              value: [
                MeetingSpot(
                  id: const MeetingId(2),
                  point: GeoPoint.searchFallback.shifted(
                    north: const _KmShift(30),
                  ),
                ),
              ],
            ),
          );
    }
    harness.places.answer = places;
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  MapSearchState get state => _harness.read(mapSearchProvider);

  PlaceSearchState get placeSearch => _harness.read(placeSearchProvider);

  PlaceSearchController get places =>
      _harness.read(placeSearchProvider.notifier);

  List<SpotsQuery> get queries =>
      List.unmodifiable(_harness.meetingSearch.spotsQueries);

  List<PredictionsQuery> get predictionQueries =>
      _harness.places.predictionQueries;

  CallCount get permissionRequests => _harness.geolocation.requestCalls;

  CallCount get positionRequests => _harness.geolocation.positionCalls;

  List<BusyActivity> get started => List.unmodifiable(
    _harness.events.recordedOf<BusyStarted>().map((event) => event.activity),
  );

  List<BusyActivity> get ended => List.unmodifiable(
    _harness.events.recordedOf<BusyEnded>().map((event) => event.activity),
  );

  Iterable<BusyActivity> get findingMeetingsStarted =>
      started.where((activity) => activity == BusyActivity.findingMeetings);

  Iterable<BusyActivity> get findingMeetingsEnded =>
      ended.where((activity) => activity == BusyActivity.findingMeetings);

  List<String> get markerKeys =>
      state.markers.map((marker) => marker.key.value).toList();

  PortGate holdSpots() => _harness.meetingSearch.holdSpots();

  PortGate holdPredictions() => _harness.places.holdPredictions();

  Future<void> open() async {
    final map = await watchMapOnly();
    final places = _harness.container.listen(
      placeSearchProvider,
      (previous, next) {},
    );
    addTearDown(map.close);
    addTearDown(places.close);
    await flush();
  }

  Future<ProviderSubscription<MapSearchState>> watchMapOnly() async {
    final map = _harness.container.listen(
      mapSearchProvider,
      (previous, next) {},
    );
    await flush();
    return map;
  }

  Future<void> advance({required Duration by}) async {
    _harness.time.advance(by: by);
    await flush();
  }

  Future<MapSurfaceMimic> drawSurface({
    ViewportScript viewport = const ViewportFromZoom(),
  }) async {
    final controller = _harness.read(mapSearchProvider.notifier);
    final initial = switch (state.stage) {
      MapDrawn(:final initial) => initial,
      PlacingCamera() => fail('map not drawn'),
    };
    final map = MapSurfaceMimic(camera: initial)
      ..viewport = viewport
      ..connect(events: controller);
    controller
      ..created(handle: map)
      ..cameraMoved(camera: initial)
      ..cameraIdle();
    await flush();
    return map;
  }

  Future<void> moveTo({
    required MapSurfaceMimic map,
    required MapCamera camera,
  }) async {
    map.moveCamera(to: camera);
    await flush();
  }

  void tap({required MarkerKey marker}) =>
      _harness.read(mapSearchProvider.notifier).markerTapped(marker: marker);

  Future<void> retry() async {
    await _harness.read(mapSearchProvider.notifier).retry();
    await flush();
  }

  Future<void> choose({required PlacePrediction prediction}) async {
    await places.choose(prediction: prediction);
    await flush();
  }

  static Future<void> flush() async {
    for (var turn = 0; turn < 10; turn += 1) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}
