@Tags(['acceptance'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/media.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Cast session state and availability', () {
    testWidgets('Button hidden without receivers', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.playFirstChapter();

      expect(fixture.googleCast.starts, const CallCount(1));
      expect(_googleCastButton, findsNothing);
    });

    testWidgets('Connected state', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();

      await fixture.castSessionIs(session: _connected);

      expect(fixture.googleCastGlyph, NaGoogleCastGlyph.connected);
      expect(fixture.docked(key: _playlist), 'Playing on Living room');
    });

    testWidgets('Connecting state', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();

      await fixture.castSessionIs(session: const GoogleCastConnecting());

      expect(fixture.googleCastGlyph, NaGoogleCastGlyph.connecting);
      expect(fixture.docked(key: _playlist), 'Connecting to Google Cast…');
    });

    testWidgets('Receiver without a name', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();

      await fixture.castSessionIs(
        session: const GoogleCastConnected(receiver: UnnamedReceiver()),
      );

      expect(fixture.docked(key: _playlist), 'Playing on Google Cast');
    });

    testWidgets('Tapping the button opens the picker', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();
      await fixture.castSessionIs(session: const GoogleCastReceiversFound());

      await fixture.tap(finder: _googleCastButton);

      expect(fixture.googleCast.chooses, const CallCount(1));
    });
  });

  testWidgets('Closing the picker without casting', (tester) async {
    final fixture = await _Fixture.open(tester: tester);
    await fixture.playFirstChapter();
    await fixture.castSessionIs(session: const GoogleCastReceiversFound());

    await fixture.tap(finder: _googleCastButton);
    await fixture.castSessionIs(session: const GoogleCastConnecting());
    await fixture.castSessionIs(session: const GoogleCastReceiversFound());

    expect(fixture.googleCastGlyph, NaGoogleCastGlyph.disconnected);
    expect(fixture.docked(key: _playlist), 'Basis Tekst');
    expect(fixture.googleCast.loads, isEmpty);
    expect(fixture.engine.playback, EnginePlayback.playing);

    await fixture.tap(finder: _googleCastButton);

    expect(fixture.googleCast.chooses, const CallCount(2));
  });

  group('Requirement: Cast handoff', () {
    testWidgets('Connect mid-track hands over at the same position', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();
      await fixture.advanceTime(by: const Duration(seconds: 300));

      await fixture.castSessionIs(session: _connected);

      expect(
        fixture.googleCast.lastLoad.position,
        const Duration(seconds: 300),
      );
      expect(
        fixture.googleCast.lastLoad.url,
        fixture.engine.loads.single.item.url,
      );
      expect(fixture.engine.playback, EnginePlayback.stopped);
    });

    testWidgets('Disconnect returns to local playback', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.castSessionIs(session: _connected);
      await fixture.playFirstChapter();
      await fixture.receiverIs(phase: ReceiverPhase.playing);
      await fixture.receiverMovesTo(position: const Duration(seconds: 420));

      await fixture.castSessionIs(session: const GoogleCastReceiversFound());

      expect(
        fixture.engine.loads.single.startAt,
        const Duration(seconds: 420),
      );
      expect(fixture.engine.playback, EnginePlayback.playing);
    });

    testWidgets('Paused state survives handoff', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();
      await fixture.advanceTime(by: const Duration(seconds: 50));
      await fixture.tap(finder: find.byKey(const Key('player-play')));

      await fixture.castSessionIs(session: _connected);

      expect(fixture.googleCast.lastLoad.position, const Duration(seconds: 50));
      expect(fixture.active.status, ActiveStatus.paused);
      expect(fixture.googleCast.pauses, const CallCount(1));
    });

    testWidgets("Previous item's FINISHED is ignored", (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.castSessionIs(session: _connected);
      await fixture.playFirstChapter();

      await fixture.receiverIs(phase: ReceiverPhase.finished);

      expect(fixture.active.trackIndex, const TrackIndex(0));
      expect(fixture.googleCast.loads, hasLength(1));
    });

    testWidgets('Receiver finish advances the book', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.castSessionIs(session: _connected);
      await fixture.playFirstChapter();

      await fixture.receiverIs(phase: ReceiverPhase.playing);
      await fixture.receiverIs(phase: ReceiverPhase.finished);

      expect(fixture.active.trackIndex, const TrackIndex(1));
      expect(fixture.googleCast.lastLoad.position, Duration.zero);
    });

    testWidgets('Receiver position drives the player', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.castSessionIs(session: _connected);
      await fixture.playFirstChapter();
      await fixture.receiverIs(phase: ReceiverPhase.playing);

      await fixture.receiverMovesTo(position: const Duration(seconds: 75));

      expect(
        fixture.docked(key: const Key('na-scrubber-position')),
        '1:15',
      );
    });
  });

  group('Requirement: Local controls suppressed while casting', () {
    testWidgets('One notification while casting', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();
      expect(fixture.session.visibility, SessionVisibility.shown);

      await fixture.castSessionIs(session: _connected);

      expect(fixture.session.visibility, SessionVisibility.hidden);
    });

    testWidgets('Notification returns after casting', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.playFirstChapter();
      await fixture.castSessionIs(session: _connected);

      await fixture.castSessionIs(session: const GoogleCastReceiversFound());

      expect(fixture.session.visibility, SessionVisibility.shown);
      expect(fixture.session.lastTrack.id, fixture.active.track.id);
    });
  });

  group('Requirement: AirPlay picker', () {
    testWidgets('AirPlay button on iOS only', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.playFirstChapter();

      expect(_airPlayButton, findsNothing);
    });

    testWidgets('Active route tints the button', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        airPlay: const LocalOutput(),
      );
      await fixture.playFirstChapter();
      expect(fixture.airPlayIcon, NaIcons.airPlay);

      await fixture.switchAirPlay(route: const AirPlayOutput());

      expect(fixture.airPlayIcon, NaIcons.airPlayActive);
    });

    testWidgets('Tapping AirPlay opens the route picker', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        airPlay: const LocalOutput(),
      );
      await fixture.playFirstChapter();

      await fixture.tap(finder: _airPlayButton);

      expect(fixture.airPlay.chooses, const CallCount(1));
    });

    testWidgets('Now playing stays on the lock screen and AirPlay receiver', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        airPlay: const LocalOutput(),
      );
      await fixture.playFirstChapter();
      await fixture.switchAirPlay(route: const AirPlayOutput());
      final published = fixture.session.playbacks.length;

      await fixture.advanceTime(by: const Duration(seconds: 6));

      expect(fixture.session.visibility, SessionVisibility.shown);
      expect(
        fixture.session.lastTrack.album,
        const PlaylistTitle('Basis Tekst'),
      );
      expect(fixture.session.playbacks.length, greaterThan(published));
    });
  });
}

const GoogleCastConnected _connected = GoogleCastConnected(
  receiver: NamedReceiver(name: GoogleCastDeviceName('Living room')),
);

const Key _playlist = Key('docked-player-playlist');

final Finder _googleCastButton = find.byKey(const Key('player-google-cast'));

final Finder _airPlayButton = find.byKey(const Key('player-airplay'));

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    AirPlayRoute airPlay = const AirPlayUnsupported(),
  }) async {
    final app = await pumpApp(
      tester: tester,
      initialLocation: '/basic-text',
      container: realJftContainer(storedValues: inEnglish, airPlay: airPlay),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  GoogleCastMimic get googleCast => _app.googleCast;

  AirPlayMimic get airPlay => _app.airPlay;

  AudioEngineMimic get engine => _app.engine;

  MediaSessionMimic get session => _app.session;

  PlayerActive get active => activeOf(_app);

  NaGoogleCastGlyph get googleCastGlyph =>
      _tester.widget<NaGoogleCastButton>(_googleCastButton).glyph;

  IconData get airPlayIcon =>
      _tester.widget<NaMediaButton>(_airPlayButton).icon;

  String docked({required Key key}) => dockedText(_tester, key);

  Future<void> playFirstChapter() => tapChapter(_tester, const TrackIndex(0));

  Future<void> advanceTime({required Duration by}) =>
      advance(_app, _tester, by);

  Future<void> tap({required Finder finder}) async {
    await _tester.tap(finder);
    await drain(_tester);
  }

  Future<void> castSessionIs({required GoogleCastSession session}) async {
    _app.googleCast.session(session: session);
    await drain(_tester);
  }

  Future<void> receiverIs({required ReceiverPhase phase}) async {
    _app.googleCast.report(phase: phase);
    await drain(_tester);
  }

  Future<void> receiverMovesTo({required Duration position}) async {
    _app.googleCast.receiverAt = position;
    await advanceTime(by: const Duration(seconds: 1));
  }

  Future<void> switchAirPlay({required AirPlayRoute route}) async {
    _app.airPlay.switchTo(route: route);
    await drain(_tester);
  }
}
