@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/framed.dart';

void main() {
  setUpAll(loadNaFonts);

  group('NaScrubber', () {
    testWidgets('shows the position', (tester) async {
      final fixture = await _Fixture.openScrubber(tester: tester);

      expect(fixture.textOf(key: _scrubberPosition), '0:30');
    });

    testWidgets('shows the length', (tester) async {
      final fixture = await _Fixture.openScrubber(tester: tester);

      expect(fixture.textOf(key: _scrubberLength), '5:00');
    });

    testWidgets('looks right and is accessible', (tester) async {
      await _Fixture.openScrubber(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'scrubber');
      await expectAccessible(tester);
    });

    testWidgets('a drag previews without committing', (tester) async {
      final fixture = await _Fixture.openScrubber(tester: tester);

      await fixture.holdDrag(
        from: const NaFraction(0.2),
        through: const NaFraction(0.4),
        to: const NaFraction(0.5),
      );

      expect(fixture.textOf(key: _scrubberPosition), '2:30');
      expect(fixture.results, isEmpty);
    });

    testWidgets('a drag commits once on release', (tester) async {
      final fixture = await _Fixture.openScrubber(tester: tester);
      final gesture = await fixture.holdDrag(
        from: const NaFraction(0.2),
        through: const NaFraction(0.4),
        to: const NaFraction(0.5),
      );

      await gesture.up();
      await tester.pump();

      expect(fixture.results, [const Duration(seconds: 150)]);
    });

    testWidgets('the increase action steps forward 30 seconds', (
      tester,
    ) async {
      final fixture = await _Fixture.openScrubber(tester: tester);

      fixture.increase();

      expect(fixture.results, [const Duration(seconds: 60)]);
    });

    testWidgets('the decrease action steps back 15 seconds', (tester) async {
      final fixture = await _Fixture.openScrubber(tester: tester);

      fixture.decrease();

      expect(fixture.results, [const Duration(seconds: 15)]);
    });

    testWidgets('steps stop at the end', (tester) async {
      final fixture = await _Fixture.openScrubber(
        tester: tester,
        position: const Duration(seconds: 290),
      );

      fixture.increase();

      expect(fixture.results, [const Duration(seconds: 300)]);
    });

    testWidgets('steps stop at the start', (tester) async {
      final fixture = await _Fixture.openScrubber(
        tester: tester,
        position: const Duration(seconds: 5),
      );

      fixture.decrease();

      expect(fixture.results, [Duration.zero]);
    });
  });

  group('NaScrubber with an unknown length', () {
    testWidgets('shows no length', (tester) async {
      final fixture = await _Fixture.openScrubber(
        tester: tester,
        length: const UnknownLength(),
      );

      expect(fixture.textOf(key: _scrubberLength), '--:--');
    });

    testWidgets('disables the slider', (tester) async {
      final fixture = await _Fixture.openScrubber(
        tester: tester,
        length: const UnknownLength(),
      );

      await tester.tap(find.byKey(_scrubberTrack));
      await tester.pump();

      expect(fixture.results, isEmpty);
    });

    testWidgets('announces the unknown duration', (tester) async {
      await _Fixture.openScrubber(
        tester: tester,
        length: const UnknownLength(),
      );

      expect(find.bySemanticsLabel('Unknown duration'), findsOneWidget);
    });

    testWidgets('looks right', (tester) async {
      await _Fixture.openScrubber(
        tester: tester,
        length: const UnknownLength(),
      );

      await expectGolden(finder: goldenTarget, name: 'scrubber_unknown');
    });
  });

  group('progress bars', () {
    testWidgets('are announced', (tester) async {
      await _Fixture.openProgressBars(tester: tester);

      expect(find.bySemanticsLabel(RegExp('.*')), findsWidgets);
    });

    testWidgets('show their fraction', (tester) async {
      await _Fixture.openProgressBars(tester: tester);

      expect(
        tester.getSemantics(find.byType(NaProgressBar).first).value,
        '25 %',
      );
    });

    testWidgets('clamp their fraction', (tester) async {
      await _Fixture.openProgressBars(tester: tester);

      expect(
        tester.getSemantics(find.byType(NaProgressBar).last).value,
        '100 %',
      );
    });

    testWidgets('look right', (tester) async {
      await _Fixture.openProgressBars(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'progress_bars');
    });
  });

  group('media buttons', () {
    testWidgets('tap only when enabled', (tester) async {
      final fixture = await _Fixture.openMediaButtons(tester: tester);

      await tester.tap(find.byKey(_MediaButton.play.key));
      await tester.tap(find.byKey(_MediaButton.previous.key));

      expect(fixture.results, [_MediaButton.play]);
    });

    testWidgets('look right', (tester) async {
      await _Fixture.openMediaButtons(tester: tester);

      await tester.pump(const Duration(milliseconds: 450));

      await expectGolden(finder: goldenTarget, name: 'media_buttons');
    });

    testWidgets('the spinner is announced', (tester) async {
      await _Fixture.openMediaButtons(tester: tester);

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    });
  });

  group('Google Cast glyphs', () {
    testWidgets('tap', (tester) async {
      final fixture = await _Fixture.openGoogleCastGlyphs(tester: tester);

      await fixture.tapEveryGlyph();

      expect(fixture.results, NaGoogleCastGlyph.values);
    });

    testWidgets('are labelled', (tester) async {
      await _Fixture.openGoogleCastGlyphs(tester: tester);

      expect(find.bySemanticsLabel('connected'), findsOneWidget);
    });

    testWidgets('are NA blue', (tester) async {
      await _Fixture.openGoogleCastGlyphs(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'google_cast_glyphs');
    });

    test('a painter does not repaint the same frame', () {
      final painter = GoogleCastPainter(
        color: NaColors.light.primary,
        frame: GoogleCastFrame.idle,
      );

      expect(painter.shouldRepaint(painter), isFalse);
    });

    test('a painter repaints a new frame', () {
      final painter = GoogleCastPainter(
        color: NaColors.light.primary,
        frame: GoogleCastFrame.idle,
      );

      expect(
        painter.shouldRepaint(
          GoogleCastPainter(
            color: NaColors.light.primary,
            frame: GoogleCastFrame.connected,
          ),
        ),
        isTrue,
      );
    });
  });

  group('the connecting glyph', () {
    testWidgets('draws one, two and three bars', (tester) async {
      await _Fixture.openConnectingPhases(tester: tester);

      await expectGolden(
        finder: goldenTarget,
        name: 'google_cast_connecting_phases',
      );
    });

    testWidgets('steps through one, two and three bars', (tester) async {
      final fixture = await _Fixture.openConnectingIcon(tester: tester);

      final seen = await fixture.watchOneCycle();

      expect(seen, [
        for (final phase in NaGoogleCastPhase.values)
          GoogleCastFrame.connecting(phase: phase),
      ]);
    });

    testWidgets('starts over after three bars', (tester) async {
      final fixture = await _Fixture.openConnectingIcon(tester: tester);

      await fixture.watchOneCycle();

      expect(
        fixture.shownFrame,
        GoogleCastFrame.connecting(phase: NaGoogleCastPhase.oneBar),
      );
    });
  });
}

const Key _scrubberPosition = Key('na-scrubber-position');

const Key _scrubberLength = Key('na-scrubber-length');

const Key _scrubberTrack = Key('na-scrubber-track');

enum _MediaButton {
  play(key: Key('enabled')),
  previous(key: Key('disabled'))
  ;

  const _MediaButton({required this.key});

  final Key key;
}

final class _Fixture<R> {
  const _Fixture._({required WidgetTester tester, required List<R> results})
    : _tester = tester,
      _results = results;

  final WidgetTester _tester;
  final List<R> _results;

  static Future<_Fixture<Duration>> openScrubber({
    required WidgetTester tester,
    Duration position = const Duration(seconds: 30),
    MediaLength length = const KnownLength(duration: Duration(seconds: 300)),
  }) async {
    final commits = <Duration>[];
    await pumpFramed(
      tester,
      NaScrubber(
        position: position,
        length: length,
        label: _scrubberLabel,
        unknownLength: const NaLabel('Unknown duration'),
        timeText: _timeText,
        onCommit: commits.add,
      ),
    );
    return _Fixture._(tester: tester, results: commits);
  }

  static Future<_Fixture<NaFraction>> openProgressBars({
    required WidgetTester tester,
  }) async {
    await pumpFramed(
      tester,
      const Column(
        children: [
          NaProgressBar(fraction: NaFraction(0.25)),
          SizedBox(height: 8),
          NaProgressBar(fraction: NaFraction(1.5)),
        ],
      ),
    );
    return _Fixture._(tester: tester, results: []);
  }

  static Future<_Fixture<_MediaButton>> openMediaButtons({
    required WidgetTester tester,
  }) async {
    final taps = <_MediaButton>[];
    await pumpFramed(
      tester,
      Row(
        children: [
          NaMediaButton(
            key: _MediaButton.play.key,
            icon: NaIcons.playFilled,
            label: const NaLabel('Play'),
            size: NaMediaButtonSize.large,
            availability: NaAvailability.enabled,
            onPressed: () => taps.add(_MediaButton.play),
          ),
          NaMediaButton(
            key: _MediaButton.previous.key,
            icon: NaIcons.skipBack,
            label: const NaLabel('Previous chapter'),
            size: NaMediaButtonSize.regular,
            availability: NaAvailability.disabled,
            onPressed: () => taps.add(_MediaButton.previous),
          ),
          const NaSpinner(label: NaLabel('Loading'), size: 36),
        ],
      ),
    );
    return _Fixture._(tester: tester, results: taps);
  }

  static Future<_Fixture<NaGoogleCastGlyph>> openGoogleCastGlyphs({
    required WidgetTester tester,
  }) async {
    final taps = <NaGoogleCastGlyph>[];
    await pumpFramed(
      tester,
      Row(
        children: [
          for (final glyph in NaGoogleCastGlyph.values)
            NaGoogleCastButton(
              key: _glyphKey(glyph: glyph),
              glyph: glyph,
              label: NaLabel(glyph.name),
              onPressed: () => taps.add(glyph),
            ),
        ],
      ),
    );
    return _Fixture._(tester: tester, results: taps);
  }

  static Future<_Fixture<GoogleCastFrame>> openConnectingPhases({
    required WidgetTester tester,
  }) async {
    await pumpFramed(
      tester,
      Row(
        children: [
          for (final phase in NaGoogleCastPhase.values)
            Padding(
              padding: const EdgeInsets.all(8),
              child: SizedBox.square(
                dimension: 28,
                child: CustomPaint(
                  painter: GoogleCastPainter(
                    color: NaColors.light.primary,
                    frame: GoogleCastFrame.connecting(phase: phase),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return _Fixture._(tester: tester, results: []);
  }

  static Future<_Fixture<GoogleCastFrame>> openConnectingIcon({
    required WidgetTester tester,
  }) async {
    await pumpFramed(
      tester,
      const NaGoogleCastIcon(glyph: NaGoogleCastGlyph.connecting, size: 28),
    );
    return _Fixture._(tester: tester, results: []);
  }

  static const NaLabel _scrubberLabel = NaLabel('Playback position');

  static NaLabel _timeText(Duration time) => NaLabel(
    '${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, '0')}',
  );

  static Key _glyphKey({required NaGoogleCastGlyph glyph}) =>
      Key('google-cast-${glyph.name}');

  List<R> get results => _results;

  String textOf({required Key key}) =>
      _tester.widget<Text>(find.byKey(key)).data ?? '';

  GoogleCastFrame get shownFrame => switch (_tester
      .widget<CustomPaint>(
        find.descendant(
          of: find.byType(NaGoogleCastIcon),
          matching: find.byType(CustomPaint),
        ),
      )
      .painter) {
    final GoogleCastPainter painter => painter.frame,
    CustomPainter() || null => throw StateError('no Google Cast glyph'),
  };

  Future<TestGesture> holdDrag({
    required NaFraction from,
    required NaFraction through,
    required NaFraction to,
  }) async {
    final gesture = await _tester.startGesture(_trackAt(fraction: from));
    await gesture.moveTo(_trackAt(fraction: through));
    await gesture.moveTo(_trackAt(fraction: to));
    await _tester.pump();
    return gesture;
  }

  void increase() =>
      _tester.semantics.increase(find.semantics.byLabel(_scrubberLabel.value));

  void decrease() =>
      _tester.semantics.decrease(find.semantics.byLabel(_scrubberLabel.value));

  Future<void> tapEveryGlyph() async {
    for (final glyph in NaGoogleCastGlyph.values) {
      await _tester.tap(find.byKey(_glyphKey(glyph: glyph)));
    }
  }

  Future<List<GoogleCastFrame>> watchOneCycle() async {
    final seen = <GoogleCastFrame>[];
    for (final _ in NaGoogleCastPhase.values) {
      seen.add(shownFrame);
      await _tester.pump(NaGoogleCastIcon.frame);
    }
    return seen;
  }

  Offset _trackAt({required NaFraction fraction}) {
    final track = _tester.getRect(find.byKey(_scrubberTrack));
    return Offset(
      track.left + 8 + (track.width - 16) * fraction.value,
      track.center.dy,
    );
  }
}
