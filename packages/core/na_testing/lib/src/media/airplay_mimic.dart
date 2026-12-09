import 'dart:async';

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/src/builders/test_values.dart';

final class AirPlayMimic implements AirPlayPort {
  AirPlayMimic({required this.route});

  AirPlayRoute route;
  CallCount chooses = const CallCount(0);
  final StreamController<AirPlayRoute> _routes =
      StreamController<AirPlayRoute>.broadcast(sync: true);

  @override
  Stream<AirPlayRoute> get routes => _routes.stream;

  @override
  Future<AirPlayRoute> current() async => route;

  @override
  Future<void> choose() async {
    chooses = chooses.next;
  }

  void switchTo({required AirPlayRoute route}) {
    this.route = route;
    _routes.add(route);
  }

  Future<void> dispose() => _routes.close();
}
