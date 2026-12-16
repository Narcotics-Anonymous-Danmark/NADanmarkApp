@Tags(['acceptance'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/media.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Playlist model', () {
    testWidgets('Duration label parsing', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        start: EngineStart.onCue,
      );

      await fixture.playChapter(index: const TrackIndex(0));

      expect(fixture.docked(key: _length), '8:10');
      expect(
        fixture.active.length,
        const KnownLength(duration: Duration(seconds: 490)),
      );
    });
  });

  group('Requirement: Single global player and status', () {
    testWidgets('Idle at start', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.player, const PlayerIdle());
      expect(_dockedPlayer, findsNothing);
    });

    testWidgets('Docked player follows playback across pages', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playChapter(index: const TrackIndex(1));

      await fixture.openSettings();

      expect(find.byKey(const Key('settings-language')), findsOneWidget);
      expect(
        fixture.docked(key: const Key('docked-player-track')),
        '02. Forord til Foerste Udgave',
      );
      expect(fixture.playback, EnginePlayback.playing);
    });
  });

  group('Requirement: Track start and status transitions', () {
    testWidgets('Loading then playing', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        start: EngineStart.onCue,
        storedValues: savedAt(position: const Duration(seconds: 120)),
      );

      await fixture.playChapter(index: const TrackIndex(4));

      expect(fixture.active.status, ActiveStatus.loading);
      expect(find.byKey(_spinner), findsOneWidget);
      expect(fixture.loads.single.startAt, const Duration(seconds: 120));

      await fixture.runEngine();

      expect(fixture.active.status, ActiveStatus.playing);
      expect(find.byKey(_spinner), findsNothing);
    });

    testWidgets('Engine length replaces the label', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        length: const KnownLength(duration: Duration(seconds: 491)),
      );

      await fixture.playChapter(index: const TrackIndex(0));

      expect(
        fixture.active.length,
        const KnownLength(duration: Duration(seconds: 491)),
      );
      expect(fixture.docked(key: _length), '8:11');
    });
  });

  group('Requirement: Resume points', () {
    testWidgets('Periodic save cadence', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playChapter(index: const TrackIndex(0));

      await fixture.advanceTime(by: const Duration(seconds: 12));

      expect(
        fixture.writes.where(
          (written) => written == PlaylistKind.book.pointKey(id: basicText),
        ),
        hasLength(3),
      );
      expect(fixture.savedPosition, const Duration(seconds: 10));
    });

    testWidgets('Index mirrors the point', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playSpeak();

      await fixture.advanceTime(by: const Duration(seconds: 6));

      expect(
        fixture.indexOf(kind: PlaylistKind.speak).stateOf(id: aSpeakUrl),
        fixture.pointOf(kind: PlaylistKind.speak, id: aSpeakUrl),
      );
      expect(
        fixture.pointOf(kind: PlaylistKind.speak, id: aSpeakUrl),
        isA<ResumeAt>(),
      );
    });

    testWidgets('Clearing removes both', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        path: const RoutePath('/how-and-why'),
        storedValues: aStoredResumePoint(
          id: howAndWhy,
          point: aResumePoint(trackIndex: const TrackIndex(1)),
        ),
      );
      await fixture.playChapter(
        index: TrackIndex(
          bundledBook(AudiobookId.howAndWhy).chapters.length - 1,
        ),
      );

      await fixture.finishEngine();

      expect(fixture.player, const PlayerIdle());
      expect(fixture.pointOf(id: howAndWhy), const NotStarted());
      expect(fixture.indexOf().points.containsKey(howAndWhy), isFalse);
    });

    testWidgets('Malformed point is ignored', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: const {
          'mediaResume.book.basic-text': '{"trackIndex":"x","position":12}',
        },
      );
      expect(find.byKey(const Key('book-continue-header')), findsNothing);

      await fixture.continueBasicText();

      expect(fixture.active.trackIndex, const TrackIndex(0));
      expect(fixture.loads.single.startAt, Duration.zero);
    });

    testWidgets('Background saves the place', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playChapter(index: const TrackIndex(0));
      await fixture.advanceTime(by: const Duration(seconds: 42));

      await fixture.sendToBackground();

      expect(fixture.savedPosition, const Duration(seconds: 42));
    });
  });

  group('Requirement: Docked player UI', () {
    testWidgets('Book shows chapter buttons', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.playChapter(index: const TrackIndex(0));

      expect(find.byKey(_previous), findsOneWidget);
      expect(find.byKey(_next), findsOneWidget);
      expect(
        fixture.button(key: _previous).availability,
        NaAvailability.disabled,
      );
      expect(
        fixture.button(key: _previous).label,
        const NaLabel('Previous chapter'),
      );
    });

    testWidgets('Speak hides chapter buttons', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.playSpeak();

      expect(_dockedPlayer, findsOneWidget);
      expect(find.byKey(_previous), findsNothing);
      expect(find.byKey(_next), findsNothing);
    });

    testWidgets('Drag preview then commit', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        length: const KnownLength(duration: Duration(seconds: 300)),
      );
      await fixture.playChapter(index: const TrackIndex(0));

      final gesture = await fixture.dragScrubber(
        through: const [NaFraction(0.2), NaFraction(0.5), NaFraction(2 / 3)],
      );

      expect(fixture.docked(key: const Key('na-scrubber-position')), '3:20');
      expect(fixture.seeks, isEmpty);

      await fixture.lift(gesture: gesture);

      expect(fixture.seeks, [const Duration(seconds: 200)]);
    });

    testWidgets('Unknown length', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        start: EngineStart.onCue,
      );

      await fixture.playSpeak();

      expect(fixture.docked(key: _length), '--:--');
      expect(
        fixture.scrubberSemantics,
        isNot(matchesSemantics(hasIncreaseAction: true)),
      );
    });
  });

  group('Requirement: Background playback and lock-screen controls', () {
    testWidgets('Lock-screen pause', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playChapter(index: const TrackIndex(0));
      await fixture.advanceTime(by: const Duration(seconds: 9));

      await fixture.press(command: const RemotePause());

      expect(fixture.active.status, ActiveStatus.paused);
      expect(fixture.savedPosition, const Duration(seconds: 9));
      expect(
        fixture.button(key: const Key('player-play')).label,
        const NaLabel('Play'),
      );
    });

    testWidgets('Headset toggle', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playChapter(index: const TrackIndex(0));

      await fixture.press(command: const RemoteToggle());

      expect(fixture.active.status, ActiveStatus.paused);
    });

    testWidgets('Lock-screen metadata for a book', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.playChapter(index: const TrackIndex(0));

      final track = fixture.lockScreenTrack;
      expect(
        track.title,
        const TrackTitle('01. Vores Symbol + Forord Til Sjette Udgave'),
      );
      expect(track.album, const PlaylistTitle('Basis Tekst'));
      expect(
        track.cover,
        const BundledCover(
          asset: AssetKey(
            'packages/feature_audiobooks/assets/covers/basic-text.png',
          ),
        ),
      );
      expect(track.previous, Neighbour.unavailable);
      expect(track.next, Neighbour.available);
    });

    testWidgets('Permission asked once', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.playChapter(index: const TrackIndex(0));
      await fixture.playChapter(index: const TrackIndex(1));

      expect(fixture.promptCalls, const CallCount(1));
    });
  });
}

const Key _length = Key('na-scrubber-length');
const Key _spinner = Key('player-spinner');
const Key _previous = Key('player-previous');
const Key _next = Key('player-next');

final Finder _dockedPlayer = find.byKey(const Key('docked-player'));

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    RoutePath path = const RoutePath('/basic-text'),
    Map<String, String> storedValues = const {},
    EngineStart start = EngineStart.whenPlayed,
    MediaLength length = const UnknownLength(),
  }) async {
    final container = realJftContainer(
      storedValues: {...inEnglish, ...storedValues},
    );
    container.engine
      ..start = start
      ..reportedLength = length;
    final app = await pumpApp(
      tester: tester,
      initialLocation: path.value,
      container: container,
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  PlayerState get player => playerOf(_app);

  PlayerActive get active => activeOf(_app);

  EnginePlayback get playback => _app.engine.playback;

  List<EngineLoad> get loads => _app.engine.loads;

  List<Duration> get seeks => _app.engine.seeks;

  List<StorageKey> get writes => _app.storage.writes;

  Duration get savedPosition => storedPosition(_app);

  CallCount get promptCalls => _app.notifications.promptCalls;

  SessionTrack get lockScreenTrack => _app.session.lastTrack;

  SemanticsNode get scrubberSemantics =>
      _tester.getSemantics(find.byKey(const Key('na-scrubber-track')));

  ResumeIndex indexOf({PlaylistKind kind = PlaylistKind.book}) =>
      storedIndex(_app, kind: kind);

  ResumeState pointOf({
    PlaylistKind kind = PlaylistKind.book,
    PlaylistId id = basicText,
  }) => storedPoint(_app, kind: kind, id: id);

  String docked({required Key key}) => dockedText(_tester, key);

  NaMediaButton button({required Key key}) =>
      _tester.widget<NaMediaButton>(find.byKey(key));

  Future<void> playChapter({required TrackIndex index}) =>
      tapChapter(_tester, index);

  Future<void> advanceTime({required Duration by}) =>
      advance(_app, _tester, by);

  Future<void> playSpeak() => startSpeak(_tester, _app);

  Future<void> openSettings() async {
    await openMenu(_tester);
    await _tester.tap(find.byKey(const Key('menu-settings')));
    await settle(_tester);
  }

  Future<void> runEngine() async {
    _app.engine.run();
    await drain(_tester);
  }

  Future<void> finishEngine() async {
    _app.engine.finish();
    await drain(_tester);
  }

  Future<void> press({required RemoteCommand command}) async {
    _app.session.press(command: command);
    await drain(_tester);
  }

  Future<void> continueBasicText() async {
    await _tester.runAsync(
      () => _app.container
          .read(mediaPlayerProvider.notifier)
          .play(
            playlist: bundledBook(
              AudiobookId.basicText,
            ).playlist(cover: const NoCover()),
            request: const ContinueListening(),
          ),
    );
    await drain(_tester);
  }

  Future<void> sendToBackground() async {
    _tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(
      () => _tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    await drain(_tester);
  }

  Future<TestGesture> dragScrubber({required List<NaFraction> through}) async {
    final track = _tester.getRect(find.byKey(const Key('na-scrubber-track')));
    final points = through.map(
      (fraction) => Offset(
        track.left + 8 + (track.width - 16) * fraction.value,
        track.center.dy,
      ),
    );
    final gesture = await _tester.startGesture(points.first);
    for (final point in points.skip(1)) {
      await gesture.moveTo(point);
    }
    await _tester.pump();
    return gesture;
  }

  Future<void> lift({required TestGesture gesture}) async {
    await gesture.up();
    await drain(_tester);
  }
}
