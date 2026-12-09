import 'package:adapter_google_cast/src/generated/google_cast_api.g.dart';
import 'package:flutter/services.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';

final class PigeonGoogleCast implements GoogleCastPort {
  const PigeonGoogleCast({required this.host, required this.events});

  final GoogleCastHostApi host;
  final Stream<GoogleCastEventMessage> events;

  @override
  Stream<GoogleCastSession> get sessions => events.expand(
    (event) => switch (event) {
      SessionChangedMessage(:final session) => [sessionOf(message: session)],
      MediaStatusChangedMessage() => const <GoogleCastSession>[],
    },
  );

  @override
  Stream<ReceiverStatus> get statuses => events.expand(
    (event) => switch (event) {
      MediaStatusChangedMessage(:final status) => [statusOf(message: status)],
      SessionChangedMessage() => const <ReceiverStatus>[],
    },
  );

  @override
  Future<GoogleCastSession> start() async {
    try {
      return sessionOf(message: await host.start());
    } on PlatformException {
      return const GoogleCastNoReceivers();
    } on MissingPluginException {
      return const GoogleCastNoReceivers();
    }
  }

  @override
  Future<void> choose() => _quietly(call: host.choose);

  @override
  Future<GoogleCastLoad> load({required GoogleCastMedia media}) async {
    try {
      await host.load(requestOf(media: media));
      return const GoogleCastLoaded();
    } on PlatformException catch (error) {
      return GoogleCastLoadFailed(
        detail: GoogleCastFailureDetail('${error.code}: ${error.message}'),
      );
    } on MissingPluginException {
      return const GoogleCastLoadFailed(
        detail: GoogleCastFailureDetail('no Google Cast plugin'),
      );
    }
  }

  @override
  Future<void> play() => _quietly(call: host.play);

  @override
  Future<void> pause() => _quietly(call: host.pause);

  @override
  Future<void> seek({required Duration position}) =>
      _quietly(call: () => host.seek(position.inMilliseconds / 1000));

  @override
  Future<ReceiverPosition> position() async {
    try {
      return switch (await host.position()) {
        final double seconds when seconds.isFinite && seconds >= 0 =>
          ReceiverAt(position: _duration(seconds: seconds)),
        double() || null => const ReceiverPositionUnknown(),
      };
    } on PlatformException {
      return const ReceiverPositionUnknown();
    } on MissingPluginException {
      return const ReceiverPositionUnknown();
    }
  }

  static GoogleCastSession sessionOf({required SessionStateMessage message}) =>
      switch ((message.connected, message.connecting, message.available)) {
        (true, bool(), bool()) => GoogleCastConnected(
          receiver: switch (message.deviceName?.trim()) {
            final String name when name.isNotEmpty => NamedReceiver(
              name: GoogleCastDeviceName(name),
            ),
            String() || null => const UnnamedReceiver(),
          },
        ),
        (false, true, bool()) => const GoogleCastConnecting(),
        (false, false, true) => const GoogleCastReceiversFound(),
        (false, false, false) => const GoogleCastNoReceivers(),
      };

  static ReceiverStatus statusOf({required MediaStatusMessage message}) =>
      ReceiverStatus(
        phase: phaseOf(
          playerState: message.playerState,
          idleReason: message.idleReason,
        ),
        position: _duration(seconds: message.positionSeconds),
        length: MediaLength.of(
          duration: _duration(seconds: message.durationSeconds),
        ),
      );

  static ReceiverPhase phaseOf({
    required ReceiverPlayerStateMessage playerState,
    required ReceiverIdleReasonMessage idleReason,
  }) => switch ((playerState, idleReason)) {
    (ReceiverPlayerStateMessage.loading, ReceiverIdleReasonMessage()) =>
      ReceiverPhase.loading,
    (ReceiverPlayerStateMessage.buffering, ReceiverIdleReasonMessage()) =>
      ReceiverPhase.buffering,
    (ReceiverPlayerStateMessage.playing, ReceiverIdleReasonMessage()) =>
      ReceiverPhase.playing,
    (ReceiverPlayerStateMessage.paused, ReceiverIdleReasonMessage()) =>
      ReceiverPhase.paused,
    (ReceiverPlayerStateMessage.unknown, ReceiverIdleReasonMessage()) =>
      ReceiverPhase.unknown,
    (ReceiverPlayerStateMessage.idle, ReceiverIdleReasonMessage.finished) =>
      ReceiverPhase.finished,
    (ReceiverPlayerStateMessage.idle, ReceiverIdleReasonMessage.cancelled) =>
      ReceiverPhase.cancelled,
    (ReceiverPlayerStateMessage.idle, ReceiverIdleReasonMessage.interrupted) =>
      ReceiverPhase.interrupted,
    (ReceiverPlayerStateMessage.idle, ReceiverIdleReasonMessage.error) =>
      ReceiverPhase.failed,
    (ReceiverPlayerStateMessage.idle, ReceiverIdleReasonMessage.none) =>
      ReceiverPhase.idle,
  };

  static LoadRequestMessage requestOf({required GoogleCastMedia media}) =>
      LoadRequestMessage(
        url: media.url.uri.toString(),
        contentType: media.contentType.value,
        title: media.title.text,
        artist: media.album.text,
        durationSeconds: media.length.orZero.inMilliseconds / 1000,
        positionSeconds: media.position.inMilliseconds / 1000,
        autoplay: true,
      );

  static Duration _duration({required double seconds}) =>
      seconds.isFinite && seconds > 0
      ? Duration(milliseconds: (seconds * 1000).round())
      : Duration.zero;

  static Future<void> _quietly({
    required Future<void> Function() call,
  }) async {
    try {
      await call();
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }
}
