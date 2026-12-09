import 'dart:async';

import 'package:feature_media_player/src/application/google_cast_sessions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_l10n/na_l10n.dart';

final class DockedGoogleCastButton extends ConsumerWidget {
  const DockedGoogleCastButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(googleCastSessionProvider)) {
        GoogleCastNotStarted() ||
        GoogleCastNoReceivers() => const SizedBox.shrink(),
        GoogleCastReceiversFound() => const GoogleCastButton(
          glyph: NaGoogleCastGlyph.disconnected,
        ),
        GoogleCastConnecting() => const GoogleCastButton(
          glyph: NaGoogleCastGlyph.connecting,
        ),
        GoogleCastConnected() => const GoogleCastButton(
          glyph: NaGoogleCastGlyph.connected,
        ),
      };
}

final class GoogleCastButton extends ConsumerWidget {
  const GoogleCastButton({required this.glyph, super.key});

  final NaGoogleCastGlyph glyph;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return NaGoogleCastButton(
      key: const Key('player-google-cast'),
      glyph: glyph,
      label: NaLabel(switch (glyph) {
        NaGoogleCastGlyph.disconnected => l10n.playerGoogleCast,
        NaGoogleCastGlyph.connecting => l10n.playerConnectingToGoogleCast,
        NaGoogleCastGlyph.connected => l10n.playerGoogleCastConnected,
      }),
      onPressed: () =>
          unawaited(ref.read(googleCastSessionProvider.notifier).choose()),
    );
  }
}
