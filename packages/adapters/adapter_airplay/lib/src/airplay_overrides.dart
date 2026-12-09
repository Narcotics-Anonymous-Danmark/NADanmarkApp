import 'package:adapter_airplay/src/generated/airplay_api.g.dart';
import 'package:adapter_airplay/src/no_airplay.dart';
import 'package:adapter_airplay/src/pigeon_airplay.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/misc.dart';

enum AirPlayPlatform { ios, other }

List<Override> airPlayOverrides({required AirPlayPlatform platform}) => [
  airPlayPortProvider.overrideWithValue(switch (platform) {
    AirPlayPlatform.ios => PigeonAirPlay(
      host: AirPlayHostApi(),
      events: airPlayRoutes(),
    ),
    AirPlayPlatform.other => const NoAirPlay(),
  }),
];
