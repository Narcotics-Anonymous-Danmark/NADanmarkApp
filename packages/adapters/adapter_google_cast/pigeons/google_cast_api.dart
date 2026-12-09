import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/generated/google_cast_api.g.dart',
    dartPackageName: 'adapter_google_cast',
    kotlinOut:
        'android/src/main/kotlin/dk/nadanmark/adapter_google_cast/GoogleCastApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'dk.nadanmark.adapter_google_cast'),
    swiftOut:
        'ios/adapter_google_cast/Sources/adapter_google_cast/GoogleCastApi.g.swift',
  ),
)
enum ReceiverPlayerStateMessage {
  idle,
  playing,
  paused,
  buffering,
  loading,
  unknown,
}

enum ReceiverIdleReasonMessage { none, finished, cancelled, interrupted, error }

class SessionStateMessage {
  SessionStateMessage({
    required this.available,
    required this.connected,
    required this.connecting,
    this.deviceName,
  });

  bool available;
  bool connected;
  bool connecting;
  String? deviceName;
}

class MediaStatusMessage {
  MediaStatusMessage({
    required this.playerState,
    required this.idleReason,
    required this.positionSeconds,
    required this.durationSeconds,
  });

  ReceiverPlayerStateMessage playerState;
  ReceiverIdleReasonMessage idleReason;
  double positionSeconds;
  double durationSeconds;
}

class LoadRequestMessage {
  LoadRequestMessage({
    required this.url,
    required this.contentType,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    required this.positionSeconds,
    required this.autoplay,
  });

  String url;
  String contentType;
  String title;
  String artist;
  double durationSeconds;
  double positionSeconds;
  bool autoplay;
}

sealed class GoogleCastEventMessage {}

class SessionChangedMessage extends GoogleCastEventMessage {
  SessionChangedMessage({required this.session});

  SessionStateMessage session;
}

class MediaStatusChangedMessage extends GoogleCastEventMessage {
  MediaStatusChangedMessage({required this.status});

  MediaStatusMessage status;
}

@HostApi()
abstract class GoogleCastHostApi {
  @async
  SessionStateMessage start();

  void choose();

  @async
  void load(LoadRequestMessage request);

  void play();

  void pause();

  void seek(double seconds);

  double? position();
}

@EventChannelApi()
abstract class GoogleCastEventApi {
  GoogleCastEventMessage googleCastEvents();
}
