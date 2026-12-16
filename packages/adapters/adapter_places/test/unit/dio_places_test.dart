@Tags(['unit'])
library;

import 'package:adapter_places/adapter_places.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('Autocomplete', () {
    test('sends the input, the language and the key', () async {
      final fixture = _Fixture();

      await fixture.type(query: const PlaceQuery('Aarh ø'));

      expect(
        fixture.requests.single.toString(),
        'https://places.test/maps/api/place/autocomplete/json'
        '?input=Aarh+%C3%B8&language=da&key=test-key',
      );
    });

    test('OK lists the predictions in server order', () async {
      final fixture = _Fixture();

      final outcome = await fixture.type(query: const PlaceQuery('Aarh'));

      expect((outcome as Ok<List<PlacePrediction>, Failure>).value, [
        aarhusPlace.prediction,
        aarhusCentrePlace.prediction,
      ]);
    });

    test('ZERO_RESULTS is an empty list', () async {
      final fixture = _Fixture();

      final outcome = await fixture.type(query: const PlaceQuery('zzqq'));

      expect((outcome as Ok<List<PlacePrediction>, Failure>).value, isEmpty);
    });

    test('a denied request is unavailable', () async {
      final fixture = _Fixture.replying(
        endpoint: PlacesEndpoint.autocomplete,
        reply: const PlacesStatus(status: PlacesStatusCode('REQUEST_DENIED')),
      );

      final outcome = await fixture.type(query: const PlaceQuery('Aarh'));

      expect(
        (outcome as Err<List<PlacePrediction>, Failure>).error,
        const UnavailableFailure(what: 'autocomplete: REQUEST_DENIED'),
      );
    });

    test('an unreachable server is a network failure', () async {
      final fixture = _Fixture.replying(
        endpoint: PlacesEndpoint.autocomplete,
        reply: const PlacesUnreachable(),
      );

      final outcome = await fixture.type(query: const PlaceQuery('Aarh'));

      expect(
        (outcome as Err<List<PlacePrediction>, Failure>).error,
        isA<NetworkFailure>(),
      );
    });

    test('a body that is not JSON is a decode failure', () async {
      final fixture = _Fixture.replying(
        endpoint: PlacesEndpoint.autocomplete,
        reply: const PlacesMalformed(),
      );

      final outcome = await fixture.type(query: const PlaceQuery('Aarh'));

      expect(
        (outcome as Err<List<PlacePrediction>, Failure>).error,
        isA<DecodeFailure>(),
      );
    });
  });

  group('Place details', () {
    test('finds the geometry of the place', () async {
      final fixture = _Fixture();

      final outcome = await fixture.places.locate(place: aarhusPlace.id);

      expect((outcome as Ok<GeoPoint, Failure>).value, aarhusPlace.point);
    });

    test('asks for the geometry of the place id', () async {
      final fixture = _Fixture();

      await fixture.places.locate(place: aarhusPlace.id);

      expect(
        fixture.detailsRequests.single,
        Uri.parse(
          'https://places.test/maps/api/place/details/json'
          '?place_id=${aarhusPlace.id.value}&fields=geometry&key=test-key',
        ),
      );
    });

    test('an unknown place is unavailable', () async {
      final fixture = _Fixture();

      final outcome = await fixture.places.locate(
        place: const PlaceId('nowhere'),
      );

      expect(
        (outcome as Err<GeoPoint, Failure>).error,
        const UnavailableFailure(what: 'details: NOT_FOUND'),
      );
    });

    test('an unreachable server is a network failure', () async {
      final fixture = _Fixture.replying(
        endpoint: PlacesEndpoint.details,
        reply: const PlacesUnreachable(),
      );

      final outcome = await fixture.places.locate(place: aarhusPlace.id);

      expect(
        (outcome as Err<GeoPoint, Failure>).error,
        isA<NetworkFailure>(),
      );
    });

    test('a held answer arrives when released', () async {
      final fixture = _Fixture();
      final held = fixture.holdDetails();
      final pending = fixture.places.locate(place: aarhusPlace.id);

      held.release();

      expect(
        ((await pending) as Ok<GeoPoint, Failure>).value,
        aarhusPlace.point,
      );
    });
  });

  group('placesOverrides', () {
    test('bind the port', () {
      final container = ProviderContainer(
        overrides: placesOverrides(dio: Dio(), endpoints: _endpoints),
      );
      addTearDown(container.dispose);

      expect(container.read(placesPortProvider), isA<DioPlaces>());
    });
  });
}

const PlacesEndpoints _endpoints = PlacesEndpoints(
  base: PlacesBaseUrl('https://places.test/maps/api/place/'),
  key: MapsApiKey('test-key'),
);

final class _Fixture {
  factory _Fixture() {
    final server = PlacesServerMimic();
    return _Fixture._(
      server: server,
      places: DioPlaces(
        dio: Dio()..httpClientAdapter = server,
        endpoints: _endpoints,
      ),
    );
  }

  factory _Fixture.replying({
    required PlacesEndpoint endpoint,
    required PlacesReply reply,
  }) {
    final fixture = _Fixture();
    fixture._server.serve(endpoint: endpoint, reply: reply);
    return fixture;
  }

  const _Fixture._({
    required PlacesServerMimic server,
    required this.places,
  }) : _server = server;

  final PlacesServerMimic _server;
  final DioPlaces places;

  List<Uri> get requests => _server.requests;

  Iterable<Uri> get detailsRequests =>
      _server.requestsTo(endpoint: PlacesEndpoint.details);

  PlacesHeld holdDetails() => _server.hold(endpoint: PlacesEndpoint.details);

  Future<Outcome<List<PlacePrediction>, Failure>> type({
    required PlaceQuery query,
  }) => places.predictions(query: query, language: Language.danish);
}
