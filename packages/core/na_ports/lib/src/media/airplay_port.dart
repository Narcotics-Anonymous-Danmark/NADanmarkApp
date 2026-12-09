import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/src/unbound_port.dart';
import 'package:riverpod/riverpod.dart';

abstract interface class AirPlayPort {
  Stream<AirPlayRoute> get routes;

  Future<AirPlayRoute> current();

  Future<void> choose();
}

final Provider<AirPlayPort> airPlayPortProvider = unboundPort(
  portName: 'AirPlayPort',
);
