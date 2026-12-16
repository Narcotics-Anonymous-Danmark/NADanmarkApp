@Tags(['unit'])
library;

import 'package:adapter_geolocation/adapter_geolocation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';

import '../support/geolocator_platform_mimic.dart';

void main() {
  group('access', () {
    test('while in use permission reads as granted', () async {
      final fixture = _Fixture(permission: LocationPermission.whileInUse);

      final access = await fixture.location.access();

      expect(access, LocationAccess.granted);
    });

    test('always permission reads as granted', () async {
      final fixture = _Fixture(permission: LocationPermission.always);

      final access = await fixture.location.access();

      expect(access, LocationAccess.granted);
    });

    test('denied permission reads as askable', () async {
      final fixture = _Fixture(permission: LocationPermission.denied);

      final access = await fixture.location.access();

      expect(access, LocationAccess.askable);
    });

    test('undeterminable permission reads as askable', () async {
      final fixture = _Fixture(
        permission: LocationPermission.unableToDetermine,
      );

      final access = await fixture.location.access();

      expect(access, LocationAccess.askable);
    });

    test('permanently denied permission reads as refused', () async {
      final fixture = _Fixture(permission: LocationPermission.deniedForever);

      final access = await fixture.location.access();

      expect(access, LocationAccess.refused);
    });

    test('a failing permission check reads as askable', () async {
      final fixture = _Fixture(
        permissionCheck: const PermissionFails(
          error: PermissionDefinitionsNotFoundException('no manifest entry'),
        ),
      );

      expect(await fixture.location.access(), LocationAccess.askable);
    });
  });

  group('requestAccess', () {
    test('answering while in use reads as granted', () async {
      final fixture = _Fixture(
        permission: LocationPermission.denied,
        promptAnswer: LocationPermission.whileInUse,
      );

      final access = await fixture.location.requestAccess();

      expect(access, LocationAccess.granted);
    });

    test('answering always reads as granted', () async {
      final fixture = _Fixture(
        permission: LocationPermission.denied,
        promptAnswer: LocationPermission.always,
      );

      final access = await fixture.location.requestAccess();

      expect(access, LocationAccess.granted);
    });

    test('answering denied reads as refused', () async {
      final fixture = _Fixture(
        permission: LocationPermission.denied,
        promptAnswer: LocationPermission.denied,
      );

      final access = await fixture.location.requestAccess();

      expect(access, LocationAccess.refused);
    });

    test('answering permanently denied reads as refused', () async {
      final fixture = _Fixture(
        permission: LocationPermission.denied,
        promptAnswer: LocationPermission.deniedForever,
      );

      final access = await fixture.location.requestAccess();

      expect(access, LocationAccess.refused);
    });

    test('answering undeterminable reads as refused', () async {
      final fixture = _Fixture(
        permission: LocationPermission.denied,
        promptAnswer: LocationPermission.unableToDetermine,
      );

      final access = await fixture.location.requestAccess();

      expect(access, LocationAccess.refused);
    });

    test('a failing request reads as refused', () async {
      final fixture = _Fixture(
        permissionCheck: const PermissionFails(
          error: PermissionRequestInProgressException('busy'),
        ),
      );

      expect(await fixture.location.requestAccess(), LocationAccess.refused);
    });
  });

  group('currentPosition', () {
    test('a position becomes a located fix', () async {
      final fixture = _Fixture(answer: PositionAnswered.at());

      final fix = await fixture.location.currentPosition();

      expect(fix, const Located(point: _aarhus));
    });

    test('the position is asked at medium accuracy without a limit', () async {
      final fixture = _Fixture(answer: PositionAnswered.at());

      await fixture.location.currentPosition();

      expect(fixture.positionRequests.single.accuracy, LocationAccuracy.medium);
      expect(fixture.positionRequests.single.timeLimit, isNull);
    });

    test('Approximate location is accepted', () async {
      final fixture = _Fixture(
        answer: PositionAnswered.at(
          latitude: const Latitude(56.1),
          longitude: const Longitude(10.3),
          accuracy: const AccuracyMetres(3000),
        ),
      );

      final access = await fixture.location.access();
      final fix = await fixture.location.currentPosition();

      expect(access, LocationAccess.granted);
      expect(
        fix,
        const Located(
          point: GeoPoint(latitude: Latitude(56.1), longitude: Longitude(10.3)),
        ),
      );
    });

    test('disabled services read as services off', () async {
      final fixture = _Fixture(services: LocationServicesState.disabled);

      final fix = await fixture.location.currentPosition();

      expect(fix, const ServicesOff());
    });

    test('disabled services skip the position request', () async {
      final fixture = _Fixture(services: LocationServicesState.disabled);

      await fixture.location.currentPosition();

      expect(fixture.positionRequests, isEmpty);
    });

    test('services switched off while locating read as services off', () async {
      final fixture = _Fixture(
        answer: const PositionFailed(error: LocationServiceDisabledException()),
      );

      expect(await fixture.location.currentPosition(), const ServicesOff());
    });

    test('a permission error reads as access refused', () async {
      final fixture = _Fixture(
        answer: const PositionFailed(
          error: PermissionDeniedException('denied'),
        ),
      );

      expect(await fixture.location.currentPosition(), const AccessRefused());
    });

    test('any other error reads as no fix', () async {
      final fixture = _Fixture(
        answer: const PositionFailed(error: PositionUpdateException('lost')),
      );

      expect(await fixture.location.currentPosition(), const NoFix());
    });
  });

  group('geolocationOverrides', () {
    test('the overrides bind the port to the adapter', () {
      final fixture = _Fixture();

      final container = fixture.overriddenContainer();

      expect(
        container.read(geolocationPortProvider),
        isA<GeolocatorLocation>().having(
          (location) => location.platform,
          'platform',
          same(fixture.platform),
        ),
      );
    });
  });
}

const GeoPoint _aarhus = GeoPoint(
  latitude: Latitude(56.15),
  longitude: Longitude(10.2),
);

final class _Fixture {
  factory _Fixture({
    LocationPermission permission = LocationPermission.whileInUse,
    LocationPermission promptAnswer = LocationPermission.whileInUse,
    LocationServicesState services = LocationServicesState.enabled,
    PositionAnswer answer = const PositionFailed(
      error: PositionUpdateException('no fix'),
    ),
    PermissionCheck permissionCheck = const PermissionWorks(),
  }) {
    final platform = GeolocatorPlatformMimic(
      permission: permission,
      promptAnswer: promptAnswer,
      services: services,
      answer: answer,
      permissionCheck: permissionCheck,
    );
    return _Fixture._(
      platform: platform,
      location: GeolocatorLocation(platform: platform),
    );
  }

  const _Fixture._({
    required GeolocatorPlatformMimic platform,
    required this.location,
  }) : _platform = platform;

  final GeolocatorPlatformMimic _platform;
  final GeolocatorLocation location;

  GeolocatorPlatform get platform => _platform;

  List<LocationSettings> get positionRequests => _platform.positionRequests;

  ProviderContainer overriddenContainer() {
    final container = ProviderContainer(
      overrides: geolocationOverrides(platform: _platform),
    );
    addTearDown(container.dispose);
    return container;
  }
}
