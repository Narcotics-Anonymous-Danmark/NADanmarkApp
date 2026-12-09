import 'package:adapter_google_cast/src/generated/google_cast_api.g.dart';
import 'package:adapter_google_cast/src/pigeon_google_cast.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/misc.dart';

List<Override> googleCastOverrides() => [
  googleCastPortProvider.overrideWithValue(
    PigeonGoogleCast(host: GoogleCastHostApi(), events: googleCastEvents()),
  ),
];
