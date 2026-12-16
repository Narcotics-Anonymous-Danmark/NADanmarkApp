@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_google_cast/adapter_google_cast.dart';
import 'package:adapter_google_cast/src/generated/google_cast_api.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';

import '../support/google_cast_host_api_mimic.dart';

void main() {
  group('sessions', () {
    test('start maps the native answer', () async {
      final fixture = _Fixture(
        session: const CastSessionScript(
          connected: CastFlag.on,
          deviceName: Named(name: CastDeviceNameText('Stue')),
        ),
      );

      final session = await fixture.port.start();

      expect(
        session,
        const GoogleCastConnected(
          receiver: NamedReceiver(name: GoogleCastDeviceName('Stue')),
        ),
      );
    });

    test('a failing start means no receivers', () async {
      final fixture = _Fixture(answer: NativeCastAnswer.fail);

      final session = await fixture.port.start();

      expect(session, const GoogleCastNoReceivers());
    });

    test('session events go to the session stream', () async {
      final fixture = _Fixture();

      final sessions = await fixture.sessionsAfter(
        event: SessionChangedMessage(
          session: const CastSessionScript(connecting: CastFlag.on).message,
        ),
      );

      expect(sessions, [const GoogleCastConnecting()]);
    });

    test('status events go to the status stream', () async {
      final fixture = _Fixture();

      final statuses = await fixture.statusesAfter(
        event: MediaStatusChangedMessage(
          status: _aStatus(
            position: const CastSeconds(75.4),
            duration: const CastSeconds(490),
          ),
        ),
      );

      expect(statuses, [
        const ReceiverStatus(
          phase: ReceiverPhase.playing,
          position: Duration(milliseconds: 75400),
          length: KnownLength(duration: Duration(seconds: 490)),
        ),
      ]);
    });
  });

  group('session mapping', () {
    test('a blank device name is an unnamed receiver', () {
      expect(
        PigeonGoogleCast.sessionOf(
          message: const CastSessionScript(
            connected: CastFlag.on,
            deviceName: Named(name: CastDeviceNameText('  ')),
          ).message,
        ),
        const GoogleCastConnected(receiver: UnnamedReceiver()),
      );
    });

    test('no device name is an unnamed receiver', () {
      expect(
        PigeonGoogleCast.sessionOf(
          message: const CastSessionScript(connected: CastFlag.on).message,
        ),
        const GoogleCastConnected(receiver: UnnamedReceiver()),
      );
    });

    test('connecting', () {
      expect(
        PigeonGoogleCast.sessionOf(
          message: const CastSessionScript(connecting: CastFlag.on).message,
        ),
        const GoogleCastConnecting(),
      );
    });

    test('available receivers are found', () {
      expect(
        PigeonGoogleCast.sessionOf(message: const CastSessionScript().message),
        const GoogleCastReceiversFound(),
      );
    });

    test('nothing available means no receivers', () {
      expect(
        PigeonGoogleCast.sessionOf(
          message: const CastSessionScript(available: CastFlag.off).message,
        ),
        const GoogleCastNoReceivers(),
      );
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

      final mapped = phases.map(
        (reason, phase) => MapEntry(
          reason,
          PigeonGoogleCast.phaseOf(
            playerState: ReceiverPlayerStateMessage.idle,
            idleReason: reason,
          ),
        ),
      );

      expect(mapped, phases);
    });

    test('other player states', () {
      final phases = {
        ReceiverPlayerStateMessage.loading: ReceiverPhase.loading,
        ReceiverPlayerStateMessage.buffering: ReceiverPhase.buffering,
        ReceiverPlayerStateMessage.playing: ReceiverPhase.playing,
        ReceiverPlayerStateMessage.paused: ReceiverPhase.paused,
        ReceiverPlayerStateMessage.unknown: ReceiverPhase.unknown,
      };

      final mapped = phases.map(
        (state, phase) => MapEntry(
          state,
          PigeonGoogleCast.phaseOf(
            playerState: state,
            idleReason: ReceiverIdleReasonMessage.none,
          ),
        ),
      );

      expect(mapped, phases);
    });

    test('no duration is an unknown length', () {
      expect(
        PigeonGoogleCast.statusOf(message: _aStatus()),
        const ReceiverStatus(
          phase: ReceiverPhase.playing,
          position: Duration.zero,
          length: UnknownLength(),
        ),
      );
    });
  });

  group('loading media', () {
    test('a successful load is loaded', () async {
      final fixture = _Fixture();

      final loaded = await fixture.port.load(media: _media);

      expect(loaded, const GoogleCastLoaded());
    });

    test('load sends the legacy fields', () async {
      final fixture = _Fixture();

      await fixture.port.load(media: _media);

      final sent = fixture.sentLoad;
      expect(sent.url, 'https://audio.test/chapter-1.mp3');
      expect(sent.contentType, 'audio/mpeg');
      expect(sent.title, 'Chapter 1');
      expect(sent.artist, 'Basis Tekst');
      expect(sent.durationSeconds, 490);
      expect(sent.positionSeconds, 300.5);
      expect(sent.autoplay, isTrue);
    });

    test('a failed load carries the native message', () async {
      final fixture = _Fixture(answer: NativeCastAnswer.fail);

      final loaded = await fixture.port.load(media: _media);

      expect(
        loaded,
        const GoogleCastLoadFailed(
          detail: GoogleCastFailureDetail('session: No session'),
        ),
      );
    });
  });

  group('media calls', () {
    test('play, pause, seek and choose reach the native side', () async {
      final fixture = _Fixture();

      await fixture.playPauseSeekAndChoose(
        seekTo: const Duration(milliseconds: 1500),
      );

      expect(fixture.calls, ['play', 'pause', 'seek', 'choose']);
    });

    test('seeks are sent in seconds', () async {
      final fixture = _Fixture();

      await fixture.port.seek(position: const Duration(milliseconds: 1500));

      expect(fixture.seeks, [1.5]);
    });

    test('native failures of media calls are swallowed', () async {
      final fixture = _Fixture(answer: NativeCastAnswer.fail);

      await fixture.playPauseSeekAndChoose(seekTo: Duration.zero);

      expect(fixture.calls, hasLength(4));
    });
  });

  group('position', () {
    test('the receiver position', () async {
      final fixture = _Fixture();

      final position = await fixture.port.position();

      expect(
        position,
        const ReceiverAt(position: Duration(milliseconds: 12500)),
      );
    });

    test('no native position is unknown', () async {
      final fixture = _Fixture(receiverAt: const NoPosition());

      final position = await fixture.port.position();

      expect(position, const ReceiverPositionUnknown());
    });

    test('a failing native position is unknown', () async {
      final fixture = _Fixture(answer: NativeCastAnswer.fail);

      final position = await fixture.port.position();

      expect(position, const ReceiverPositionUnknown());
    });
  });

  group('without the plugin', () {
    test('start means no receivers', () async {
      final port = _Fixture.withoutPlugin();

      expect(await port.start(), const GoogleCastNoReceivers());
    });

    test('load fails', () async {
      final port = _Fixture.withoutPlugin();

      expect(await port.load(media: _media), isA<GoogleCastLoadFailed>());
    });

    test('the position is unknown', () async {
      final port = _Fixture.withoutPlugin();

      expect(await port.position(), const ReceiverPositionUnknown());
    });

    test('play does not throw', () async {
      final port = _Fixture.withoutPlugin();

      await expectLater(port.play(), completes);
    });
  });

  group('googleCastOverrides', () {
    test('binds the port', () {
      expect(googleCastOverrides(), hasLength(1));
    });
  });
}

final GoogleCastMedia _media = GoogleCastMedia(
  url: AudioUrl(Uri.parse('https://audio.test/chapter-1.mp3')),
  contentType: GoogleCastContentType.mpeg,
  title: const TrackTitle('Chapter 1'),
  album: const PlaylistTitle('Basis Tekst'),
  length: const KnownLength(duration: Duration(seconds: 490)),
  position: const Duration(milliseconds: 300500),
);

MediaStatusMessage _aStatus({
  CastSeconds position = const CastSeconds(0),
  CastSeconds duration = const CastSeconds(0),
}) => MediaStatusMessage(
  playerState: ReceiverPlayerStateMessage.playing,
  idleReason: ReceiverIdleReasonMessage.none,
  positionSeconds: position.value,
  durationSeconds: duration.value,
);

final class _Fixture {
  factory _Fixture({
    CastSessionScript session = const CastSessionScript(),
    NativeCastAnswer answer = NativeCastAnswer.succeed,
    ReceiverPositionScript receiverAt = const AtSeconds(
      seconds: CastSeconds(12.5),
    ),
  }) {
    TestWidgetsFlutterBinding.ensureInitialized();
    final native = GoogleCastHostApiMimic(
      session: session.message,
      answer: answer,
      receiverAt: receiverAt,
    );
    final events = StreamController<GoogleCastEventMessage>.broadcast();
    addTearDown(events.close);
    return _Fixture._(
      port: PigeonGoogleCast(host: native, events: events.stream),
      native: native,
      events: events,
    );
  }

  const _Fixture._({
    required this.port,
    required GoogleCastHostApiMimic native,
    required StreamController<GoogleCastEventMessage> events,
  }) : _native = native,
       _events = events;

  static PigeonGoogleCast withoutPlugin() {
    TestWidgetsFlutterBinding.ensureInitialized();
    return PigeonGoogleCast(
      host: GoogleCastHostApi(),
      events: const Stream.empty(),
    );
  }

  final PigeonGoogleCast port;
  final GoogleCastHostApiMimic _native;
  final StreamController<GoogleCastEventMessage> _events;

  List<String> get calls => _native.calls;

  List<double> get seeks => _native.seeks;

  LoadRequestMessage get sentLoad => _native.loads.single;

  Future<List<GoogleCastSession>> sessionsAfter({
    required GoogleCastEventMessage event,
  }) async {
    final sessions = <GoogleCastSession>[];
    port.sessions.listen(sessions.add);
    _events.add(event);
    await pumpEventQueue();
    return sessions;
  }

  Future<List<ReceiverStatus>> statusesAfter({
    required GoogleCastEventMessage event,
  }) async {
    final statuses = <ReceiverStatus>[];
    port.statuses.listen(statuses.add);
    _events.add(event);
    await pumpEventQueue();
    return statuses;
  }

  Future<void> playPauseSeekAndChoose({required Duration seekTo}) async {
    await port.play();
    await port.pause();
    await port.seek(position: seekTo);
    await port.choose();
  }
}
