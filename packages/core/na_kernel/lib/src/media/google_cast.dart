import 'package:meta/meta.dart';
import 'package:na_kernel/src/media/media_values.dart';

extension type const GoogleCastDeviceName(String text) {}

extension type const GoogleCastContentType(String value) {
  static const GoogleCastContentType wav = GoogleCastContentType('audio/wav');
  static const GoogleCastContentType mp4 = GoogleCastContentType('audio/mp4');
  static const GoogleCastContentType ogg = GoogleCastContentType('audio/ogg');
  static const GoogleCastContentType aac = GoogleCastContentType('audio/aac');
  static const GoogleCastContentType mpeg = GoogleCastContentType('audio/mpeg');

  static GoogleCastContentType of({required AudioUrl url}) {
    final path = url.uri.path.toLowerCase();
    return switch (path) {
      final String wav when wav.endsWith('.wav') => GoogleCastContentType.wav,
      final String mp4 when mp4.endsWith('.m4a') || mp4.endsWith('.mp4') =>
        GoogleCastContentType.mp4,
      final String ogg when ogg.endsWith('.ogg') || ogg.endsWith('.oga') =>
        GoogleCastContentType.ogg,
      final String aac when aac.endsWith('.aac') => GoogleCastContentType.aac,
      String() => GoogleCastContentType.mpeg,
    };
  }
}

@immutable
sealed class GoogleCastReceiver {
  const GoogleCastReceiver();
}

final class NamedReceiver extends GoogleCastReceiver {
  const NamedReceiver({required this.name});

  final GoogleCastDeviceName name;

  @override
  int get hashCode => Object.hash(NamedReceiver, name);

  @override
  bool operator ==(Object other) =>
      other is NamedReceiver && other.name == name;

  @override
  String toString() => 'NamedReceiver(${name.text})';
}

final class UnnamedReceiver extends GoogleCastReceiver {
  const UnnamedReceiver();

  @override
  int get hashCode => (UnnamedReceiver).hashCode;

  @override
  bool operator ==(Object other) => other is UnnamedReceiver;

  @override
  String toString() => 'UnnamedReceiver';
}

@immutable
sealed class GoogleCastSession {
  const GoogleCastSession();
}

final class GoogleCastNotStarted extends GoogleCastSession {
  const GoogleCastNotStarted();

  @override
  int get hashCode => (GoogleCastNotStarted).hashCode;

  @override
  bool operator ==(Object other) => other is GoogleCastNotStarted;

  @override
  String toString() => 'GoogleCastNotStarted';
}

final class GoogleCastNoReceivers extends GoogleCastSession {
  const GoogleCastNoReceivers();

  @override
  int get hashCode => (GoogleCastNoReceivers).hashCode;

  @override
  bool operator ==(Object other) => other is GoogleCastNoReceivers;

  @override
  String toString() => 'GoogleCastNoReceivers';
}

final class GoogleCastReceiversFound extends GoogleCastSession {
  const GoogleCastReceiversFound();

  @override
  int get hashCode => (GoogleCastReceiversFound).hashCode;

  @override
  bool operator ==(Object other) => other is GoogleCastReceiversFound;

  @override
  String toString() => 'GoogleCastReceiversFound';
}

final class GoogleCastConnecting extends GoogleCastSession {
  const GoogleCastConnecting();

  @override
  int get hashCode => (GoogleCastConnecting).hashCode;

  @override
  bool operator ==(Object other) => other is GoogleCastConnecting;

  @override
  String toString() => 'GoogleCastConnecting';
}

final class GoogleCastConnected extends GoogleCastSession {
  const GoogleCastConnected({required this.receiver});

  final GoogleCastReceiver receiver;

  @override
  int get hashCode => Object.hash(GoogleCastConnected, receiver);

  @override
  bool operator ==(Object other) =>
      other is GoogleCastConnected && other.receiver == receiver;

  @override
  String toString() => 'GoogleCastConnected($receiver)';
}

enum ReceiverPhase {
  loading,
  buffering,
  playing,
  paused,
  finished,
  cancelled,
  interrupted,
  failed,
  idle,
  unknown,
}

@immutable
final class ReceiverStatus {
  const ReceiverStatus({
    required this.phase,
    required this.position,
    required this.length,
  });

  final ReceiverPhase phase;
  final Duration position;
  final MediaLength length;

  @override
  int get hashCode => Object.hash(phase, position, length);

  @override
  bool operator ==(Object other) =>
      other is ReceiverStatus &&
      other.phase == phase &&
      other.position == position &&
      other.length == length;

  @override
  String toString() =>
      'ReceiverStatus(${phase.name}, ${position.inSeconds} s, $length)';
}

@immutable
final class GoogleCastMedia {
  const GoogleCastMedia({
    required this.url,
    required this.contentType,
    required this.title,
    required this.album,
    required this.length,
    required this.position,
  });

  final AudioUrl url;
  final GoogleCastContentType contentType;
  final TrackTitle title;
  final PlaylistTitle album;
  final MediaLength length;
  final Duration position;

  @override
  int get hashCode =>
      Object.hash(url, contentType, title, album, length, position);

  @override
  bool operator ==(Object other) =>
      other is GoogleCastMedia &&
      other.url == url &&
      other.contentType == contentType &&
      other.title == title &&
      other.album == album &&
      other.length == length &&
      other.position == position;

  @override
  String toString() =>
      'GoogleCastMedia(${url.uri} @ ${position.inSeconds} s, '
      '${contentType.value})';
}
