@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import 'docked_player_bar_test.dart' show pumpBar, startPlaying, textOf;

Finder get googleCastButton => find.byKey(const Key('player-google-cast'));

Finder get airPlayButton => find.byKey(const Key('player-airplay'));

NaMediaButton airPlayOf(WidgetTester tester) =>
    tester.widget<NaMediaButton>(airPlayButton);

NaGoogleCastButton googleCastOf(WidgetTester tester) =>
    tester.widget<NaGoogleCastButton>(googleCastButton);

Future<void> session(
  WidgetTester tester,
  GoogleCastMimic googleCast,
  GoogleCastSession session,
) async {
  googleCast.session(session: session);
  await tester.pump();
}

void main() {
  setUpAll(loadNaFonts);

  testWidgets('no route buttons without receivers or AirPlay', (tester) async {
    final harness = await pumpBar(tester: tester);
    await startPlaying(tester: tester, harness: harness);
    expect(googleCastButton, findsNothing);
    expect(airPlayButton, findsNothing);
  });

  testWidgets('receivers found shows the muted Google Cast button', (
    tester,
  ) async {
    final harness = await pumpBar(tester: tester);
    await startPlaying(tester: tester, harness: harness);
    await session(tester, harness.googleCast, const GoogleCastReceiversFound());
    final button = googleCastOf(tester);
    expect(button.glyph, NaGoogleCastGlyph.disconnected);
    expect(button.label, const NaLabel('Play with Google Cast'));
    await tester.tap(googleCastButton);
    expect(harness.googleCast.chooses, const CallCount(1));
    await expectGolden(finder: goldenTarget, name: 'docked_google_cast_found');
    await expectAccessible(tester);
  });

  testWidgets('connecting animates the glyph and shows the connecting line', (
    tester,
  ) async {
    final harness = await pumpBar(tester: tester);
    await startPlaying(tester: tester, harness: harness);
    await session(tester, harness.googleCast, const GoogleCastConnecting());
    expect(googleCastOf(tester).glyph, NaGoogleCastGlyph.connecting);
    expect(
      googleCastOf(tester).label,
      const NaLabel('Connecting to Google Cast…'),
    );
    expect(
      textOf(tester, const Key('docked-player-playlist')),
      'Connecting to Google Cast…',
    );
    await tester.tap(googleCastButton);
    expect(harness.googleCast.chooses, const CallCount(1));
    for (final frame in [1, 2, 3]) {
      await expectGolden(
        finder: find.byType(NaGoogleCastIcon),
        name: 'google_cast_connecting_$frame',
      );
      await tester.pump(NaGoogleCastIcon.frame);
    }
  });

  testWidgets('connected highlights the button and names the receiver', (
    tester,
  ) async {
    final harness = await pumpBar(tester: tester);
    await startPlaying(tester: tester, harness: harness);
    await session(
      tester,
      harness.googleCast,
      const GoogleCastConnected(
        receiver: NamedReceiver(name: GoogleCastDeviceName('Living room')),
      ),
    );
    await tester.runAsync(() async {});
    await tester.pump();
    final button = googleCastOf(tester);
    expect(button.glyph, NaGoogleCastGlyph.connected);
    expect(button.label, const NaLabel('Casting — tap for options'));
    expect(
      textOf(tester, const Key('docked-player-playlist')),
      'Playing on Living room',
    );
    await expectGolden(
      finder: goldenTarget,
      name: 'docked_google_cast_connected',
    );
    await expectAccessible(tester);
  });

  testWidgets('an unnamed receiver reads as Google Cast in Danish', (
    tester,
  ) async {
    final harness = await pumpBar(tester: tester, language: Language.danish);
    await startPlaying(tester: tester, harness: harness);
    await session(
      tester,
      harness.googleCast,
      const GoogleCastConnected(receiver: UnnamedReceiver()),
    );
    expect(
      textOf(tester, const Key('docked-player-playlist')),
      'Afspiller på Google Cast',
    );
  });

  testWidgets('AirPlay button follows the output route', (tester) async {
    final harness = await pumpBar(
      tester: tester,
      airPlay: const LocalOutput(),
    );
    await startPlaying(tester: tester, harness: harness);
    await tester.runAsync(() async {});
    await tester.pump();
    expect(airPlayOf(tester).icon, NaIcons.airPlay);
    expect(airPlayOf(tester).label, const NaLabel('AirPlay'));
    await expectGolden(finder: goldenTarget, name: 'docked_airplay_local');
    harness.airPlay.switchTo(route: const AirPlayOutput());
    await tester.pump();
    expect(airPlayOf(tester).icon, NaIcons.airPlayActive);
    await tester.tap(airPlayButton);
    expect(harness.airPlay.chooses, const CallCount(1));
    await expectGolden(finder: goldenTarget, name: 'docked_airplay_active');
    await expectAccessible(tester);
  });
}
