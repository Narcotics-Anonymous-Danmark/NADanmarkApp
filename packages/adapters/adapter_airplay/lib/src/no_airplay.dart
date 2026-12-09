import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';

final class NoAirPlay implements AirPlayPort {
  const NoAirPlay();

  @override
  Stream<AirPlayRoute> get routes => const Stream.empty();

  @override
  Future<AirPlayRoute> current() async => const AirPlayUnsupported();

  @override
  Future<void> choose() async {}
}
