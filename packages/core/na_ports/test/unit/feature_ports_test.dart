@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/misc.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {
  group('feature port providers', () {
    test('SettingsPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: settingsPortProvider),
        _throwsUnbound(name: const _PortName('SettingsPort')),
      );
    });

    test('LegacyStorePort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: legacyStorePortProvider),
        _throwsUnbound(name: const _PortName('LegacyStorePort')),
      );
    });

    test('JftPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: jftPortProvider),
        _throwsUnbound(name: const _PortName('JftPort')),
      );
    });

    test('ExternalLinksPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: externalLinksPortProvider),
        _throwsUnbound(name: const _PortName('ExternalLinksPort')),
      );
    });

    test('AppInfo throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: appInfoProvider),
        _throwsUnbound(name: const _PortName('AppInfo')),
      );
    });

    test('MeetingSearchPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: meetingSearchPortProvider),
        _throwsUnbound(name: const _PortName('MeetingSearchPort')),
      );
    });

    test('MeetingFormatsPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: meetingFormatsPortProvider),
        _throwsUnbound(name: const _PortName('MeetingFormatsPort')),
      );
    });

    test('GeolocationPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: geolocationPortProvider),
        _throwsUnbound(name: const _PortName('GeolocationPort')),
      );
    });

    test('NotificationsPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: notificationsPortProvider),
        _throwsUnbound(name: const _PortName('NotificationsPort')),
      );
    });

    test('AudioEnginePort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: audioEnginePortProvider),
        _throwsUnbound(name: const _PortName('AudioEnginePort')),
      );
    });

    test('MediaSessionPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: mediaSessionPortProvider),
        _throwsUnbound(name: const _PortName('MediaSessionPort')),
      );
    });

    test('AudiobooksPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: audiobooksPortProvider),
        _throwsUnbound(name: const _PortName('AudiobooksPort')),
      );
    });

    test('ReadingsPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: readingsPortProvider),
        _throwsUnbound(name: const _PortName('ReadingsPort')),
      );
    });

    test('SpeaksFeedPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: speaksFeedPortProvider),
        _throwsUnbound(name: const _PortName('SpeaksFeedPort')),
      );
    });

    test('EventsFeedPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: eventsFeedPortProvider),
        _throwsUnbound(name: const _PortName('EventsFeedPort')),
      );
    });

    test('PlacesPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: placesPortProvider),
        _throwsUnbound(name: const _PortName('PlacesPort')),
      );
    });

    test('GoogleCastPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: googleCastPortProvider),
        _throwsUnbound(name: const _PortName('GoogleCastPort')),
      );
    });

    test('AirPlayPort throws with its name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: airPlayPortProvider),
        _throwsUnbound(name: const _PortName('AirPlayPort')),
      );
    });
  });

  group('legacy store reads', () {
    test('a found dump compares by value', () {
      expect(_foundDa, const LegacyStoreFound(dump: _daDump));
      expect(_foundDa.hashCode, const LegacyStoreFound(dump: _daDump).hashCode);
    });

    test('found dumps with different content differ', () {
      expect(
        _foundDa,
        isNot(const LegacyStoreFound(dump: LegacyStoreDumpDto(language: 'en'))),
      );
    });

    test('absent compares by value', () {
      expect(const LegacyStoreAbsent(), const LegacyStoreAbsent());
      expect(
        const LegacyStoreAbsent().hashCode,
        const LegacyStoreAbsent().hashCode,
      );
    });

    test('unreadable compares by value', () {
      expect(
        const LegacyStoreUnreadable(detail: 'x'),
        const LegacyStoreUnreadable(detail: 'x'),
      );
      expect(
        const LegacyStoreUnreadable(detail: 'x').hashCode,
        const LegacyStoreUnreadable(detail: 'x').hashCode,
      );
    });

    test('they describe themselves', () {
      expect(_foundDa.toString(), contains('language'));
      expect(
        const LegacyStoreUnreadable(detail: 'x').toString(),
        contains('x'),
      );
      expect(const LegacyStoreAbsent().toString(), 'LegacyStoreAbsent');
    });
  });

  group('engine items', () {
    test('compare by value', () {
      final item = EngineItem(
        url: AudioUrl(Uri.parse('https://x.dk/a.mp3')),
        title: const TrackTitle('A'),
        album: const PlaylistTitle('B'),
        length: const UnknownLength(),
      );

      expect(
        item,
        EngineItem(
          url: AudioUrl(Uri.parse('https://x.dk/a.mp3')),
          title: const TrackTitle('A'),
          album: const PlaylistTitle('B'),
          length: const UnknownLength(),
        ),
      );
      expect(item.hashCode, isNot(0));
    });

    test('describe their url', () {
      final item = EngineItem(
        url: AudioUrl(Uri.parse('https://x.dk/a.mp3')),
        title: const TrackTitle('A'),
        album: const PlaylistTitle('B'),
        length: const UnknownLength(),
      );

      expect(item.toString(), contains('a.mp3'));
    });
  });

  group('Google Cast loads', () {
    test('loaded compares by value', () {
      expect(const GoogleCastLoaded(), const GoogleCastLoaded());
      expect(
        const GoogleCastLoaded().hashCode,
        const GoogleCastLoaded().hashCode,
      );
    });

    test('a failure compares by value and describes its detail', () {
      expect(_castFailed, const GoogleCastLoadFailed(detail: _castDetail));
      expect(_castFailed.hashCode, isNot(0));
      expect(_castFailed.toString(), contains('x'));
    });
  });

  group('load tokens', () {
    test('are equal only to themselves', () {
      final token = LoadToken();

      expect(token, token);
      expect(token, isNot(LoadToken()));
    });

    test('describe themselves', () {
      expect(LoadToken().toString(), startsWith('LoadToken#'));
    });
  });

  group('session values', () {
    test('a track compares by value', () {
      expect(
        _track,
        const SessionTrack(
          id: TrackId('a'),
          title: TrackTitle('A'),
          album: PlaylistTitle('B'),
          cover: NoCover(),
          length: UnknownLength(),
          kind: PlaylistKind.speak,
          previous: Neighbour.unavailable,
          next: Neighbour.unavailable,
        ),
      );
      expect(_track.hashCode, _track.hashCode);
    });

    test('a track describes its title and album', () {
      expect(_track.toString(), contains('A / B'));
    });

    test('a playback compares by value', () {
      expect(
        _playback,
        const SessionPlayback(
          status: ActiveStatus.paused,
          position: Duration(seconds: 3),
        ),
      );
      expect(_playback.hashCode, _playback.hashCode);
    });

    test('a playback describes its status and position', () {
      expect(_playback.toString(), 'SessionPlayback(paused, 3 s)');
    });
  });
}

extension type const _PortName(String value) {}

const LegacyStoreDumpDto _daDump = LegacyStoreDumpDto(language: 'da');

const LegacyStoreFound _foundDa = LegacyStoreFound(dump: _daDump);

const GoogleCastFailureDetail _castDetail = GoogleCastFailureDetail('x');

const GoogleCastLoadFailed _castFailed = GoogleCastLoadFailed(
  detail: _castDetail,
);

const SessionTrack _track = SessionTrack(
  id: TrackId('a'),
  title: TrackTitle('A'),
  album: PlaylistTitle('B'),
  cover: NoCover(),
  length: UnknownLength(),
  kind: PlaylistKind.speak,
  previous: Neighbour.unavailable,
  next: Neighbour.unavailable,
);

const SessionPlayback _playback = SessionPlayback(
  status: ActiveStatus.paused,
  position: Duration(seconds: 3),
);

Matcher _throwsUnbound({required _PortName name}) => throwsA(
  isA<ProviderException>().having(
    (wrapped) => wrapped.exception.toString(),
    'message',
    contains('${name.value} is not bound'),
  ),
);

final class _Fixture {
  factory _Fixture() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return _Fixture._(container: container);
  }

  const _Fixture._({required ProviderContainer container})
    : _container = container;

  final ProviderContainer _container;

  void read({required ProviderListenable<Object> port}) =>
      _container.read(port);
}
