@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Great-circle distance', () {
    test('uses the Maps SDK earth radius', () {
      expect(
        const GreatCircle().between(from: _copenhagen, to: _aarhus).value,
        closeTo(156942.945, 0.01),
      );
    });

    test('is zero for the same point', () {
      expect(
        const GreatCircle().between(from: _aarhus, to: _aarhus).value,
        0,
      );
    });
  });

  group('Auto radius', () {
    test('is 1.1 times the distance to the far-left corner', () {
      final radius = MapRadius.auto(
        target: GeoPoint.searchFallback,
        farLeft: GeoPoint.searchFallback.northBy(km: const Km(20)),
      );

      expect(radius.km, closeTo(22, 0.000001));
    });

    test('codes a whole auto radius without decimals', () {
      final radius = MapRadius.auto(
        target: GeoPoint.searchFallback,
        farLeft: GeoPoint.searchFallback.northBy(km: const Km(20)),
      );

      expect(radius.code, '22');
    });

    test('codes keep at most three decimals', () {
      expect(const MapRadius(15.51234).code, '15.512');
    });

    test('codes keep fewer decimals as they are', () {
      expect(const MapRadius(15.5).code, '15.5');
    });

    test('codes drop floating point noise', () {
      expect(const MapRadius(22.000000000000004).code, '22');
    });
  });

  group('Bounds', () {
    test('far left is the north-west corner', () {
      expect(
        _denmark.farLeft,
        const GeoPoint(latitude: Latitude(58), longitude: Longitude(8)),
      );
    });

    test('membership includes the edges', () {
      expect(
        _denmark.membershipOf(
          point: const GeoPoint(
            latitude: Latitude(54),
            longitude: Longitude(8),
          ),
        ),
        BoundsMembership.inside,
      );
    });

    test('a point within is inside', () {
      expect(
        _denmark.membershipOf(point: _copenhagen),
        BoundsMembership.inside,
      );
    });

    test('a point to the north is outside', () {
      expect(
        _denmark.membershipOf(
          point: const GeoPoint(
            latitude: Latitude(59),
            longitude: Longitude(10),
          ),
        ),
        BoundsMembership.outside,
      );
    });

    test('a point to the east is outside', () {
      expect(
        _denmark.membershipOf(
          point: const GeoPoint(
            latitude: Latitude(56),
            longitude: Longitude(14),
          ),
        ),
        BoundsMembership.outside,
      );
    });

    test('around spans the given points', () {
      expect(
        MapBounds.around(points: const [_copenhagen, _aarhus]),
        const MapBounds(
          southWest: GeoPoint(
            latitude: Latitude(55.6761),
            longitude: Longitude(10.2039),
          ),
          northEast: GeoPoint(
            latitude: Latitude(56.1629),
            longitude: Longitude(12.5683),
          ),
        ),
      );
    });

    group('MapBounds', () {
      test('equals bounds with the same corners', () {
        expect(_denmark, _denmark);
        expect(_denmark.hashCode, _denmark.hashCode);
      });

      test('differs by corners', () {
        expect(
          _denmark,
          isNot(const MapBounds(southWest: _aarhus, northEast: _copenhagen)),
        );
      });

      test('describes itself', () {
        expect(_denmark.toString(), isNotEmpty);
      });
    });

    group('MapCamera', () {
      test('equals a camera with the same target and zoom', () {
        expect(_initialCamera, _initialCamera);
        expect(_initialCamera.hashCode, _initialCamera.hashCode);
      });

      test('differs by zoom', () {
        expect(
          _initialCamera,
          isNot(const MapCamera(target: _aarhus, zoom: MapZoom.place)),
        );
      });

      test('describes itself', () {
        expect(_initialCamera.toString(), isNotEmpty);
      });
    });
  });

  group('Re-search rule', () {
    test('a small pan keeps the pins', () {
      final camera = MapCamera(
        target: GeoPoint.searchFallback.northBy(km: const Km(1)),
        zoom: const MapZoom(10),
      );

      expect(_searched.needFor(camera: camera), SearchNeed.notDue);
    });

    test('a pan beyond a radius / 11 re-searches', () {
      final camera = MapCamera(
        target: GeoPoint.searchFallback.northBy(km: const Km(3)),
        zoom: const MapZoom(10),
      );

      expect(_searched.needFor(camera: camera), SearchNeed.due);
    });

    test('zooming out re-searches', () {
      expect(
        _searched.needFor(
          camera: const MapCamera(
            target: GeoPoint.searchFallback,
            zoom: MapZoom(9),
          ),
        ),
        SearchNeed.due,
      );
    });

    test('zooming in does not re-search', () {
      expect(
        _searched.needFor(
          camera: const MapCamera(
            target: GeoPoint.searchFallback,
            zoom: MapZoom(11),
          ),
        ),
        SearchNeed.notDue,
      );
    });

    group('SearchedArea', () {
      test('equals an area with the same centre, zoom and radius', () {
        expect(_searched, _searched);
        expect(_searched.hashCode, _searched.hashCode);
      });

      test('differs by radius', () {
        expect(
          _searched,
          isNot(
            const SearchedArea(
              centre: GeoPoint.searchFallback,
              zoom: MapZoom(10),
              radius: MapRadius(30),
            ),
          ),
        );
      });

      test('describes itself', () {
        expect(_searched.toString(), isNotEmpty);
      });
    });
  });

  group('Pins for visible meetings', () {
    test('co-located consecutive meetings become one shared pin', () {
      final pins = pinsWithin(
        spots: const [
          MeetingSpot(id: MeetingId(1), point: _copenhagen),
          MeetingSpot(id: MeetingId(2), point: _copenhagenNorth),
          MeetingSpot(id: MeetingId(3), point: _copenhagenEast),
        ],
        bounds: _denmark,
      );

      expect(pins, [
        SharedPin(
          ids: const [MeetingId(1), MeetingId(2), MeetingId(3)],
          point: _copenhagen,
        ),
      ]);
    });

    test('distinct meetings get single pins', () {
      final pins = pinsWithin(
        spots: const [
          MeetingSpot(id: MeetingId(1), point: _copenhagen),
          MeetingSpot(id: MeetingId(2), point: _copenhagenFurtherNorth),
        ],
        bounds: _denmark,
      );

      expect(pins, const [
        SinglePin(id: MeetingId(1), point: _copenhagen),
        SinglePin(id: MeetingId(2), point: _copenhagenFurtherNorth),
      ]);
    });

    test('meetings outside the view are dropped before grouping', () {
      final pins = pinsWithin(
        spots: const [
          MeetingSpot(
            id: MeetingId(1),
            point: GeoPoint(
              latitude: Latitude(59),
              longitude: Longitude(12.5683),
            ),
          ),
          MeetingSpot(id: MeetingId(2), point: _copenhagen),
          MeetingSpot(id: MeetingId(3), point: _copenhagen),
        ],
        bounds: _denmark,
      );

      expect(pins, [
        SharedPin(ids: const [MeetingId(2), MeetingId(3)], point: _copenhagen),
      ]);
    });

    test('only consecutive meetings are grouped', () {
      final pins = pinsWithin(
        spots: const [
          MeetingSpot(id: MeetingId(1), point: _copenhagen),
          MeetingSpot(id: MeetingId(2), point: _aarhus),
          MeetingSpot(id: MeetingId(3), point: _copenhagen),
        ],
        bounds: _denmark,
      );

      expect(pins, hasLength(3));
      expect(pins.map((pin) => pin.ids), [
        [const MeetingId(1)],
        [const MeetingId(2)],
        [const MeetingId(3)],
      ]);
    });

    group('MeetingSpot', () {
      test('equals a spot with the same id and point', () {
        expect(_spot, _spot);
        expect(_spot.hashCode, _spot.hashCode);
      });

      test('differs by id', () {
        expect(
          _spot,
          isNot(const MeetingSpot(id: MeetingId(2), point: _jutland)),
        );
      });

      test('describes itself', () {
        expect(_spot.toString(), isNotEmpty);
      });
    });

    group('SinglePin', () {
      test('equals a pin with the same id and point', () {
        expect(_singlePin, _singlePin);
        expect(_singlePin.hashCode, _singlePin.hashCode);
      });

      test('differs by point', () {
        expect(
          _singlePin,
          isNot(const SinglePin(id: MeetingId(1), point: _copenhagen)),
        );
      });

      test('describes itself', () {
        expect(_singlePin.toString(), isNotEmpty);
      });
    });

    group('SharedPin', () {
      test('equals a pin with the same ids and point', () {
        expect(_sharedPin(), _sharedPin());
        expect(_sharedPin().hashCode, _sharedPin().hashCode);
      });

      test('differs by ids', () {
        expect(
          _sharedPin(),
          isNot(SharedPin(ids: const [MeetingId(1)], point: _aarhus)),
        );
      });

      test('describes itself', () {
        expect(_sharedPin().toString(), isNotEmpty);
      });
    });
  });

  group('Clustering', () {
    test('three close pins become one cluster', () {
      final markers = _cluster(
        pins: _pinsNear(point: _aarhus, count: const MeetingCount(3)),
      );

      expect(markers, hasLength(1));
      expect(markers.single, isA<ClusterMarker>());
    });

    test('a cluster of three is an m1 cluster labelled 3', () {
      final markers = _cluster(
        pins: _pinsNear(point: _aarhus, count: const MeetingCount(3)),
      );

      expect(markers.single, _isCluster(meetings: const MeetingCount(3)));
      expect(
        markers.single,
        isA<ClusterMarker>()
            .having((cluster) => cluster.bucket, 'bucket', ClusterBucket.m1)
            .having(
              (cluster) => cluster.key,
              'key',
              const MarkerKey('cluster-1'),
            ),
      );
    });

    test('two close pins stay pins', () {
      final markers = _cluster(
        pins: _pinsNear(point: _aarhus, count: const MeetingCount(2)),
      );

      expect(markers.map((marker) => marker.key), const [
        MarkerKey('pin-1'),
        MarkerKey('pin-2'),
      ]);
    });

    test('a cluster counts every id of a shared pin', () {
      final markers = _cluster(
        pins: [
          ..._pinsNear(point: _aarhus, count: const MeetingCount(2)),
          SharedPin(
            ids: const [MeetingId(7), MeetingId(8), MeetingId(9)],
            point: _aarhus,
          ),
        ],
      );

      expect(markers.single, _isCluster(meetings: const MeetingCount(5)));
    });

    test('nothing clusters from zoom 15', () {
      final markers = _cluster(
        pins: _pinsNear(point: _aarhus, count: const MeetingCount(3)),
        zoom: MapZoom.clusteringLimit,
      );

      expect(markers.whereType<PinMarker>(), hasLength(3));
    });

    test('far apart pins keep their own cells in first-seen order', () {
      final markers = _cluster(
        pins: [
          ..._pinsNear(point: _copenhagen, count: const MeetingCount(1)),
          ..._pinsNear(point: _aarhus, count: const MeetingCount(3)).map(
            (pin) => SinglePin(
              id: MeetingId(pin.ids.single.value + 10),
              point: pin.point,
            ),
          ),
        ],
      );

      expect(markers.map((marker) => marker.key), const [
        MarkerKey('pin-1'),
        MarkerKey('cluster-11'),
      ]);
    });

    test('a cluster sits at the average of its pins', () {
      final cluster = ClusterMarker(pins: _spreadPins);

      expect(cluster.point.latitude.value, closeTo(56.1, 0.0000001));
      expect(cluster.point.longitude.value, closeTo(10.2, 0.0000001));
    });

    test('a cluster fits the bounds of its pins', () {
      final cluster = ClusterMarker(pins: _spreadPins);

      expect(
        cluster.bounds,
        const MapBounds(
          southWest: _spreadSouthWest,
          northEast: _spreadNorthEast,
        ),
      );
    });

    group('ClusterBucket', () {
      test('puts three to ten meetings in the first bucket', () {
        expect(
          ClusterBucket.of(meetings: const MeetingCount(3)),
          ClusterBucket.m1,
        );
        expect(
          ClusterBucket.of(meetings: const MeetingCount(10)),
          ClusterBucket.m1,
        );
      });

      test('puts eleven to fifty meetings in the second bucket', () {
        expect(
          ClusterBucket.of(meetings: const MeetingCount(11)),
          ClusterBucket.m2,
        );
        expect(
          ClusterBucket.of(meetings: const MeetingCount(50)),
          ClusterBucket.m2,
        );
      });

      test('puts fifty-one to a hundred meetings in the third bucket', () {
        expect(
          ClusterBucket.of(meetings: const MeetingCount(51)),
          ClusterBucket.m3,
        );
        expect(
          ClusterBucket.of(meetings: const MeetingCount(100)),
          ClusterBucket.m3,
        );
      });

      test('puts 101 to 500 meetings in the fourth bucket', () {
        expect(
          ClusterBucket.of(meetings: const MeetingCount(101)),
          ClusterBucket.m4,
        );
        expect(
          ClusterBucket.of(meetings: const MeetingCount(500)),
          ClusterBucket.m4,
        );
      });

      test('puts 501 meetings and more in the fifth bucket', () {
        expect(
          ClusterBucket.of(meetings: const MeetingCount(501)),
          ClusterBucket.m5,
        );
        expect(
          ClusterBucket.of(meetings: const MeetingCount(2000)),
          ClusterBucket.m5,
        );
      });
    });

    group('PinMarker', () {
      test('equals a marker of the same pin', () {
        expect(_pinMarker, _pinMarker);
        expect(_pinMarker.hashCode, _pinMarker.hashCode);
      });

      test('differs by pin', () {
        expect(
          _pinMarker,
          isNot(
            const PinMarker(
              pin: SinglePin(id: MeetingId(2), point: _aarhus),
            ),
          ),
        );
      });

      test('describes itself', () {
        expect(_pinMarker.toString(), isNotEmpty);
      });
    });

    group('ClusterMarker', () {
      test('equals a marker of the same pins', () {
        expect(
          _clusterOf(count: const MeetingCount(3)),
          _clusterOf(count: const MeetingCount(3)),
        );
        expect(
          _clusterOf(count: const MeetingCount(3)).hashCode,
          _clusterOf(count: const MeetingCount(3)).hashCode,
        );
      });

      test('differs by pins', () {
        expect(
          _clusterOf(count: const MeetingCount(3)),
          isNot(_clusterOf(count: const MeetingCount(4))),
        );
      });

      test('describes itself', () {
        expect(_clusterOf(count: const MeetingCount(3)).toString(), isNotEmpty);
      });
    });

    group('PlaceMarker', () {
      test('equals a marker of the same place', () {
        expect(_placeMarker, _placeMarker);
        expect(_placeMarker.hashCode, _placeMarker.hashCode);
      });

      test('differs by description', () {
        expect(
          _placeMarker,
          isNot(
            const PlaceMarker(
              description: PlaceDescription('Aarhus C'),
              point: _aarhus,
            ),
          ),
        );
      });

      test('describes itself', () {
        expect(_placeMarker.toString(), isNotEmpty);
      });
    });

    test('a place marker has the place key', () {
      expect(
        const PlaceMarker(
          description: PlaceDescription('Aarhus'),
          point: _aarhus,
        ).key,
        MarkerKey.place,
      );
    });
  });

  group('Places', () {
    group('PlacePrediction', () {
      test('equals a prediction with the same id and description', () {
        expect(_prediction, _prediction);
        expect(_prediction.hashCode, _prediction.hashCode);
      });

      test('differs by id', () {
        expect(
          _prediction,
          isNot(
            const PlacePrediction(
              id: PlaceId('b'),
              description: PlaceDescription('Aarhus'),
            ),
          ),
        );
      });

      test('describes itself', () {
        expect(_prediction.toString(), isNotEmpty);
      });
    });
  });
}

const GeoPoint _copenhagen = GeoPoint(
  latitude: Latitude(55.6761),
  longitude: Longitude(12.5683),
);

const GeoPoint _copenhagenNorth = GeoPoint(
  latitude: Latitude(55.6762),
  longitude: Longitude(12.5683),
);

const GeoPoint _copenhagenEast = GeoPoint(
  latitude: Latitude(55.6761),
  longitude: Longitude(12.5684),
);

const GeoPoint _copenhagenFurtherNorth = GeoPoint(
  latitude: Latitude(55.6806),
  longitude: Longitude(12.5683),
);

const GeoPoint _aarhus = GeoPoint(
  latitude: Latitude(56.1629),
  longitude: Longitude(10.2039),
);

const GeoPoint _jutland = GeoPoint(
  latitude: Latitude(55),
  longitude: Longitude(10),
);

const GeoPoint _spreadSouthWest = GeoPoint(
  latitude: Latitude(56),
  longitude: Longitude(10),
);

const GeoPoint _spreadNorthEast = GeoPoint(
  latitude: Latitude(56.2),
  longitude: Longitude(10.4),
);

const List<MeetingPin> _spreadPins = [
  SinglePin(id: MeetingId(1), point: _spreadSouthWest),
  SinglePin(id: MeetingId(2), point: _spreadNorthEast),
];

const MapBounds _denmark = MapBounds(
  southWest: GeoPoint(latitude: Latitude(54), longitude: Longitude(8)),
  northEast: GeoPoint(latitude: Latitude(58), longitude: Longitude(13)),
);

const SearchedArea _searched = SearchedArea(
  centre: GeoPoint.searchFallback,
  zoom: MapZoom(10),
  radius: MapRadius(22),
);

const double _degreesPerKm = 0.008993203354928916;

extension on GeoPoint {
  GeoPoint northBy({required Km km}) => GeoPoint(
    latitude: Latitude(latitude.value + km.value * _degreesPerKm),
    longitude: longitude,
  );
}

List<MapMarker> _cluster({
  required List<MeetingPin> pins,
  MapZoom zoom = const MapZoom(10),
}) => const MarkerClusterer().cluster(pins: pins, zoom: zoom);

List<MeetingPin> _pinsNear({
  required GeoPoint point,
  required MeetingCount count,
}) => List.generate(
  count.value,
  (index) => SinglePin(
    id: MeetingId(index + 1),
    point: GeoPoint(
      latitude: Latitude(point.latitude.value + index * 0.0001),
      longitude: point.longitude,
    ),
  ),
);

Matcher _isCluster({required MeetingCount meetings}) => isA<ClusterMarker>()
    .having((cluster) => cluster.meetings, 'meetings', meetings);

const MapCamera _initialCamera = MapCamera(
  target: _aarhus,
  zoom: MapZoom.initial,
);

const MeetingSpot _spot = MeetingSpot(id: MeetingId(1), point: _jutland);

const SinglePin _singlePin = SinglePin(id: MeetingId(1), point: _aarhus);

const PinMarker _pinMarker = PinMarker(pin: _singlePin);

const PlaceMarker _placeMarker = PlaceMarker(
  description: PlaceDescription('Aarhus, Denmark'),
  point: _aarhus,
);

const PlacePrediction _prediction = PlacePrediction(
  id: PlaceId('a'),
  description: PlaceDescription('Aarhus'),
);

SharedPin _sharedPin() =>
    SharedPin(ids: const [MeetingId(1), MeetingId(2)], point: _aarhus);

ClusterMarker _clusterOf({required MeetingCount count}) => ClusterMarker(
  pins: _pinsNear(point: _aarhus, count: count),
);
