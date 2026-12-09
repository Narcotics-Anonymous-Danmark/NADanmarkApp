import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/generated/airplay_api.g.dart',
    dartPackageName: 'adapter_airplay',
    swiftOut: 'ios/adapter_airplay/Sources/adapter_airplay/AirPlayApi.g.swift',
  ),
)
class AirPlayRouteMessage {
  AirPlayRouteMessage({required this.airplay, required this.routeName});

  bool airplay;
  String routeName;
}

@HostApi()
abstract class AirPlayHostApi {
  AirPlayRouteMessage current();

  void choose();
}

@EventChannelApi()
abstract class AirPlayEventApi {
  AirPlayRouteMessage airPlayRoutes();
}
