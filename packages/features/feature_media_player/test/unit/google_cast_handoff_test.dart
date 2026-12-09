@Tags(['unit'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Google Cast session state', () {
    test('not started until the receiver side answers', () async {
      final container = TestContainer.build();
      addTearDown(container.dispose);
      expect(
        container.read(googleCastSessionProvider),
        const GoogleCastNotStarted(),
      );
      await flush();
      expect(
        container.read(googleCastSessionProvider),
        const GoogleCastNoReceivers(),
      );
    });

    test('the player starts the session once', () async {
      final harness = playerHarness();
      await flush();
      expect(
        harness.container.read(googleCastSessionProvider),
        const GoogleCastNoReceivers(),
      );
      expect(harness.googleCast.starts, const CallCount(1));
    });

    test('session changes are followed', () async {
      final harness = playerHarness();
      harness.googleCast.session(session: const GoogleCastConnecting());
      expect(
        harness.container.read(googleCastSessionProvider),
        const GoogleCastConnecting(),
      );
    });

    test('choose opens the picker', () async {
      final harness = playerHarness();
      await harness.container.read(googleCastSessionProvider.notifier).choose();
      expect(harness.googleCast.chooses, const CallCount(1));
    });
  });

  group('Google Cast handoff', () {
    test('connect mid-track hands over at the same position', () async {
      final harness = playerHarness();
      await harness.start();
      await harness.advance(300.seconds);
      await harness.connect();
      expect(harness.googleCast.lastLoad.position, 300.seconds);
      expect(
        harness.googleCast.lastLoad.url.uri.toString(),
        chapterTrackId(index: const TrackIndex(0)).value,
      );
      expect(harness.engine.playback, EnginePlayback.stopped);
      expect(harness.active.status, ActiveStatus.loading);
      await harness.receiver(
        phase: ReceiverPhase.playing,
        position: 300.seconds,
      );
      expect(harness.active.status, ActiveStatus.playing);
    });

    test('disconnect returns to local playback', () async {
      final harness = playerHarness();
      await harness.connect();
      await harness.start();
      await harness.receiver(phase: ReceiverPhase.playing);
      harness.googleCast.receiverAt = 420.seconds;
      await harness.advance(1.seconds);
      expect(harness.active.position, 420.seconds);
      await harness.disconnect();
      expect(harness.engine.loads.last.startAt, 420.seconds);
      expect(harness.engine.playback, EnginePlayback.playing);
      expect(harness.googleCast.pauses, const CallCount(1));
    });

    test('paused state survives handoff', () async {
      final harness = playerHarness();
      await harness.start();
      await harness.advance(50.seconds);
      await harness.player.pause();
      await harness.connect();
      expect(harness.googleCast.lastLoad.position, 50.seconds);
      expect(harness.active.status, ActiveStatus.paused);
      expect(harness.googleCast.pauses, const CallCount(1));
    });

    test('idle player only switches the route', () async {
      final harness = playerHarness();
      await harness.connect();
      expect(harness.googleCast.loads, isEmpty);
      await harness.start();
      expect(harness.googleCast.loads, hasLength(1));
      expect(harness.engine.loads, isEmpty);
    });

    test("previous item's FINISHED is ignored", () async {
      final harness = playerHarness();
      await harness.connect();
      await harness.start();
      await harness.receiver(phase: ReceiverPhase.finished);
      expect(harness.active.trackIndex, const TrackIndex(0));
      expect(harness.googleCast.loads, hasLength(1));
    });

    test('receiver finish advances the book', () async {
      final harness = playerHarness();
      await harness.connect();
      await harness.start();
      await harness.receiver(phase: ReceiverPhase.playing);
      await harness.receiver(phase: ReceiverPhase.finished);
      expect(harness.active.trackIndex, const TrackIndex(1));
      expect(harness.googleCast.lastLoad.position, Duration.zero);
    });

    test('a receiver error stops the player', () async {
      final harness = playerHarness();
      await harness.connect();
      await harness.start();
      await harness.receiver(phase: ReceiverPhase.failed);
      expect(harness.state, const PlayerIdle());
    });
  });

  group('Local controls suppressed while casting', () {
    test('one notification while casting', () async {
      final harness = playerHarness();
      await harness.start();
      expect(harness.session.visibility, SessionVisibility.shown);
      await harness.connect();
      expect(harness.session.visibility, SessionVisibility.hidden);
      final shown = harness.session.shown.length;
      final updates = harness.session.playbacks.length;
      await harness.receiver(phase: ReceiverPhase.playing);
      await harness.player.pause();
      await harness.advance(6.seconds);
      expect(harness.session.shown, hasLength(shown));
      expect(harness.session.playbacks, hasLength(updates));
      expect(harness.session.visibility, SessionVisibility.hidden);
    });

    test('notification returns after casting', () async {
      final harness = playerHarness();
      await harness.start();
      await harness.connect();
      await harness.disconnect();
      expect(harness.session.visibility, SessionVisibility.shown);
      expect(harness.session.lastTrack.title, const TrackTitle('Chapter 1'));
    });
  });

  group('AirPlay', () {
    test('the route is read and followed', () async {
      final harness = playerHarness();
      expect(
        harness.container.read(airPlayRouteProvider),
        const AirPlayNotRead(),
      );
      await flush();
      expect(
        harness.container.read(airPlayRouteProvider),
        const AirPlayUnsupported(),
      );
      harness.airPlay.switchTo(route: const AirPlayOutput());
      expect(
        harness.container.read(airPlayRouteProvider),
        const AirPlayOutput(),
      );
      await harness.container.read(airPlayRouteProvider.notifier).choose();
      expect(harness.airPlay.chooses, const CallCount(1));
    });

    test('the lock-screen session stays while AirPlay is the output', () async {
      final harness = playerHarness();
      harness.container.read(airPlayRouteProvider);
      await harness.start();
      final published = harness.session.playbacks.length;
      harness.airPlay.switchTo(route: const AirPlayOutput());
      await harness.advance(6.seconds);
      expect(harness.session.visibility, SessionVisibility.shown);
      expect(harness.engine.playback, EnginePlayback.playing);
      expect(harness.session.playbacks.length, greaterThan(published));
    });
  });
}
