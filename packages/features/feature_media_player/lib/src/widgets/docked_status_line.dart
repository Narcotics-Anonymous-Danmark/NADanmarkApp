import 'package:feature_media_player/src/application/google_cast_sessions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_l10n/na_l10n.dart';

final class DockedStatusLine extends ConsumerWidget {
  const DockedStatusLine({required this.playlist, super.key});

  final PlaylistTitle playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = switch (ref.watch(googleCastSessionProvider)) {
      GoogleCastConnected(receiver: NamedReceiver(:final name)) =>
        l10n.playerPlayingOn(name.text),
      GoogleCastConnected(receiver: UnnamedReceiver()) => l10n.playerPlayingOn(
        l10n.playerGoogleCastDevice,
      ),
      GoogleCastConnecting() => l10n.playerConnectingToGoogleCast,
      GoogleCastNotStarted() ||
      GoogleCastNoReceivers() ||
      GoogleCastReceiversFound() => playlist.text,
    };
    return Text(
      text,
      key: const Key('docked-player-playlist'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: NaTheme.of(context).typography.caption,
    );
  }
}
