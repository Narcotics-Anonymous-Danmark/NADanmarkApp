import 'package:adapter_airplay/src/generated/airplay_api.g.dart';
import 'package:flutter/services.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';

final class PigeonAirPlay implements AirPlayPort {
  const PigeonAirPlay({required this.host, required this.events});

  static const String channelError = 'channel-error';

  final AirPlayHostApi host;
  final Stream<AirPlayRouteMessage> events;

  @override
  Stream<AirPlayRoute> get routes =>
      events.map((message) => routeOf(message: message));

  @override
  Future<AirPlayRoute> current() async {
    try {
      return routeOf(message: await host.current());
    } on MissingPluginException {
      return const AirPlayUnsupported();
    } on PlatformException catch (error) {
      return switch (error.code) {
        channelError => const AirPlayUnsupported(),
        String() => const LocalOutput(),
      };
    }
  }

  @override
  Future<void> choose() async {
    try {
      await host.choose();
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  static AirPlayRoute routeOf({required AirPlayRouteMessage message}) =>
      switch (message.airplay) {
        true => const AirPlayOutput(),
        false => const LocalOutput(),
      };
}
