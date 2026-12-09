import 'dart:async';

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';

final NotifierProvider<GoogleCastSessions, GoogleCastSession>
googleCastSessionProvider = NotifierProvider(GoogleCastSessions.new);

final class GoogleCastSessions extends Notifier<GoogleCastSession> {
  GoogleCastPort get _cast => ref.read(googleCastPortProvider);

  @override
  GoogleCastSession build() {
    final sessions = _cast.sessions.listen(_show);
    ref.onDispose(() => unawaited(sessions.cancel()));
    unawaited(_start());
    return const GoogleCastNotStarted();
  }

  Future<void> choose() => _cast.choose();

  Future<void> _start() async {
    final GoogleCastSession started;
    try {
      started = await _cast.start();
    } on Exception {
      _show(const GoogleCastNoReceivers());
      return;
    }
    switch (state) {
      case GoogleCastNotStarted():
        _show(started);
      case GoogleCastNoReceivers() ||
          GoogleCastReceiversFound() ||
          GoogleCastConnecting() ||
          GoogleCastConnected():
        return;
    }
  }

  void _show(GoogleCastSession session) {
    if (ref.mounted) {
      state = session;
    }
  }
}
