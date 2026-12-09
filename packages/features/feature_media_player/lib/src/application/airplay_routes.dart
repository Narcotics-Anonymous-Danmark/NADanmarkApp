import 'dart:async';

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';

final NotifierProvider<AirPlayRoutes, AirPlayRoute> airPlayRouteProvider =
    NotifierProvider(AirPlayRoutes.new);

final class AirPlayRoutes extends Notifier<AirPlayRoute> {
  AirPlayPort get _airPlay => ref.read(airPlayPortProvider);

  @override
  AirPlayRoute build() {
    final routes = _airPlay.routes.listen(_show);
    ref.onDispose(() => unawaited(routes.cancel()));
    unawaited(_read());
    return const AirPlayNotRead();
  }

  Future<void> choose() => _airPlay.choose();

  Future<void> _read() async {
    final current = await _airPlay.current();
    switch (state) {
      case AirPlayNotRead():
        _show(current);
      case AirPlayUnsupported() || LocalOutput() || AirPlayOutput():
        return;
    }
  }

  void _show(AirPlayRoute route) {
    if (ref.mounted) {
      state = route;
    }
  }
}
