@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('content type by extension', () {
    test('maps wav to wav', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.wav')),
        GoogleCastContentType.wav,
      );
    });

    test('ignores the case of the extension', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.M4A')),
        GoogleCastContentType.mp4,
      );
    });

    test('ignores a query string', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.mp4?x=1')),
        GoogleCastContentType.mp4,
      );
    });

    test('ignores a fragment', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.ogg#t')),
        GoogleCastContentType.ogg,
      );
    });

    test('maps oga to ogg', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.oga')),
        GoogleCastContentType.ogg,
      );
    });

    test('maps aac to aac', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.aac')),
        GoogleCastContentType.aac,
      );
    });

    test('maps mp3 to mpeg', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/a.mp3')),
        GoogleCastContentType.mpeg,
      );
    });

    test('falls back to mpeg without an extension', () {
      expect(
        _contentTypeOf(url: Uri.parse('https://x.dk/stream')),
        GoogleCastContentType.mpeg,
      );
    });
  });

  group('receivers', () {
    test('named receivers compare by value', () {
      expect(_named, const NamedReceiver(name: GoogleCastDeviceName('A')));
    });

    test('a named receiver hashes and prints its name', () {
      expect(_named.hashCode, isNot(0));
      expect(_named.toString(), contains('A'));
    });

    test('unnamed receivers hash alike', () {
      expect(
        const UnnamedReceiver().hashCode,
        const UnnamedReceiver().hashCode,
      );
    });

    test('an unnamed receiver prints its type', () {
      expect(const UnnamedReceiver().toString(), 'UnnamedReceiver');
    });
  });

  group('sessions', () {
    test('a session not started equals itself, hashes and prints', () {
      expect(const GoogleCastNotStarted(), const GoogleCastNotStarted());
      expect(const GoogleCastNotStarted().hashCode, isNot(0));
      expect(const GoogleCastNotStarted().toString(), startsWith('GoogleCast'));
    });

    test('a session without receivers equals itself, hashes and prints', () {
      expect(const GoogleCastNoReceivers(), const GoogleCastNoReceivers());
      expect(const GoogleCastNoReceivers().hashCode, isNot(0));
      expect(
        const GoogleCastNoReceivers().toString(),
        startsWith('GoogleCast'),
      );
    });

    test('a session with receivers found equals itself, hashes and prints', () {
      expect(
        const GoogleCastReceiversFound(),
        const GoogleCastReceiversFound(),
      );
      expect(const GoogleCastReceiversFound().hashCode, isNot(0));
      expect(
        const GoogleCastReceiversFound().toString(),
        startsWith('GoogleCast'),
      );
    });

    test('a connecting session equals itself, hashes and prints', () {
      expect(const GoogleCastConnecting(), const GoogleCastConnecting());
      expect(const GoogleCastConnecting().hashCode, isNot(0));
      expect(const GoogleCastConnecting().toString(), startsWith('GoogleCast'));
    });

    test('a connected session equals itself, hashes and prints', () {
      expect(
        const GoogleCastConnected(receiver: _named),
        const GoogleCastConnected(receiver: _named),
      );
      expect(const GoogleCastConnected(receiver: _named).hashCode, isNot(0));
      expect(
        const GoogleCastConnected(receiver: _named).toString(),
        startsWith('GoogleCast'),
      );
    });
  });

  group('receiver status', () {
    test('compares by value', () {
      expect(
        _status,
        const ReceiverStatus(
          phase: ReceiverPhase.paused,
          position: Duration(seconds: 3),
          length: UnknownLength(),
        ),
      );
    });

    test('hashes and prints its phase', () {
      expect(_status.hashCode, isNot(0));
      expect(_status.toString(), contains('paused'));
    });
  });

  group('media', () {
    test('compares by value', () {
      expect(_media(), _media());
    });

    test('hashes and prints its url', () {
      final media = _media();

      expect(media.hashCode, isNot(0));
      expect(media.toString(), contains('a.mp3'));
    });
  });

  group('AirPlay routes', () {
    test('an unsupported route equals itself, hashes and prints', () {
      expect(const AirPlayUnsupported(), const AirPlayUnsupported());
      expect(const AirPlayUnsupported().hashCode, isNot(0));
      expect(const AirPlayUnsupported().toString(), isNotEmpty);
    });

    test('a route not read equals itself, hashes and prints', () {
      expect(const AirPlayNotRead(), const AirPlayNotRead());
      expect(const AirPlayNotRead().hashCode, isNot(0));
      expect(const AirPlayNotRead().toString(), isNotEmpty);
    });

    test('a local output equals itself, hashes and prints', () {
      expect(const LocalOutput(), const LocalOutput());
      expect(const LocalOutput().hashCode, isNot(0));
      expect(const LocalOutput().toString(), isNotEmpty);
    });

    test('an AirPlay output equals itself, hashes and prints', () {
      expect(const AirPlayOutput(), const AirPlayOutput());
      expect(const AirPlayOutput().hashCode, isNot(0));
      expect(const AirPlayOutput().toString(), isNotEmpty);
    });

    test('are all distinct', () {
      expect(_routes.toSet(), hasLength(4));
    });
  });
}

const NamedReceiver _named = NamedReceiver(name: GoogleCastDeviceName('A'));

const ReceiverStatus _status = ReceiverStatus(
  phase: ReceiverPhase.paused,
  position: Duration(seconds: 3),
  length: UnknownLength(),
);

const List<AirPlayRoute> _routes = [
  AirPlayUnsupported(),
  AirPlayNotRead(),
  LocalOutput(),
  AirPlayOutput(),
];

GoogleCastContentType _contentTypeOf({required Uri url}) =>
    GoogleCastContentType.of(url: AudioUrl(url));

GoogleCastMedia _media() => GoogleCastMedia(
  url: AudioUrl(Uri.parse('https://x.dk/a.mp3')),
  contentType: GoogleCastContentType.mpeg,
  title: const TrackTitle('A'),
  album: const PlaylistTitle('B'),
  length: const UnknownLength(),
  position: Duration.zero,
);
