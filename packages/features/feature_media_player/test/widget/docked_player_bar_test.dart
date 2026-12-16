@Tags(['widget'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadNaFonts);

  group('a loading book', () {
    testWidgets('shows the spinner and chapter buttons', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        start: EngineStart.onCue,
      );

      await fixture.startBook();

      expect(find.byKey(const Key('player-spinner')), findsOneWidget);
      expect(fixture.textOf(key: _track), 'Chapter 1');
      expect(fixture.textOf(key: _playlist), 'Basis Tekst');
      expect(
        fixture.availabilityOf(key: _previous),
        NaAvailability.disabled,
      );
      expect(fixture.availabilityOf(key: _next), NaAvailability.enabled);
      expect(fixture.textOf(key: _length), '8:10');
      await expectGolden(finder: goldenTarget, name: 'docked_book_loading');
    });
  });

  group('a playing book', () {
    testWidgets('offers pause', (tester) async {
      final fixture = await _Fixture.open(tester: tester, length: _fiveMinutes);

      await fixture.startBook();
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Pause'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'docked_book_playing');
      await expectAccessible(tester);
    });

    testWidgets('forward skips ahead', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.tapControl(key: const Key('player-forward'));

      expect(fixture.textOf(key: _position), '0:30');
    });

    testWidgets('rewind skips back', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);
      await fixture.tapControl(key: const Key('player-forward'));

      await fixture.tapControl(key: const Key('player-rewind'));

      expect(fixture.textOf(key: _position), '0:15');
    });

    testWidgets('play pauses', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.tapControl(key: const Key('player-play'));

      expect(fixture.active.status, ActiveStatus.paused);
      expect(find.bySemanticsLabel('Play'), findsOneWidget);
    });

    testWidgets('next shows the next chapter', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.tapControl(key: _next);

      expect(fixture.textOf(key: _track), 'Chapter 2');
    });

    testWidgets('previous shows the previous chapter', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);
      await fixture.tapControl(key: _next);

      await fixture.tapControl(key: _previous);

      expect(fixture.textOf(key: _track), 'Chapter 1');
    });

    testWidgets('close stops the player', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.tapControl(key: const Key('player-close'));

      expect(fixture.state, const PlayerIdle());
    });
  });

  group('a speak', () {
    testWidgets('hides chapter buttons', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        language: Language.danish,
      );
      await fixture.startPlaylist(playlist: aSpeakPlaylist());

      await tester.runAsync(fixture.player.pause);
      await tester.pumpAndSettle();

      expect(find.byKey(_previous), findsNothing);
      expect(find.byKey(_next), findsNothing);
      expect(fixture.textOf(key: _length), '--:--');
      expect(find.bySemanticsLabel('Ukendt varighed'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'docked_speak_paused');
      await expectAccessible(tester);
    });

    testWidgets('shows the engine length', (tester) async {
      final fixture = await _Fixture.open(tester: tester, length: _tenMinutes);

      await fixture.startPlaylist(playlist: aSpeakPlaylist());
      await tester.pumpAndSettle();

      expect(fixture.textOf(key: _length), '10:00');
    });

    testWidgets('can be scrubbed once its length is known', (tester) async {
      final fixture = await _Fixture.open(tester: tester, length: _tenMinutes);
      await fixture.startPlaylist(playlist: aSpeakPlaylist());
      await tester.pumpAndSettle();

      await fixture.drag(
        from: const NaFraction(0),
        through: const [NaFraction(0.5)],
        release: _Release.released,
      );

      expect(fixture.engine.seeks, [300.seconds]);
      expect(fixture.textOf(key: _position), '5:00');
    });
  });

  group('scrubbing', () {
    testWidgets('dragging previews the position without seeking', (
      tester,
    ) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.drag(
        from: const NaFraction(0.1),
        through: const [NaFraction(0.4), NaFraction(2 / 3)],
        release: _Release.held,
      );

      expect(fixture.textOf(key: _position), '3:20');
      expect(fixture.engine.seeks, isEmpty);
    });

    testWidgets('releasing the drag commits the seek', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.drag(
        from: const NaFraction(0.1),
        through: const [NaFraction(0.4), NaFraction(2 / 3)],
        release: _Release.released,
      );

      expect(fixture.engine.seeks, [200.seconds]);
      expect(fixture.textOf(key: _position), '3:20');
    });

    testWidgets('tapping the track seeks there', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);

      await fixture.tapControl(key: const Key('na-scrubber-track'));

      expect(fixture.engine.seeks.single, 150.seconds);
    });

    testWidgets('the slider actions skip', (tester) async {
      final fixture = await _Fixture.openPlayingBook(tester: tester);
      await fixture.tapControl(key: const Key('na-scrubber-track'));

      await fixture.nudge(step: _Step.increase);
      await fixture.nudge(step: _Step.decrease);

      expect(fixture.engine.seeks, [150.seconds, 180.seconds, 165.seconds]);
    });
  });

  group('progress line', () {
    testWidgets('shows the bar and the label', (tester) async {
      await _Fixture.openProgressLines(tester: tester);

      expect(find.text('Continue from 1:05 · 8:55 left'), findsOneWidget);
      expect(find.byType(NaProgressBar), findsOneWidget);
    });
  });
}

const Key _track = Key('docked-player-track');
const Key _playlist = Key('docked-player-playlist');
const Key _previous = Key('player-previous');
const Key _next = Key('player-next');
const Key _length = Key('na-scrubber-length');
const Key _position = Key('na-scrubber-position');

final MediaLength _fiveMinutes = KnownLength(duration: 300.seconds);
final MediaLength _tenMinutes = KnownLength(duration: 600.seconds);

enum _Release { held, released }

enum _Step { increase, decrease }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required PlayerHarness harness,
  }) : _tester = tester,
       _harness = harness;

  final WidgetTester _tester;
  final PlayerHarness _harness;

  static Future<_Fixture> open({
    required WidgetTester tester,
    Language language = Language.english,
    EngineStart start = EngineStart.whenPlayed,
    MediaLength length = const UnknownLength(),
  }) async {
    final harness = playerHarness(start: start);
    harness.engine.reportedLength = length;
    await pumpFeature(
      tester: tester,
      harness: harness.container,
      language: language,
      child: goldenFrame(
        child: const SizedBox(
          height: DockedPlayerBar.height,
          child: DockedPlayerBar(),
        ),
      ),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  static Future<_Fixture> openPlayingBook({
    required WidgetTester tester,
  }) async {
    final fixture = await open(tester: tester, length: _fiveMinutes);
    await fixture.startBook();
    await tester.pumpAndSettle();
    return fixture;
  }

  static Future<_Fixture> openProgressLines({
    required WidgetTester tester,
  }) async {
    final harness = playerHarness();
    await pumpFeature(
      tester: tester,
      harness: harness.container,
      child: goldenFrame(
        child: const Column(
          children: [
            ProgressLine(
              progress: VisibleProgress(
                fraction: NaFraction(0.25),
                label: NaLabel('Continue from 1:05 · 8:55 left'),
              ),
            ),
            ProgressLine(progress: HiddenProgress()),
          ],
        ),
      ),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  MediaPlayer get player => _harness.player;

  PlayerState get state => _harness.state;

  PlayerActive get active => _harness.active;

  AudioEngineMimic get engine => _harness.engine;

  String textOf({required Key key}) =>
      _tester.widget<Text>(find.byKey(key)).data ?? '';

  NaAvailability availabilityOf({required Key key}) =>
      _tester.widget<NaMediaButton>(find.byKey(key)).availability;

  Future<void> startBook() => startPlaylist(playlist: aBookPlaylist());

  Future<void> startPlaylist({required MediaPlaylist playlist}) async {
    await _tester.runAsync(
      () => _harness.player.play(
        playlist: playlist,
        request: const ContinueListening(),
      ),
    );
    await _tester.pump();
  }

  Future<void> tapControl({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _settle();
  }

  Future<void> drag({
    required NaFraction from,
    required List<NaFraction> through,
    required _Release release,
  }) async {
    final track = _tester.getRect(find.byKey(const Key('na-scrubber-track')));
    Offset at(NaFraction fraction) => Offset(
      track.left + 8 + (track.width - 16) * fraction.value,
      track.center.dy,
    );
    final gesture = await _tester.startGesture(at(from));
    for (final fraction in through) {
      await gesture.moveTo(at(fraction));
    }
    switch (release) {
      case _Release.held:
        await _tester.pump();
        addTearDown(gesture.up);
      case _Release.released:
        await gesture.up();
        await _settle();
    }
  }

  Future<void> nudge({required _Step step}) async {
    final handle = _tester.ensureSemantics();
    final slider = find.semantics.byLabel('Playback position');
    switch (step) {
      case _Step.increase:
        _tester.semantics.increase(slider);
      case _Step.decrease:
        _tester.semantics.decrease(slider);
    }
    await _settle();
    handle.dispose();
  }

  Future<void> _settle() async {
    await _tester.runAsync(flush);
    await _tester.pump();
  }
}
