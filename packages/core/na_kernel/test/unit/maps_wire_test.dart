@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Pins query rows', () {
    test('rows decode to spots in response order', () {
      const fixture = _Fixture();

      final spots = fixture.spotsOf(
        json: const [
          {
            'id_bigint': '43394',
            'longitude': '12.5165555',
            'latitude': '55.6491213',
          },
          {'id_bigint': 43355, 'longitude': 12.5241969, 'latitude': 55.665},
        ],
      );

      expect(spots, const [
        MeetingSpot(
          id: MeetingId(43394),
          point: GeoPoint(
            latitude: Latitude(55.6491213),
            longitude: Longitude(12.5165555),
          ),
        ),
        MeetingSpot(
          id: MeetingId(43355),
          point: GeoPoint(
            latitude: Latitude(55.665),
            longitude: Longitude(12.5241969),
          ),
        ),
      ]);
    });

    test('rows without coordinates or id are skipped', () {
      const fixture = _Fixture();

      final spots = fixture.spotsOf(
        json: const [
          {'id_bigint': '1', 'longitude': '12.5', 'latitude': ''},
          {'id_bigint': '2', 'longitude': 'x', 'latitude': '55.6'},
          {'id_bigint': '', 'longitude': '12.5', 'latitude': '55.6'},
          {'id_bigint': '4', 'longitude': '12.5', 'latitude': '55.6'},
        ],
      );

      expect(spots.map((spot) => spot.id), [const MeetingId(4)]);
    });

    test('an empty object is no spots', () {
      const fixture = _Fixture();

      expect(fixture.spotsOf(json: const <String, Object?>{}), isEmpty);
    });

    test('an empty list is no spots', () {
      const fixture = _Fixture();

      expect(fixture.spotsOf(json: const <Object?>[]), isEmpty);
    });

    test('anything else is a decode failure', () {
      expect(
        _bmlt.spots(json: 'nope'),
        isA<Err<List<MeetingSpot>, DecodeFailure>>(),
      );
    });
  });

  group('Places autocomplete', () {
    test('OK lists the predictions with id and description', () {
      const fixture = _Fixture();

      final predictions = fixture.predictionsOf(
        json: const {
          'status': 'OK',
          'predictions': [
            {
              'description': 'Aarhus, Denmark',
              'place_id': 'ChIJi3iXU7FMTEYRr6IukdnXTYw',
            },
            {'description': '', 'place_id': 'broken'},
          ],
        },
      );

      expect(predictions, const [
        PlacePrediction(
          id: PlaceId('ChIJi3iXU7FMTEYRr6IukdnXTYw'),
          description: PlaceDescription('Aarhus, Denmark'),
        ),
      ]);
    });

    test('ZERO_RESULTS is an empty list', () {
      const fixture = _Fixture();

      final predictions = fixture.predictionsOf(
        json: const {'status': 'ZERO_RESULTS', 'predictions': <Object?>[]},
      );

      expect(predictions, isEmpty);
    });

    test('any other status is unavailable', () {
      expect(
        _places.predictions(json: const {'status': 'REQUEST_DENIED'}),
        const Err<List<PlacePrediction>, Failure>(
          error: UnavailableFailure(what: 'autocomplete: REQUEST_DENIED'),
        ),
      );
    });

    test('a list is a decode failure', () {
      expect(
        _places.predictions(json: const [1, 2]),
        isA<Err<List<PlacePrediction>, Failure>>(),
      );
    });

    test('predictions that are not a list are a decode failure', () {
      expect(
        _places.predictions(
          json: const {'status': 'OK', 'predictions': 'nope'},
        ),
        isA<Err<List<PlacePrediction>, Failure>>(),
      );
    });
  });

  group('Place details', () {
    test('OK gives the geometry location', () {
      expect(
        _places.location(
          json: const {
            'status': 'OK',
            'result': {
              'geometry': {
                'location': {'lat': 56.162939, 'lng': 10.203921},
              },
            },
          },
        ),
        const Ok<GeoPoint, Failure>(
          value: GeoPoint(
            latitude: Latitude(56.162939),
            longitude: Longitude(10.203921),
          ),
        ),
      );
    });

    test('a missing location is a decode failure', () {
      expect(
        _places.location(
          json: const {'status': 'OK', 'result': <String, Object?>{}},
        ),
        isA<Err<GeoPoint, Failure>>().having(
          (err) => err.error,
          'error',
          isA<DecodeFailure>(),
        ),
      );
    });

    test('another status is unavailable', () {
      expect(
        _places.location(json: const {'status': 'NOT_FOUND'}),
        const Err<GeoPoint, Failure>(
          error: UnavailableFailure(what: 'details: NOT_FOUND'),
        ),
      );
    });

    test('a wrong shape fails', () {
      expect(_places.location(json: 'x'), isA<Err<GeoPoint, Failure>>());
    });
  });

  group('wire DTOs', () {
    test('place details round trip', () {
      const dto = PlaceDetailsDto(
        status: 'OK',
        result: PlaceResultDto(
          geometry: PlaceGeometryDto(
            location: PlaceLocationDto(lat: '1.5', lng: '2.5'),
          ),
        ),
      );

      final json = dto.toJson();

      expect(PlaceDetailsDto.fromJson(json).toJson(), json);
    });

    test('autocomplete results round trip', () {
      const dto = PlacesAutocompleteDto(
        status: 'OK',
        predictions: [PlacePredictionDto(description: 'a', placeId: 'b')],
      );

      final json = dto.toJson();

      expect(PlacesAutocompleteDto.fromJson(json).toJson(), json);
    });

    test('spots round trip', () {
      const dto = BmltSpotDto(idBigint: '1', latitude: '2', longitude: '3');

      final json = dto.toJson();

      expect(BmltSpotDto.fromJson(json).toJson(), json);
    });
  });
}

const BmltMapper _bmlt = BmltMapper();

const PlacesMapper _places = PlacesMapper();

final class _Fixture {
  const _Fixture();

  List<MeetingSpot> spotsOf({required Object? json}) =>
      switch (_bmlt.spots(json: json)) {
        Ok(:final value) => value,
        Err(:final error) => fail('$error'),
      };

  List<PlacePrediction> predictionsOf({required Object? json}) =>
      switch (_places.predictions(json: json)) {
        Ok(:final value) => value,
        Err(:final error) => fail('$error'),
      };
}
