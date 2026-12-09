import 'package:meta/meta.dart';

@immutable
sealed class AirPlayRoute {
  const AirPlayRoute();
}

final class AirPlayUnsupported extends AirPlayRoute {
  const AirPlayUnsupported();

  @override
  int get hashCode => (AirPlayUnsupported).hashCode;

  @override
  bool operator ==(Object other) => other is AirPlayUnsupported;

  @override
  String toString() => 'AirPlayUnsupported';
}

final class AirPlayNotRead extends AirPlayRoute {
  const AirPlayNotRead();

  @override
  int get hashCode => (AirPlayNotRead).hashCode;

  @override
  bool operator ==(Object other) => other is AirPlayNotRead;

  @override
  String toString() => 'AirPlayNotRead';
}

final class LocalOutput extends AirPlayRoute {
  const LocalOutput();

  @override
  int get hashCode => (LocalOutput).hashCode;

  @override
  bool operator ==(Object other) => other is LocalOutput;

  @override
  String toString() => 'LocalOutput';
}

final class AirPlayOutput extends AirPlayRoute {
  const AirPlayOutput();

  @override
  int get hashCode => (AirPlayOutput).hashCode;

  @override
  bool operator ==(Object other) => other is AirPlayOutput;

  @override
  String toString() => 'AirPlayOutput';
}
