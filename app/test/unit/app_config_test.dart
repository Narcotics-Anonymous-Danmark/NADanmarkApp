@Tags(['unit'])
library;

import 'package:adapter_places/adapter_places.dart';
import 'package:adapter_wordpress/adapter_wordpress.dart';
import 'package:dio/dio.dart';
import 'package:feature_meetings_map/feature_meetings_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_app/composition/app_config.dart';
import 'package:na_app/composition/production_overrides.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';

void main() {
  group('BMLT', () {
    test('base URLs come from the defines', () {
      final fixture = _Fixture(defines: _Defines.urls);

      final bmlt = fixture.config.bmlt;

      expect(bmlt.denmark.value, 'https://denmark.test/json/');
      expect(bmlt.tomato.value, 'https://tomato.test/json/');
    });

    test('blank defines fall back to the spec defaults', () {
      final fixture = _Fixture(defines: _Defines.blank);

      final bmlt = fixture.config.bmlt;

      expect(
        bmlt.denmark.value,
        'https://www.nadanmark.dk/main_server/client_interface/json/',
      );
      expect(
        bmlt.tomato.value,
        'https://tomato.bmltenabled.org/main_server/client_interface/json/',
      );
    });

    test('the environment config has a Denmark server', () {
      expect(AppConfig.fromEnvironment().bmlt.denmark.value, isNotEmpty);
    });
  });

  group('WordPress', () {
    test('blank defines fall back to the spec base URL', () {
      final fixture = _Fixture(defines: _Defines.blank);

      final wordpress = fixture.config.wordpress;

      expect(wordpress.base.value, 'https://www.nadanmark.dk');
      expect(wordpress.credentials, isA<NoCredentials>());
    });

    test('the base URL comes from the defines', () {
      final fixture = _Fixture(defines: _Defines.urls);

      final speaks = fixture.config.wordpress.speaks(
        language: SpeakLanguage.danish,
      );

      expect(
        speaks,
        'https://wp.test/wp-json/wp/v2/speaks?excerpt[]=NA-SPEAKS-DK',
      );
    });

    test('the credentials come from the defines', () {
      final fixture = _Fixture(defines: _Defines.urls);

      final headers = fixture.config.wordpress.credentials.headers;

      expect(headers, {'Authorization': 'Basic dXNlcjpzZWNyZXQ='});
    });
  });

  group('HTTP clients', () {
    test('the BMLT client gives up instead of hanging', () {
      final options = bmltDio().options;

      expect(options.connectTimeout, const Duration(seconds: 15));
      expect(options.receiveTimeout, const Duration(seconds: 30));
    });

    test('the WordPress client gives up instead of hanging', () {
      final options = wordpressDio().options;

      expect(options.connectTimeout, const Duration(seconds: 15));
      expect(options.receiveTimeout, const Duration(seconds: 30));
    });
  });

  group('Maps key', () {
    test('a blank key leaves the maps unconfigured', () {
      final fixture = _Fixture(defines: _Defines.blankKey);

      expect(fixture.config.maps, isA<MapsNotConfigured>());
    });

    test('a key configures Places on the Google web service', () {
      final fixture = _Fixture(defines: _Defines.paddedKey);

      final maps = fixture.configuredMaps;

      expect(maps.places.key, const MapsApiKey('abc'));
      expect(maps.places.base, PlacesEndpoints.google);
    });

    test('without a key the map is unavailable', () {
      final fixture = _Fixture(defines: _Defines.blankKey);

      final container = fixture.mapsContainer();

      expect(container.read(mapAvailabilityProvider), isA<MapsUnavailable>());
    });

    test('without a key Places stays unbound', () {
      final fixture = _Fixture(defines: _Defines.blankKey);

      final container = fixture.mapsContainer();

      expect(
        () => container.read(placesPortProvider),
        throwsA(isA<ProviderException>()),
      );
    });

    test('with a key the Google surface is bound', () {
      final fixture = _Fixture(defines: _Defines.key);

      final container = fixture.mapsContainer();

      expect(container.read(mapAvailabilityProvider), isA<MapsAvailable>());
    });

    test('with a key Places is bound', () {
      final fixture = _Fixture(defines: _Defines.key);

      final container = fixture.mapsContainer();

      expect(container.read(placesPortProvider), isA<DioPlaces>());
    });
  });
}

enum _Defines { urls, blank, blankKey, paddedKey, key }

final class _Fixture {
  factory _Fixture({required _Defines defines}) => _Fixture._(
    config: switch (defines) {
      _Defines.urls => AppConfig.fromDefines(
        denmark: ' https://denmark.test/json/ ',
        tomato: 'https://tomato.test/json/',
        naApi: ' https://wp.test ',
        basicAuth: 'user:secret',
        mapsKey: '',
      ),
      _Defines.blank => AppConfig.fromDefines(
        denmark: '',
        tomato: '  ',
        naApi: ' ',
        basicAuth: '',
        mapsKey: '',
      ),
      _Defines.blankKey => AppConfig.fromDefines(
        denmark: '',
        tomato: '',
        naApi: '',
        basicAuth: '',
        mapsKey: '  ',
      ),
      _Defines.paddedKey => AppConfig.fromDefines(
        denmark: '',
        tomato: '',
        naApi: '',
        basicAuth: '',
        mapsKey: ' abc ',
      ),
      _Defines.key => AppConfig.fromDefines(
        denmark: '',
        tomato: '',
        naApi: '',
        basicAuth: '',
        mapsKey: 'abc',
      ),
    },
  );

  const _Fixture._({required this.config});

  final AppConfig config;

  MapsConfigured get configuredMaps => switch (config.maps) {
    final MapsConfigured configured => configured,
    MapsNotConfigured() => throw StateError('maps not configured'),
  };

  ProviderContainer mapsContainer() {
    final container = ProviderContainer(
      overrides: mapsOverrides(
        maps: config.maps,
        dio: Dio(),
        bundle: rootBundle,
      ),
    );
    addTearDown(container.dispose);
    return container;
  }
}
