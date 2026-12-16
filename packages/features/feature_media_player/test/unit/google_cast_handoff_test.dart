@Tags(['unit'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('Google Cast session state', () {
    test('not started before the receiver side answers', () {
      final fixture = _Fixture.withoutPlayer();

      expect(fixture.castSession, const GoogleCastNotStarted());
    });

    test('no receivers once the receiver side answers', () async {
      final fixture = _Fixture.withoutPlayer();

      await fixture.settleCastSession();

      expect(fixture.castSession, const GoogleCastNoReceivers());
    });

    test('the player starts the session once', () async {
      final fixture = _Fixture();

      await fixture.settle();

      expect(fixture.castSession, const GoogleCastNoReceivers());
      expect(fixture.googleCast.starts, const CallCount(1));
    });

    test('session changes are followed', () async {
      final fixture = _Fixture();

      await fixture.switchCastSession(session: const GoogleCastConnecting());

      expect(fixture.castSession, const GoogleCastConnecting());
    });

    test('choose opens the picker', () async {
      final fixture = _Fixture();

      await fixture.chooseCastReceiver();

      expect(fixture.googleCast.chooses, const CallCount(1));
    });
  });

  group('Google Cast handoff', () {
    test('connect mid-track hands over at the same position', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 300.seconds);

      await fixture.connect();

      expect(fixture.googleCast.lastLoad.position, 300.seconds);
      expect(
        fixture.googleCast.lastLoad.url.uri.toString(),
        chapterTrackId(index: const TrackIndex(0)).value,
      );
    });

    test('connect mid-track stops local playback', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 300.seconds);

      await fixture.connect();

      expect(fixture.engine.playback, EnginePlayback.stopped);
    });

    test('the handed over item loads until the receiver plays', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 300.seconds);

      await fixture.connect();

      expect(fixture.active.status, ActiveStatus.loading);
    });

    test('the handed over item plays once the receiver plays', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 300.seconds);
      await fixture.connect();

      await fixture.receiver(
        phase: ReceiverPhase.playing,
        position: 300.seconds,
      );

      expect(fixture.active.status, ActiveStatus.playing);
    });

    test('the position follows the receiver while casting', () async {
      final fixture = _Fixture();
      await fixture.connect();
      await fixture.start();
      await fixture.receiver(phase: ReceiverPhase.playing);

      await fixture.tickWithReceiverAt(position: 420.seconds);

      expect(fixture.active.position, 420.seconds);
    });

    test('disconnect returns to local playback', () async {
      final fixture = _Fixture();
      await fixture.connect();
      await fixture.start();
      await fixture.receiver(phase: ReceiverPhase.playing);
      await fixture.tickWithReceiverAt(position: 420.seconds);

      await fixture.disconnect();

      expect(fixture.engine.loads.last.startAt, 420.seconds);
      expect(fixture.engine.playback, EnginePlayback.playing);
      expect(fixture.googleCast.pauses, const CallCount(1));
    });

    test('paused state survives handoff', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 50.seconds);
      await fixture.pause();

      await fixture.connect();

      expect(fixture.googleCast.lastLoad.position, 50.seconds);
      expect(fixture.active.status, ActiveStatus.paused);
      expect(fixture.googleCast.pauses, const CallCount(1));
    });

    test('idle player only switches the route', () async {
      final fixture = _Fixture();

      await fixture.connect();

      expect(fixture.googleCast.loads, isEmpty);
    });

    test('starting after connecting plays on the receiver only', () async {
      final fixture = _Fixture();
      await fixture.connect();

      await fixture.start();

      expect(fixture.googleCast.loads, hasLength(1));
      expect(fixture.engine.loads, isEmpty);
    });

    test("previous item's FINISHED is ignored", () async {
      final fixture = _Fixture();
      await fixture.connect();
      await fixture.start();

      await fixture.receiver(phase: ReceiverPhase.finished);

      expect(fixture.active.trackIndex, const TrackIndex(0));
      expect(fixture.googleCast.loads, hasLength(1));
    });

    test('receiver finish advances the book', () async {
      final fixture = _Fixture();
      await fixture.connect();
      await fixture.start();

      await fixture.receiver(phase: ReceiverPhase.playing);
      await fixture.receiver(phase: ReceiverPhase.finished);

      expect(fixture.active.trackIndex, const TrackIndex(1));
      expect(fixture.googleCast.lastLoad.position, Duration.zero);
    });

    test('a receiver error stops the player', () async {
      final fixture = _Fixture();
      await fixture.connect();
      await fixture.start();

      await fixture.receiver(phase: ReceiverPhase.failed);

      expect(fixture.state, const PlayerIdle());
    });
  });

  group('Local controls suppressed while casting', () {
    test('the notification shows before casting', () async {
      final fixture = _Fixture();

      await fixture.start();

      expect(fixture.session.visibility, SessionVisibility.shown);
    });

    test('connecting hides the notification', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.connect();

      expect(fixture.session.visibility, SessionVisibility.hidden);
    });

    test('one notification while casting', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.connect();
      final shown = fixture.session.shown.length;
      final updates = fixture.session.playbacks.length;

      await fixture.receiver(phase: ReceiverPhase.playing);
      await fixture.pause();
      await fixture.advance(by: 6.seconds);

      expect(fixture.session.shown, hasLength(shown));
      expect(fixture.session.playbacks, hasLength(updates));
      expect(fixture.session.visibility, SessionVisibility.hidden);
    });

    test('notification returns after casting', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.connect();

      await fixture.disconnect();

      expect(fixture.session.visibility, SessionVisibility.shown);
      expect(fixture.session.lastTrack.title, const TrackTitle('Chapter 1'));
    });
  });

  group('AirPlay', () {
    test('the route is not read at first', () {
      final fixture = _Fixture();

      expect(fixture.airPlayRoute, const AirPlayNotRead());
    });

    test('the route is read', () async {
      final fixture = _Fixture();

      await fixture.settleAirPlay();

      expect(fixture.airPlayRoute, const AirPlayUnsupported());
    });

    test('the route is followed', () async {
      final fixture = _Fixture();
      await fixture.settleAirPlay();

      fixture.switchAirPlay(route: const AirPlayOutput());

      expect(fixture.airPlayRoute, const AirPlayOutput());
    });

    test('choose opens the AirPlay picker', () async {
      final fixture = _Fixture();

      await fixture.chooseAirPlay();

      expect(fixture.airPlay.chooses, const CallCount(1));
    });

    test('the lock-screen session stays while AirPlay is the output', () async {
      final fixture = _Fixture()..followAirPlay();
      await fixture.start();
      final published = fixture.session.playbacks.length;

      fixture.switchAirPlay(route: const AirPlayOutput());
      await fixture.advance(by: 6.seconds);

      expect(fixture.session.visibility, SessionVisibility.shown);
      expect(fixture.engine.playback, EnginePlayback.playing);
      expect(fixture.session.playbacks.length, greaterThan(published));
    });
  });
}

final class _Fixture {
  factory _Fixture() {
    TestWidgetsFlutterBinding.ensureInitialized();
    return _Fixture._(harness: playerHarness());
  }

  factory _Fixture.withoutPlayer() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = TestContainer.build();
    addTearDown(container.dispose);
    return _Fixture._(harness: PlayerHarness(container: container));
  }

  const _Fixture._({required PlayerHarness harness}) : _harness = harness;

  final PlayerHarness _harness;

  GoogleCastMimic get googleCast => _harness.googleCast;

  AudioEngineMimic get engine => _harness.engine;

  MediaSessionMimic get session => _harness.session;

  AirPlayMimic get airPlay => _harness.airPlay;

  PlayerState get state => _harness.state;

  PlayerActive get active => _harness.active;

  GoogleCastSession get castSession =>
      _harness.container.read(googleCastSessionProvider);

  AirPlayRoute get airPlayRoute =>
      _harness.container.read(airPlayRouteProvider);

  Future<void> settle() => flush();

  Future<void> settleCastSession() async {
    _harness.container.read(googleCastSessionProvider);
    await flush();
  }

  Future<void> settleAirPlay() async {
    followAirPlay();
    await flush();
  }

  Future<void> switchCastSession({required GoogleCastSession session}) async =>
      googleCast.session(session: session);

  Future<void> chooseCastReceiver() =>
      _harness.container.read(googleCastSessionProvider.notifier).choose();

  void followAirPlay() => _harness.container.read(airPlayRouteProvider);

  void switchAirPlay({required AirPlayRoute route}) =>
      airPlay.switchTo(route: route);

  Future<void> chooseAirPlay() =>
      _harness.container.read(airPlayRouteProvider.notifier).choose();

  Future<void> start() => _harness.start();

  Future<void> pause() => _harness.player.pause();

  Future<void> advance({required Duration by}) => _harness.advance(by);

  Future<void> connect() => _harness.connect();

  Future<void> disconnect() => _harness.disconnect();

  Future<void> receiver({
    required ReceiverPhase phase,
    Duration position = Duration.zero,
  }) => _harness.receiver(phase: phase, position: position);

  Future<void> tickWithReceiverAt({required Duration position}) async {
    googleCast.receiverAt = position;
    await _harness.advance(1.seconds);
  }
}
