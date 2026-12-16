import 'package:adapter_airplay/src/generated/airplay_api.g.dart';
import 'package:flutter/services.dart';

enum AirPlayHostAnswer { succeed, fail }

enum AirPlayOutputKind {
  speaker,
  airPlay
  ;

  AirPlayRouteMessage get message => AirPlayRouteMessage(
    airplay: switch (this) {
      AirPlayOutputKind.speaker => false,
      AirPlayOutputKind.airPlay => true,
    },
    routeName: 'Speaker',
  );
}

final class AirPlayHostApiMimic extends AirPlayHostApi {
  AirPlayHostApiMimic({required this.output, required this.answer});

  final AirPlayOutputKind output;
  final AirPlayHostAnswer answer;
  final List<AirPlayHostAnswer> picks = [];

  @override
  Future<AirPlayRouteMessage> current() async => switch (answer) {
    AirPlayHostAnswer.succeed => output.message,
    AirPlayHostAnswer.fail => throw PlatformException(code: 'route'),
  };

  @override
  Future<void> choose() async {
    picks.add(answer);
    switch (answer) {
      case AirPlayHostAnswer.fail:
        throw PlatformException(code: 'no_view');
      case AirPlayHostAnswer.succeed:
        return;
    }
  }
}
