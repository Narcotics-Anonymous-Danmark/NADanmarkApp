@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_airplay/adapter_airplay.dart';
import 'package:adapter_airplay/src/generated/airplay_api.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';

enum NativeAnswer { succeed, fail }

final class NativeAirPlay extends AirPlayHostApi {
  NativeAirPlay({required this.route, required this.answer});

  AirPlayRouteMessage route;
  NativeAnswer answer;
  int chooses = 0;

  @override
  Future<AirPlayRouteMessage> current() async => switch (answer) {
    NativeAnswer.succeed => route,
    NativeAnswer.fail => throw PlatformException(code: 'route'),
  };

  @override
  Future<void> choose() async {
    chooses += 1;
    switch (answer) {
      case NativeAnswer.fail:
        throw PlatformException(code: 'no_view');
      case NativeAnswer.succeed:
        return;
    }
  }
}

AirPlayRouteMessage aRoute({bool airplay = false}) =>
    AirPlayRouteMessage(airplay: airplay, routeName: 'Speaker');

({
  PigeonAirPlay port,
  NativeAirPlay native,
  StreamController<AirPlayRouteMessage> events,
})
rig({NativeAnswer answer = NativeAnswer.succeed}) {
  final native = NativeAirPlay(route: aRoute(), answer: answer);
  final events = StreamController<AirPlayRouteMessage>.broadcast();
  addTearDown(events.close);
  return (
    port: PigeonAirPlay(host: native, events: events.stream),
    native: native,
    events: events,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the current route', () async {
    final setup = rig();
    expect(await setup.port.current(), const LocalOutput());
    setup.native.route = aRoute(airplay: true);
    expect(await setup.port.current(), const AirPlayOutput());
  });

  test('a failing read is the local output', () async {
    final setup = rig(answer: NativeAnswer.fail);
    expect(await setup.port.current(), const LocalOutput());
  });

  test('route changes stream as routes', () async {
    final setup = rig();
    final routes = <AirPlayRoute>[];
    setup.port.routes.listen(routes.add);
    setup.events
      ..add(aRoute(airplay: true))
      ..add(aRoute());
    await pumpEventQueue();
    expect(routes, [const AirPlayOutput(), const LocalOutput()]);
  });

  test('choose opens the picker and swallows failures', () async {
    final setup = rig();
    await setup.port.choose();
    setup.native.answer = NativeAnswer.fail;
    await setup.port.choose();
    expect(setup.native.chooses, 2);
  });

  test('without the plugin AirPlay is unsupported', () async {
    final port = PigeonAirPlay(
      host: AirPlayHostApi(),
      events: const Stream.empty(),
    );
    expect(await port.current(), const AirPlayUnsupported());
    await port.choose();
  });

  test('other platforms bind NoAirPlay', () async {
    const none = NoAirPlay();
    expect(await none.current(), const AirPlayUnsupported());
    expect(await none.routes.isEmpty, isTrue);
    await none.choose();
    expect(airPlayOverrides(platform: AirPlayPlatform.ios), hasLength(1));
    expect(airPlayOverrides(platform: AirPlayPlatform.other), hasLength(1));
  });
}
