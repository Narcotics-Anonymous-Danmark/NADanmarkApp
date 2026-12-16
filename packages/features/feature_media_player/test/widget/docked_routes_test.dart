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

  group('without routes', () {
    testWidgets('no route buttons without receivers or AirPlay', (
      tester,
    ) async {
      await _Fixture.open(tester: tester);

      expect(_googleCastButton, findsNothing);
      expect(_airPlayButton, findsNothing);
    });
  });

  group('Google Cast', () {
    testWidgets('receivers found shows the muted Google Cast button', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.castSession(session: const GoogleCastReceiversFound());

      expect(fixture.googleCast.glyph, NaGoogleCastGlyph.disconnected);
      expect(fixture.googleCast.label, const NaLabel('Play with Google Cast'));
      await expectGolden(
        finder: goldenTarget,
        name: 'docked_google_cast_found',
      );
      await expectAccessible(tester);
    });

    testWidgets('tapping the found button opens the chooser', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.castSession(session: const GoogleCastReceiversFound());

      await tester.tap(_googleCastButton);

      expect(fixture.googleCastChooses, const CallCount(1));
    });

    testWidgets('connecting shows the connecting glyph and line', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.castSession(session: const GoogleCastConnecting());

      expect(fixture.googleCast.glyph, NaGoogleCastGlyph.connecting);
      expect(
        fixture.googleCast.label,
        const NaLabel('Connecting to Google Cast…'),
      );
      expect(fixture.playlistLine, 'Connecting to Google Cast…');
    });

    testWidgets('tapping while connecting opens the chooser', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.castSession(session: const GoogleCastConnecting());

      await tester.tap(_googleCastButton);

      expect(fixture.googleCastChooses, const CallCount(1));
    });

    testWidgets('connecting animates the glyph', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.castSession(session: const GoogleCastConnecting());

      await expectGolden(
        finder: find.byType(NaGoogleCastIcon),
        name: 'google_cast_connecting_1',
      );
      await tester.pump(NaGoogleCastIcon.frame);
      await expectGolden(
        finder: find.byType(NaGoogleCastIcon),
        name: 'google_cast_connecting_2',
      );
      await tester.pump(NaGoogleCastIcon.frame);
      await expectGolden(
        finder: find.byType(NaGoogleCastIcon),
        name: 'google_cast_connecting_3',
      );
      await tester.pump(NaGoogleCastIcon.frame);
    });

    testWidgets('connected highlights the button and names the receiver', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.castSession(
        session: const GoogleCastConnected(
          receiver: NamedReceiver(name: GoogleCastDeviceName('Living room')),
        ),
      );
      await fixture.settle();

      expect(fixture.googleCast.glyph, NaGoogleCastGlyph.connected);
      expect(
        fixture.googleCast.label,
        const NaLabel('Casting — tap for options'),
      );
      expect(fixture.playlistLine, 'Playing on Living room');
      await expectGolden(
        finder: goldenTarget,
        name: 'docked_google_cast_connected',
      );
      await expectAccessible(tester);
    });

    testWidgets('an unnamed receiver reads as Google Cast in Danish', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        language: Language.danish,
      );

      await fixture.castSession(
        session: const GoogleCastConnected(receiver: UnnamedReceiver()),
      );

      expect(fixture.playlistLine, 'Afspiller på Google Cast');
    });
  });

  group('AirPlay', () {
    testWidgets('the button shows the local output', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        airPlay: const LocalOutput(),
      );

      await fixture.settle();

      expect(fixture.airPlay.icon, NaIcons.airPlay);
      expect(fixture.airPlay.label, const NaLabel('AirPlay'));
      await expectGolden(finder: goldenTarget, name: 'docked_airplay_local');
    });

    testWidgets('the button follows the output route', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        airPlay: const LocalOutput(),
      );
      await fixture.settle();

      await fixture.switchAirPlay(route: const AirPlayOutput());

      expect(fixture.airPlay.icon, NaIcons.airPlayActive);
      await expectGolden(finder: goldenTarget, name: 'docked_airplay_active');
      await expectAccessible(tester);
    });

    testWidgets('tapping the button opens the chooser', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        airPlay: const LocalOutput(),
      );
      await fixture.settle();
      await fixture.switchAirPlay(route: const AirPlayOutput());

      await tester.tap(_airPlayButton);

      expect(fixture.airPlayChooses, const CallCount(1));
    });
  });
}

final Finder _googleCastButton = find.byKey(const Key('player-google-cast'));

final Finder _airPlayButton = find.byKey(const Key('player-airplay'));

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
    AirPlayRoute airPlay = const AirPlayUnsupported(),
  }) async {
    final harness = playerHarness(airPlay: airPlay);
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
    await tester.runAsync(
      () => harness.player.play(
        playlist: aBookPlaylist(),
        request: const ContinueListening(),
      ),
    );
    await tester.pump();
    return _Fixture._(tester: tester, harness: harness);
  }

  NaGoogleCastButton get googleCast =>
      _tester.widget<NaGoogleCastButton>(_googleCastButton);

  NaMediaButton get airPlay => _tester.widget<NaMediaButton>(_airPlayButton);

  CallCount get googleCastChooses => _harness.googleCast.chooses;

  CallCount get airPlayChooses => _harness.airPlay.chooses;

  String get playlistLine =>
      _tester
          .widget<Text>(find.byKey(const Key('docked-player-playlist')))
          .data ??
      '';

  Future<void> castSession({required GoogleCastSession session}) async {
    _harness.googleCast.session(session: session);
    await _tester.pump();
  }

  Future<void> switchAirPlay({required AirPlayRoute route}) async {
    _harness.airPlay.switchTo(route: route);
    await _tester.pump();
  }

  Future<void> settle() async {
    await _tester.runAsync(() async {});
    await _tester.pump();
  }
}
