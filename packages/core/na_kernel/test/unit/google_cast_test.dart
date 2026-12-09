@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

AudioUrl url(String text) => AudioUrl(Uri.parse(text));

void main() {
  group('content type by extension', () {
    final cases = {
      'https://x.dk/a.wav': GoogleCastContentType.wav,
      'https://x.dk/a.M4A': GoogleCastContentType.mp4,
      'https://x.dk/a.mp4?x=1': GoogleCastContentType.mp4,
      'https://x.dk/a.ogg#t': GoogleCastContentType.ogg,
      'https://x.dk/a.oga': GoogleCastContentType.ogg,
      'https://x.dk/a.aac': GoogleCastContentType.aac,
      'https://x.dk/a.mp3': GoogleCastContentType.mpeg,
      'https://x.dk/stream': GoogleCastContentType.mpeg,
    };
    for (final entry in cases.entries) {
      test(entry.key, () {
        expect(GoogleCastContentType.of(url: url(entry.key)), entry.value);
      });
    }
  });

  test('values compare by value', () {
    const named = NamedReceiver(name: GoogleCastDeviceName('A'));
    expect(named, const NamedReceiver(name: GoogleCastDeviceName('A')));
    expect(named.hashCode, isNot(0));
    expect(named.toString(), contains('A'));
    expect(const UnnamedReceiver().hashCode, const UnnamedReceiver().hashCode);
    expect(const UnnamedReceiver().toString(), 'UnnamedReceiver');
    final sessions = <GoogleCastSession>[
      const GoogleCastNotStarted(),
      const GoogleCastNoReceivers(),
      const GoogleCastReceiversFound(),
      const GoogleCastConnecting(),
      const GoogleCastConnected(receiver: named),
    ];
    for (final session in sessions) {
      expect(session, session);
      expect(session.hashCode, isNot(0));
      expect(session.toString(), startsWith('GoogleCast'));
    }
    const status = ReceiverStatus(
      phase: ReceiverPhase.paused,
      position: Duration(seconds: 3),
      length: UnknownLength(),
    );
    expect(
      status,
      const ReceiverStatus(
        phase: ReceiverPhase.paused,
        position: Duration(seconds: 3),
        length: UnknownLength(),
      ),
    );
    expect(status.hashCode, isNot(0));
    expect(status.toString(), contains('paused'));
    final media = GoogleCastMedia(
      url: url('https://x.dk/a.mp3'),
      contentType: GoogleCastContentType.mpeg,
      title: const TrackTitle('A'),
      album: const PlaylistTitle('B'),
      length: const UnknownLength(),
      position: Duration.zero,
    );
    expect(
      media,
      GoogleCastMedia(
        url: url('https://x.dk/a.mp3'),
        contentType: GoogleCastContentType.mpeg,
        title: const TrackTitle('A'),
        album: const PlaylistTitle('B'),
        length: const UnknownLength(),
        position: Duration.zero,
      ),
    );
    expect(media.hashCode, isNot(0));
    expect(media.toString(), contains('a.mp3'));
  });

  test('AirPlay routes compare by value', () {
    const routes = <AirPlayRoute>[
      AirPlayUnsupported(),
      AirPlayNotRead(),
      LocalOutput(),
      AirPlayOutput(),
    ];
    for (final route in routes) {
      expect(route, route);
      expect(route.hashCode, isNot(0));
      expect(route.toString(), isNotEmpty);
    }
    expect(routes.toSet(), hasLength(4));
  });
}
