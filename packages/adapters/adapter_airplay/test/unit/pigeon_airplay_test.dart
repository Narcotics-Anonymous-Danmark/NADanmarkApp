@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_airplay/adapter_airplay.dart';
import 'package:adapter_airplay/src/generated/airplay_api.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';

import '../support/airplay_host_api_mimic.dart';

void main() {
  group('current', () {
    test('the speaker is the local output', () async {
      final fixture = _Fixture();

      expect(await fixture.port.current(), const LocalOutput());
    });

    test('an AirPlay route is the AirPlay output', () async {
      final fixture = _Fixture(output: AirPlayOutputKind.airPlay);

      expect(await fixture.port.current(), const AirPlayOutput());
    });

    test('a failing read is the local output', () async {
      final fixture = _Fixture(answer: AirPlayHostAnswer.fail);

      expect(await fixture.port.current(), const LocalOutput());
    });
  });

  group('routes', () {
    test('route changes stream as routes', () async {
      final fixture = _Fixture();
      final routes = fixture.collectRoutes();

      fixture
        ..emit(output: AirPlayOutputKind.airPlay)
        ..emit(output: AirPlayOutputKind.speaker);
      await pumpEventQueue();

      expect(routes, [const AirPlayOutput(), const LocalOutput()]);
    });
  });

  group('choose', () {
    test('opens the picker', () async {
      final fixture = _Fixture();

      await fixture.port.choose();

      expect(fixture.chooses, 1);
    });

    test('swallows failures', () async {
      final fixture = _Fixture(answer: AirPlayHostAnswer.fail);

      await fixture.port.choose();

      expect(fixture.chooses, 1);
    });
  });

  group('without the plugin', () {
    test('AirPlay is unsupported', () async {
      final fixture = _Fixture.withoutPlugin();

      expect(await fixture.port.current(), const AirPlayUnsupported());
    });

    test('choose does nothing', () async {
      final fixture = _Fixture.withoutPlugin();

      await fixture.port.choose();

      expect(fixture.chooses, 0);
    });
  });

  group('NoAirPlay', () {
    test('is unsupported', () async {
      expect(await const NoAirPlay().current(), const AirPlayUnsupported());
    });

    test('streams no routes', () async {
      expect(await const NoAirPlay().routes.isEmpty, isTrue);
    });

    test('choose does nothing', () async {
      await const NoAirPlay().choose();
    });
  });

  group('airPlayOverrides', () {
    test('bind the port on iOS', () {
      expect(airPlayOverrides(platform: AirPlayPlatform.ios), hasLength(1));
    });

    test('bind the port on other platforms', () {
      expect(airPlayOverrides(platform: AirPlayPlatform.other), hasLength(1));
    });
  });
}

final class _Fixture {
  factory _Fixture({
    AirPlayOutputKind output = AirPlayOutputKind.speaker,
    AirPlayHostAnswer answer = AirPlayHostAnswer.succeed,
  }) {
    TestWidgetsFlutterBinding.ensureInitialized();
    final events = StreamController<AirPlayRouteMessage>.broadcast();
    addTearDown(events.close);
    final native = AirPlayHostApiMimic(output: output, answer: answer);
    return _Fixture._(
      port: PigeonAirPlay(host: native, events: events.stream),
      events: events,
      picks: native.picks,
    );
  }

  factory _Fixture.withoutPlugin() {
    TestWidgetsFlutterBinding.ensureInitialized();
    return _Fixture._(
      port: PigeonAirPlay(
        host: AirPlayHostApi(),
        events: const Stream.empty(),
      ),
      events: StreamController<AirPlayRouteMessage>(),
      picks: const [],
    );
  }

  const _Fixture._({
    required this.port,
    required StreamController<AirPlayRouteMessage> events,
    required List<AirPlayHostAnswer> picks,
  }) : _events = events,
       _picks = picks;

  final PigeonAirPlay port;
  final StreamController<AirPlayRouteMessage> _events;
  final List<AirPlayHostAnswer> _picks;

  int get chooses => _picks.length;

  List<AirPlayRoute> collectRoutes() {
    final routes = <AirPlayRoute>[];
    port.routes.listen(routes.add);
    return routes;
  }

  void emit({required AirPlayOutputKind output}) => _events.add(output.message);
}
