@Tags(['acceptance'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/media.dart';
import '../support/pump_app.dart';

const NamedReceiver livingRoom = NamedReceiver(
  name: GoogleCastDeviceName('Living room'),
);

Future<AppHarness> pumpBook({
  required WidgetTester tester,
  AirPlayRoute airPlay = const AirPlayUnsupported(),
}) async {
  final app = await pumpApp(
    tester: tester,
    initialLocation: '/basic-text',
    container: realJftContainer(storedValues: inEnglish, airPlay: airPlay),
  );
  addTearDown(app.dispose);
  return app;
}

Future<void> sessionIs(
  WidgetTester tester,
  AppHarness app,
  GoogleCastSession session,
) async {
  app.googleCast.session(session: session);
  await drain(tester);
}

Future<void> receiverIs(
  WidgetTester tester,
  AppHarness app, {
  required ReceiverPhase phase,
  Duration position = Duration.zero,
}) async {
  app.googleCast.report(phase: phase, position: position);
  await drain(tester);
}

Finder get googleCastButton => find.byKey(const Key('player-google-cast'));

Finder get airPlayButton => find.byKey(const Key('player-airplay'));

NaMediaButton airPlayOf(WidgetTester tester) =>
    tester.widget<NaMediaButton>(airPlayButton);

NaGoogleCastButton googleCastOf(WidgetTester tester) =>
    tester.widget<NaGoogleCastButton>(googleCastButton);

void main() {
  group('Requirement: Cast session state and availability', () {
    testWidgets('Button hidden without receivers', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      expect(app.googleCast.starts, const CallCount(1));
      expect(googleCastButton, findsNothing);
    });

    testWidgets('Connected state', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      expect(googleCastOf(tester).glyph, NaGoogleCastGlyph.connected);
      expect(
        dockedText(tester, const Key('docked-player-playlist')),
        'Playing on Living room',
      );
    });

    testWidgets('Connecting state', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await sessionIs(tester, app, const GoogleCastConnecting());
      expect(googleCastOf(tester).glyph, NaGoogleCastGlyph.connecting);
      expect(
        dockedText(tester, const Key('docked-player-playlist')),
        'Connecting to Google Cast…',
      );
    });

    testWidgets('Receiver without a name', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: UnnamedReceiver()),
      );
      expect(
        dockedText(tester, const Key('docked-player-playlist')),
        'Playing on Google Cast',
      );
    });

    testWidgets('Tapping the button opens the picker', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await sessionIs(tester, app, const GoogleCastReceiversFound());
      await tester.tap(googleCastButton);
      await drain(tester);
      expect(app.googleCast.chooses, const CallCount(1));
    });
  });

  testWidgets('Closing the picker without casting', (tester) async {
    final app = await pumpBook(tester: tester);
    await tapChapter(tester, const TrackIndex(0));
    await sessionIs(tester, app, const GoogleCastReceiversFound());
    await tester.tap(googleCastButton);
    await drain(tester);
    await sessionIs(tester, app, const GoogleCastConnecting());
    await sessionIs(tester, app, const GoogleCastReceiversFound());
    expect(googleCastOf(tester).glyph, NaGoogleCastGlyph.disconnected);
    expect(
      dockedText(tester, const Key('docked-player-playlist')),
      'Basis Tekst',
    );
    expect(app.googleCast.loads, isEmpty);
    expect(app.engine.playback, EnginePlayback.playing);
    await tester.tap(googleCastButton);
    await drain(tester);
    expect(app.googleCast.chooses, const CallCount(2));
  });

  group('Requirement: Cast handoff', () {
    testWidgets('Connect mid-track hands over at the same position', (
      tester,
    ) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await advance(app, tester, const Duration(seconds: 300));
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      expect(app.googleCast.lastLoad.position, const Duration(seconds: 300));
      expect(
        app.googleCast.lastLoad.url,
        app.engine.loads.single.item.url,
      );
      expect(app.engine.playback, EnginePlayback.stopped);
    });

    testWidgets('Disconnect returns to local playback', (tester) async {
      final app = await pumpBook(tester: tester);
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      await tapChapter(tester, const TrackIndex(0));
      await receiverIs(tester, app, phase: ReceiverPhase.playing);
      app.googleCast.receiverAt = const Duration(seconds: 420);
      await advance(app, tester, const Duration(seconds: 1));
      await sessionIs(tester, app, const GoogleCastReceiversFound());
      expect(
        app.engine.loads.single.startAt,
        const Duration(seconds: 420),
      );
      expect(app.engine.playback, EnginePlayback.playing);
    });

    testWidgets('Paused state survives handoff', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await advance(app, tester, const Duration(seconds: 50));
      await tester.tap(find.byKey(const Key('player-play')));
      await drain(tester);
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      expect(app.googleCast.lastLoad.position, const Duration(seconds: 50));
      expect(activeOf(app).status, ActiveStatus.paused);
      expect(app.googleCast.pauses, const CallCount(1));
    });

    testWidgets("Previous item's FINISHED is ignored", (tester) async {
      final app = await pumpBook(tester: tester);
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      await tapChapter(tester, const TrackIndex(0));
      await receiverIs(tester, app, phase: ReceiverPhase.finished);
      expect(activeOf(app).trackIndex, const TrackIndex(0));
      expect(app.googleCast.loads, hasLength(1));
    });

    testWidgets('Receiver finish advances the book', (tester) async {
      final app = await pumpBook(tester: tester);
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      await tapChapter(tester, const TrackIndex(0));
      await receiverIs(tester, app, phase: ReceiverPhase.playing);
      await receiverIs(tester, app, phase: ReceiverPhase.finished);
      expect(activeOf(app).trackIndex, const TrackIndex(1));
      expect(app.googleCast.lastLoad.position, Duration.zero);
    });

    testWidgets('Receiver position drives the player', (tester) async {
      final app = await pumpBook(tester: tester);
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      await tapChapter(tester, const TrackIndex(0));
      await receiverIs(tester, app, phase: ReceiverPhase.playing);
      app.googleCast.receiverAt = const Duration(seconds: 75);
      await advance(app, tester, const Duration(seconds: 1));
      expect(dockedText(tester, const Key('na-scrubber-position')), '1:15');
    });
  });

  group('Requirement: Local controls suppressed while casting', () {
    testWidgets('One notification while casting', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      expect(app.session.visibility, SessionVisibility.shown);
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      expect(app.session.visibility, SessionVisibility.hidden);
    });

    testWidgets('Notification returns after casting', (tester) async {
      final app = await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      await sessionIs(
        tester,
        app,
        const GoogleCastConnected(receiver: livingRoom),
      );
      await sessionIs(tester, app, const GoogleCastReceiversFound());
      expect(app.session.visibility, SessionVisibility.shown);
      expect(
        app.session.lastTrack.id,
        activeOf(app).track.id,
      );
    });
  });

  group('Requirement: AirPlay picker', () {
    testWidgets('AirPlay button on iOS only', (tester) async {
      await pumpBook(tester: tester);
      await tapChapter(tester, const TrackIndex(0));
      expect(airPlayButton, findsNothing);
    });

    testWidgets('Active route tints the button', (tester) async {
      final app = await pumpBook(tester: tester, airPlay: const LocalOutput());
      await tapChapter(tester, const TrackIndex(0));
      expect(airPlayOf(tester).icon, NaIcons.airPlay);
      app.airPlay.switchTo(route: const AirPlayOutput());
      await drain(tester);
      expect(airPlayOf(tester).icon, NaIcons.airPlayActive);
    });

    testWidgets('Tapping AirPlay opens the route picker', (tester) async {
      final app = await pumpBook(tester: tester, airPlay: const LocalOutput());
      await tapChapter(tester, const TrackIndex(0));
      await tester.tap(airPlayButton);
      await drain(tester);
      expect(app.airPlay.chooses, const CallCount(1));
    });

    testWidgets('Now playing stays on the lock screen and AirPlay receiver', (
      tester,
    ) async {
      final app = await pumpBook(tester: tester, airPlay: const LocalOutput());
      await tapChapter(tester, const TrackIndex(0));
      app.airPlay.switchTo(route: const AirPlayOutput());
      await drain(tester);
      final published = app.session.playbacks.length;
      await advance(app, tester, const Duration(seconds: 6));
      expect(app.session.visibility, SessionVisibility.shown);
      expect(app.session.lastTrack.album, const PlaylistTitle('Basis Tekst'));
      expect(app.session.playbacks.length, greaterThan(published));
    });
  });
}
