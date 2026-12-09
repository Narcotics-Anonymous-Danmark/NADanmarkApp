@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_google_cast/adapter_google_cast.dart';
import 'package:adapter_google_cast/src/generated/google_cast_api.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';

enum NativeAnswer { succeed, fail }

final class NativeGoogleCast extends GoogleCastHostApi {
  NativeGoogleCast({
    required this.session,
    required this.answer,
    required this.receiverAt,
  });

  SessionStateMessage session;
  NativeAnswer answer;
  double? receiverAt;
  final List<String> calls = [];
  final List<LoadRequestMessage> loads = [];
  final List<double> seeks = [];

  void _record(String call) {
    calls.add(call);
    switch (answer) {
      case NativeAnswer.fail:
        throw PlatformException(code: 'session', message: 'No session');
      case NativeAnswer.succeed:
        return;
    }
  }

  @override
  Future<SessionStateMessage> start() async {
    _record('start');
    return session;
  }

  @override
  Future<void> choose() async => _record('choose');

  @override
  Future<void> load(LoadRequestMessage request) async {
    loads.add(request);
    _record('load');
  }

  @override
  Future<void> play() async => _record('play');

  @override
  Future<void> pause() async => _record('pause');

  @override
  Future<void> seek(double seconds) async {
    seeks.add(seconds);
    _record('seek');
  }

  @override
  Future<double?> position() async {
    _record('position');
    return receiverAt;
  }
}

SessionStateMessage aSession({
  bool available = true,
  bool connected = false,
  bool connecting = false,
  String? deviceName,
}) => SessionStateMessage(
  available: available,
  connected: connected,
  connecting: connecting,
  deviceName: deviceName,
);

MediaStatusMessage aStatus({
  ReceiverPlayerStateMessage playerState = ReceiverPlayerStateMessage.playing,
  ReceiverIdleReasonMessage idleReason = ReceiverIdleReasonMessage.none,
  double positionSeconds = 0,
  double durationSeconds = 0,
}) => MediaStatusMessage(
  playerState: playerState,
  idleReason: idleReason,
  positionSeconds: positionSeconds,
  durationSeconds: durationSeconds,
);

({
  PigeonGoogleCast port,
  NativeGoogleCast native,
  StreamController<GoogleCastEventMessage> events,
})
rig({NativeAnswer answer = NativeAnswer.succeed}) {
  final native = NativeGoogleCast(
    session: aSession(),
    answer: answer,
    receiverAt: 12.5,
  );
  final events = StreamController<GoogleCastEventMessage>.broadcast();
  addTearDown(events.close);
  return (
    port: PigeonGoogleCast(host: native, events: events.stream),
    native: native,
    events: events,
  );
}

final GoogleCastMedia media = GoogleCastMedia(
  url: AudioUrl(Uri.parse('https://audio.test/chapter-1.mp3')),
  contentType: GoogleCastContentType.mpeg,
  title: const TrackTitle('Chapter 1'),
  album: const PlaylistTitle('Basis Tekst'),
  length: const KnownLength(duration: Duration(seconds: 490)),
  position: const Duration(milliseconds: 300500),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sessions', () {
    test('start maps the native answer', () async {
      final setup = rig();
      setup.native.session = aSession(connected: true, deviceName: 'Stue');
      expect(
        await setup.port.start(),
        const GoogleCastConnected(
          receiver: NamedReceiver(name: GoogleCastDeviceName('Stue')),
        ),
      );
    });

    test('a failing start means no receivers', () async {
      final setup = rig(answer: NativeAnswer.fail);
      expect(await setup.port.start(), const GoogleCastNoReceivers());
    });

    test('the session mapping', () {
      expect(
        PigeonGoogleCast.sessionOf(
          message: aSession(connected: true, deviceName: '  '),
        ),
        const GoogleCastConnected(receiver: UnnamedReceiver()),
      );
      expect(
        PigeonGoogleCast.sessionOf(message: aSession(connected: true)),
        const GoogleCastConnected(receiver: UnnamedReceiver()),
      );
      expect(
        PigeonGoogleCast.sessionOf(message: aSession(connecting: true)),
        const GoogleCastConnecting(),
      );
      expect(
        PigeonGoogleCast.sessionOf(message: aSession()),
        const GoogleCastReceiversFound(),
      );
      expect(
        PigeonGoogleCast.sessionOf(message: aSession(available: false)),
        const GoogleCastNoReceivers(),
      );
    });

    test('session and status events go to their own streams', () async {
      final setup = rig();
      final sessions = <GoogleCastSession>[];
      final statuses = <ReceiverStatus>[];
      setup.port.sessions.listen(sessions.add);
      setup.port.statuses.listen(statuses.add);
      setup.events
        ..add(SessionChangedMessage(session: aSession(connecting: true)))
        ..add(
          MediaStatusChangedMessage(
            status: aStatus(positionSeconds: 75.4, durationSeconds: 490),
          ),
        );
      await pumpEventQueue();
      expect(sessions, [const GoogleCastConnecting()]);
      expect(statuses, [
        const ReceiverStatus(
          phase: ReceiverPhase.playing,
          position: Duration(milliseconds: 75400),
          length: KnownLength(duration: Duration(seconds: 490)),
        ),
      ]);
    });
  });

  group('receiver phases', () {
    test('idle reasons become phases', () {
      final phases = {
        ReceiverIdleReasonMessage.finished: ReceiverPhase.finished,
        ReceiverIdleReasonMessage.cancelled: ReceiverPhase.cancelled,
        ReceiverIdleReasonMessage.interrupted: ReceiverPhase.interrupted,
        ReceiverIdleReasonMessage.error: ReceiverPhase.failed,
        ReceiverIdleReasonMessage.none: ReceiverPhase.idle,
      };
      for (final entry in phases.entries) {
        expect(
          PigeonGoogleCast.phaseOf(
            playerState: ReceiverPlayerStateMessage.idle,
            idleReason: entry.key,
          ),
          entry.value,
        );
      }
    });

    test('other player states', () {
      final phases = {
        ReceiverPlayerStateMessage.loading: ReceiverPhase.loading,
        ReceiverPlayerStateMessage.buffering: ReceiverPhase.buffering,
        ReceiverPlayerStateMessage.playing: ReceiverPhase.playing,
        ReceiverPlayerStateMessage.paused: ReceiverPhase.paused,
        ReceiverPlayerStateMessage.unknown: ReceiverPhase.unknown,
      };
      for (final entry in phases.entries) {
        expect(
          PigeonGoogleCast.phaseOf(
            playerState: entry.key,
            idleReason: ReceiverIdleReasonMessage.none,
          ),
          entry.value,
        );
      }
    });

    test('no duration is an unknown length', () {
      expect(
        PigeonGoogleCast.statusOf(message: aStatus()),
        const ReceiverStatus(
          phase: ReceiverPhase.playing,
          position: Duration.zero,
          length: UnknownLength(),
        ),
      );
    });
  });

  group('media calls', () {
    test('load sends the legacy fields', () async {
      final setup = rig();
      expect(await setup.port.load(media: media), const GoogleCastLoaded());
      final sent = setup.native.loads.single;
      expect(sent.url, 'https://audio.test/chapter-1.mp3');
      expect(sent.contentType, 'audio/mpeg');
      expect(sent.title, 'Chapter 1');
      expect(sent.artist, 'Basis Tekst');
      expect(sent.durationSeconds, 490);
      expect(sent.positionSeconds, 300.5);
      expect(sent.autoplay, isTrue);
    });

    test('a failed load carries the native message', () async {
      final setup = rig(answer: NativeAnswer.fail);
      expect(
        await setup.port.load(media: media),
        const GoogleCastLoadFailed(
          detail: GoogleCastFailureDetail('session: No session'),
        ),
      );
    });

    test('play, pause, seek and choose reach the native side', () async {
      final setup = rig();
      await setup.port.play();
      await setup.port.pause();
      await setup.port.seek(position: const Duration(milliseconds: 1500));
      await setup.port.choose();
      expect(setup.native.calls, ['play', 'pause', 'seek', 'choose']);
      expect(setup.native.seeks, [1.5]);
    });

    test('native failures of media calls are swallowed', () async {
      final setup = rig(answer: NativeAnswer.fail);
      await setup.port.play();
      await setup.port.pause();
      await setup.port.seek(position: Duration.zero);
      await setup.port.choose();
      expect(setup.native.calls, hasLength(4));
    });

    test('position', () async {
      final setup = rig();
      expect(
        await setup.port.position(),
        const ReceiverAt(position: Duration(milliseconds: 12500)),
      );
      setup.native.receiverAt = null;
      expect(await setup.port.position(), const ReceiverPositionUnknown());
      setup.native.answer = NativeAnswer.fail;
      expect(await setup.port.position(), const ReceiverPositionUnknown());
    });
  });

  test('without the plugin nothing throws', () async {
    final port = PigeonGoogleCast(
      host: GoogleCastHostApi(),
      events: const Stream.empty(),
    );
    expect(await port.start(), const GoogleCastNoReceivers());
    expect(await port.load(media: media), isA<GoogleCastLoadFailed>());
    expect(await port.position(), const ReceiverPositionUnknown());
    await port.play();
    expect(googleCastOverrides(), hasLength(1));
  });
}
