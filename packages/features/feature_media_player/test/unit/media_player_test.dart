@Tags(['unit'])
library;

import 'dart:async';

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('Single global player and status', () {
    test('idle at start', () {
      final fixture = _Fixture();

      expect(fixture.state, const PlayerIdle());
    });
  });

  group('Play semantics', () {
    test('continue a book', () async {
      final fixture = _Fixture.resumingAt();

      await fixture.start();

      expect(fixture.active.trackIndex, const TrackIndex(4));
      expect(fixture.engine.loads.single.startAt, 120.seconds);
      expect(
        fixture.engine.loads.single.item.url.uri.toString(),
        chapterTrackId(index: const TrackIndex(4)).value,
      );
    });

    test('explicit other chapter starts at zero', () async {
      final fixture = _Fixture.resumingAt();

      await fixture.start(request: const StartTrack(index: TrackIndex(2)));

      expect(fixture.active.trackIndex, const TrackIndex(2));
      expect(fixture.engine.loads.single.startAt, Duration.zero);
    });

    test('tiny resume position is dropped', () async {
      final fixture = _Fixture.resumingAt(position: 2.seconds);

      await fixture.start();

      expect(fixture.engine.loads.single.startAt, Duration.zero);
    });

    test('stale resume track is found by id', () async {
      final fixture = _Fixture(
        storedValues: aStoredResumePoint(
          point: ResumePoint(
            trackId: chapterTrackId(index: const TrackIndex(3)),
            trackIndex: const TrackIndex(1),
            position: 60.seconds,
            length: const UnknownLength(),
            updatedAt: aResumeTime,
          ),
        ),
      );

      await fixture.start();

      expect(fixture.active.trackIndex, const TrackIndex(3));
      expect(fixture.engine.loads.single.startAt, 60.seconds);
    });

    test('starting the active playlist again pauses it', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.start();

      expect(fixture.active.status, ActiveStatus.paused);
    });

    test('starting the paused chapter plays it without reloading', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.start();

      await fixture.start(request: const StartTrack(index: TrackIndex(0)));

      expect(fixture.active.status, ActiveStatus.playing);
      expect(fixture.engine.loads, hasLength(1));
    });

    test('switching playlists keeps the place of the first', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 42.seconds);

      await fixture.startPlaylist(playlist: aBookPlaylist(id: _howAndWhy));

      expect(fixture.storedPosition(), 42.seconds);
      expect(fixture.active.playlist.id, _howAndWhy);
    });

    test('an empty playlist does nothing', () async {
      final fixture = _Fixture();

      await fixture.startPlaylist(
        playlist: aBookPlaylist(chapters: const ChapterCount(0)),
      );

      expect(fixture.state, const PlayerIdle());
    });
  });

  group('Track start and status transitions', () {
    test('a track is loading until the engine runs', () async {
      final fixture = _Fixture.resumingAt(start: EngineStart.onCue);

      await fixture.start();

      expect(fixture.active.status, ActiveStatus.loading);
      expect(fixture.engine.loads.single.startAt, 120.seconds);
    });

    test('a loading track plays once the engine runs', () async {
      final fixture = _Fixture.resumingAt(start: EngineStart.onCue);
      await fixture.start();

      await fixture.runEngine();

      expect(fixture.active.status, ActiveStatus.playing);
    });

    test('engine length replaces the label', () async {
      final fixture = _Fixture(length: KnownLength(duration: 491.seconds));

      await fixture.start();

      expect(fixture.active.length, KnownLength(duration: 491.seconds));
    });

    test(
      'a speak without a label takes the length reported while loading',
      () async {
        final fixture = _Fixture(length: KnownLength(duration: 600.seconds));

        await fixture.startPlaylist(playlist: aSpeakPlaylist());

        expect(fixture.active.length, KnownLength(duration: 600.seconds));
        expect(
          fixture.session.shown.last.length,
          KnownLength(duration: 600.seconds),
        );
      },
    );

    test(
      'a speak can be scrubbed once the engine reported its length',
      () async {
        final fixture = _Fixture(length: KnownLength(duration: 600.seconds));
        await fixture.startPlaylist(playlist: aSpeakPlaylist());

        await fixture.player.seekTo(position: 250.seconds);
        await flush();

        expect(fixture.engine.seeks, [250.seconds]);
        expect(fixture.active.position, 250.seconds);
        expect(
          fixture.storedPosition(kind: PlaylistKind.speak, id: aSpeakUrl),
          250.seconds,
        );
      },
    );

    test('the label length is used until the engine knows better', () async {
      final fixture = _Fixture(start: EngineStart.onCue);

      await fixture.start();

      expect(fixture.active.length, KnownLength(duration: 490.seconds));
    });

    test('events from a released item are ignored', () async {
      final fixture = _Fixture();
      await fixture.start();
      final stale = fixture.engine.token;
      await fixture.player.next();
      await flush();

      await fixture.emit(event: EngineEnded(token: stale));

      expect(fixture.active.trackIndex, const TrackIndex(1));
    });

    test('a track is loading while its load is held', () async {
      final fixture = _Fixture(gate: LoadGate.held);

      await fixture.beginStart();

      expect(fixture.active.status, ActiveStatus.loading);
    });

    test('closing while a track loads does not start it', () async {
      final fixture = _Fixture(gate: LoadGate.held);
      await fixture.beginStart();

      await fixture.player.stop();
      await fixture.openLoads();

      expect(fixture.state, const PlayerIdle());
      expect(fixture.engine.plays, const CallCount(0));
    });

    test('positions while paused are ignored', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.player.pause();

      await fixture.emit(
        event: EnginePosition(
          token: fixture.engine.token,
          position: 90.seconds,
        ),
      );

      expect(fixture.active.position, Duration.zero);
    });
  });

  group('Controls', () {
    test('skip forward', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.player.seekTo(position: 100.seconds);

      await fixture.player.seekBy(delta: MediaRules.skipForward);

      expect(fixture.active.position, 130.seconds);
      expect(fixture.engine.seeks.last, 130.seconds);
    });

    test('skip backward stops at zero', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.player.seekBy(delta: -MediaRules.skipBackward);

      expect(fixture.active.position, Duration.zero);
    });

    test('seek is clamped', () async {
      final fixture = _Fixture(length: KnownLength(duration: 300.seconds));
      await fixture.start();

      await fixture.player.seekTo(position: 400.seconds);

      expect(fixture.active.position, 299.seconds);
      expect(fixture.storedPosition(), 299.seconds);
    });

    test('stop goes idle', () async {
      final fixture = _Fixture();
      await fixture.startPlaylist(playlist: aSpeakPlaylist());

      await fixture.stopAfter(elapsed: 250.seconds);

      expect(fixture.state, const PlayerIdle());
    });

    test('stop keeps the resume point', () async {
      final fixture = _Fixture();
      final speak = aSpeakPlaylist();
      await fixture.startPlaylist(playlist: speak);

      await fixture.stopAfter(elapsed: 250.seconds);

      expect(
        fixture.storedPosition(kind: PlaylistKind.speak, id: speak.id),
        250.seconds,
      );
    });

    test('stop releases the engine and hides the session', () async {
      final fixture = _Fixture();
      await fixture.startPlaylist(playlist: aSpeakPlaylist());

      await fixture.stopAfter(elapsed: 250.seconds);

      expect(fixture.engine.releases.value, greaterThanOrEqualTo(2));
      expect(fixture.session.visibility, SessionVisibility.hidden);
    });

    test('pause keeps the place', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 7.seconds);

      await fixture.player.pause();
      await flush();

      expect(fixture.active.status, ActiveStatus.paused);
      expect(fixture.storedPosition(), 7.seconds);
    });

    test('resume plays again', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.player.pause();

      await fixture.player.resume();

      expect(fixture.active.status, ActiveStatus.playing);
    });

    test('resuming while playing does not play again', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.player.pause();
      await fixture.player.resume();

      await fixture.player.resume();

      expect(fixture.engine.plays, const CallCount(2));
    });

    test('previous on the first chapter does nothing', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.player.previous();

      expect(fixture.engine.loads, hasLength(1));
    });

    test('next starts the following chapter at zero', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.player.next();

      expect(fixture.active.trackIndex, const TrackIndex(1));
      expect(fixture.engine.loads.last.startAt, Duration.zero);
    });

    test('previous goes back one chapter', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.player.next();

      await fixture.player.previous();

      expect(fixture.active.trackIndex, const TrackIndex(0));
    });

    test('next on the last chapter does nothing', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.start(request: const StartTrack(index: TrackIndex(4)));

      await fixture.player.next();

      expect(fixture.active.trackIndex, const TrackIndex(4));
    });

    test('controls do nothing while idle', () async {
      final fixture = _Fixture();

      await fixture.player.pause();
      await fixture.player.resume();
      await fixture.player.toggle();
      await fixture.player.next();
      await fixture.player.previous();
      await fixture.player.seekTo(position: 5.seconds);
      await fixture.player.seekBy(delta: 5.seconds);
      await fixture.player.savePlace();

      expect(fixture.state, const PlayerIdle());
      expect(fixture.storage.writes, isEmpty);
    });
  });

  group('Auto-advance and end of playlist', () {
    test('chapter ends and the next starts', () async {
      final fixture = _Fixture.resumingAt(index: const TrackIndex(2));
      await fixture.start();

      await fixture.finishTrack();

      expect(fixture.active.trackIndex, const TrackIndex(3));
      expect(fixture.engine.loads.last.startAt, Duration.zero);
    });

    test('book finishes', () async {
      final fixture = _Fixture.resumingAt();
      await fixture.start();

      await fixture.finishTrack();

      expect(fixture.state, const PlayerIdle());
      expect(fixture.stored(), const NotStarted());
      expect(fixture.index().points, isEmpty);
    });

    test('error stops and keeps the place', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 40.seconds);

      await fixture.failEngine(detail: const EngineFailureDetail('404'));

      expect(fixture.state, const PlayerIdle());
      expect(fixture.storedPosition(), 40.seconds);
    });
  });

  group('Resume points', () {
    test('periodic save cadence', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.advance(by: 12.seconds);

      expect(
        fixture.storage.writes.where((key) => key == _basicTextPoint),
        hasLength(3),
      );
      expect(fixture.storedPosition(), 10.seconds);
    });

    test('index mirrors the point', () async {
      final fixture = _Fixture();
      final speak = aSpeakPlaylist();
      await fixture.startPlaylist(playlist: speak);

      await fixture.advance(by: 6.seconds);

      expect(
        fixture.index(kind: PlaylistKind.speak).stateOf(id: speak.id),
        fixture.stored(kind: PlaylistKind.speak, id: speak.id),
      );
    });

    test('malformed point is ignored', () async {
      final fixture = _Fixture(
        storedValues: {
          'mediaResume.book.basic-text': '{"trackIndex":"x","position":12}',
        },
      );

      await fixture.start();

      expect(fixture.active.trackIndex, const TrackIndex(0));
      expect(fixture.engine.loads.single.startAt, Duration.zero);
    });

    test('background saves the place', () async {
      final fixture = _Fixture(lifecycle: _Lifecycle.observed);
      await fixture.start();
      await fixture.advance(by: 42.seconds);

      await fixture.goToBackground();

      expect(fixture.storedPosition(), 42.seconds);
    });
  });

  group('Background playback and lock-screen controls', () {
    test('lock-screen pause', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.advance(by: 9.seconds);

      await fixture.press(command: const RemotePause());

      expect(fixture.active.status, ActiveStatus.paused);
      expect(fixture.storedPosition(), 9.seconds);
      expect(
        fixture.session.lastPlayback,
        SessionPlayback(status: ActiveStatus.paused, position: 9.seconds),
      );
    });

    test('headset toggle pauses', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.press(command: const RemoteToggle());

      expect(fixture.active.status, ActiveStatus.paused);
    });

    test('remote play resumes after a headset toggle', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.press(command: const RemoteToggle());

      await fixture.press(command: const RemotePlay());

      expect(fixture.active.status, ActiveStatus.playing);
    });

    test('remote seek and skip forward move the position', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.press(command: const RemoteSeek(position: _oneMinute));
      await fixture.press(command: const RemoteSkipForward());

      expect(fixture.active.position, 90.seconds);
    });

    test('remote skip backward moves the position back', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.press(command: const RemoteSeek(position: _oneMinute));
      await fixture.press(command: const RemoteSkipForward());

      await fixture.press(command: const RemoteSkipBackward());

      expect(fixture.active.position, 75.seconds);
    });

    test('remote next starts the next chapter', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.press(command: const RemoteNext());

      expect(fixture.active.trackIndex, const TrackIndex(1));
    });

    test('remote previous goes back a chapter', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.press(command: const RemoteNext());

      await fixture.press(command: const RemotePrevious());

      expect(fixture.active.trackIndex, const TrackIndex(0));
    });

    test('remote stop goes idle', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.press(command: const RemoteStop());

      expect(fixture.state, const PlayerIdle());
    });

    test('lock-screen metadata for a book', () async {
      final fixture = _Fixture();
      const cover = BundledCover(asset: AssetKey('covers/basic-text.png'));

      await fixture.startPlaylist(playlist: aBookPlaylist(cover: cover));

      expect(
        fixture.session.lastTrack,
        SessionTrack(
          id: chapterTrackId(index: const TrackIndex(0)),
          title: const TrackTitle('Chapter 1'),
          album: const PlaylistTitle('Basis Tekst'),
          cover: cover,
          length: KnownLength(duration: 490.seconds),
          kind: PlaylistKind.book,
          previous: Neighbour.unavailable,
          next: Neighbour.available,
        ),
      );
      expect(fixture.session.visibility, SessionVisibility.shown);
    });

    test('a speak has no chapter navigation', () async {
      final fixture = _Fixture();

      await fixture.startPlaylist(playlist: aSpeakPlaylist());

      expect(fixture.session.lastTrack.previous, Neighbour.unavailable);
      expect(fixture.session.lastTrack.next, Neighbour.unavailable);
      expect(fixture.session.lastTrack.length, const UnknownLength());
    });

    test('elapsed time is published at least every 5 s', () async {
      final fixture = _Fixture();
      await fixture.start();
      final before = fixture.session.playbacks.length;

      await fixture.advance(by: 11.seconds);

      expect(fixture.session.playbacks.length - before, 2);
      expect(fixture.session.lastPlayback.status, ActiveStatus.playing);
    });

    test('permission asked once', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.player.next();
      await flush();

      expect(fixture.promptCalls, const CallCount(1));
    });
  });
}

const PlaylistId _howAndWhy = PlaylistId('how-and-why');

const Duration _oneMinute = Duration(seconds: 60);

final StorageKey _basicTextPoint = PlaylistKind.book.pointKey(
  id: const PlaylistId('basic-text'),
);

enum _Lifecycle { unobserved, observed }

final class _Fixture {
  factory _Fixture({
    Map<String, String> storedValues = const {},
    EngineStart start = EngineStart.whenPlayed,
    MediaLength length = const UnknownLength(),
    LoadGate gate = LoadGate.open,
    _Lifecycle lifecycle = _Lifecycle.unobserved,
  }) {
    TestWidgetsFlutterBinding.ensureInitialized();
    final harness = playerHarness(storedValues: storedValues, start: start);
    harness.engine
      ..reportedLength = length
      ..gate = gate;
    switch (lifecycle) {
      case _Lifecycle.unobserved:
        break;
      case _Lifecycle.observed:
        harness.container.read(playerLifecycleProvider);
    }
    return _Fixture._(harness: harness);
  }

  factory _Fixture.resumingAt({
    TrackIndex index = const TrackIndex(4),
    Duration position = const Duration(seconds: 120),
    EngineStart start = EngineStart.whenPlayed,
  }) => _Fixture(
    storedValues: aStoredResumePoint(
      point: aResumePoint(trackIndex: index, position: position),
    ),
    start: start,
  );

  const _Fixture._({required PlayerHarness harness}) : _harness = harness;

  final PlayerHarness _harness;

  MediaPlayer get player => _harness.player;

  PlayerState get state => _harness.state;

  PlayerActive get active => _harness.active;

  AudioEngineMimic get engine => _harness.engine;

  MediaSessionMimic get session => _harness.session;

  KeyValueStoreMimic get storage => _harness.storage;

  CallCount get promptCalls => _harness.container.notifications.promptCalls;

  ResumeState stored({
    PlaylistKind kind = PlaylistKind.book,
    PlaylistId id = const PlaylistId('basic-text'),
  }) => _harness.stored(kind: kind, id: id);

  ResumeIndex index({PlaylistKind kind = PlaylistKind.book}) =>
      _harness.index(kind: kind);

  Duration storedPosition({
    PlaylistKind kind = PlaylistKind.book,
    PlaylistId id = const PlaylistId('basic-text'),
  }) => _harness.storedPosition(kind: kind, id: id);

  Future<void> start({StartRequest request = const ContinueListening()}) =>
      _harness.start(request: request);

  Future<void> startPlaylist({required MediaPlaylist playlist}) =>
      _harness.start(playlist: playlist);

  Future<void> beginStart() async {
    unawaited(
      _harness.player.play(
        playlist: aBookPlaylist(),
        request: const ContinueListening(),
      ),
    );
    await flush();
  }

  Future<void> advance({required Duration by}) => _harness.advance(by);

  Future<void> stopAfter({required Duration elapsed}) async {
    await advance(by: elapsed);
    await player.stop();
    await flush();
  }

  Future<void> runEngine() async {
    engine.run();
    await flush();
  }

  Future<void> openLoads() async {
    engine.openLoads();
    await flush();
  }

  Future<void> finishTrack() async {
    engine.finish();
    await flush();
  }

  Future<void> failEngine({required EngineFailureDetail detail}) async {
    engine.fail(detail: detail);
    await flush();
  }

  Future<void> emit({required EngineEvent event}) async {
    engine.emit(event: event);
    await flush();
  }

  Future<void> press({required RemoteCommand command}) async {
    session.press(command: command);
    await flush();
  }

  Future<void> goToBackground() async {
    final binding = TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(() {
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    await flush();
  }
}
