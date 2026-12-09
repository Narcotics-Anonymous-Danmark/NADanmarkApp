import 'dart:async';

import 'package:feature_media_player/src/application/airplay_routes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_l10n/na_l10n.dart';

final class DockedAirPlayButton extends ConsumerWidget {
  const DockedAirPlayButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(airPlayRouteProvider)) {
        AirPlayUnsupported() || AirPlayNotRead() => const SizedBox.shrink(),
        AirPlayOutput() => const AirPlayButton(icon: NaIcons.airPlayActive),
        LocalOutput() => const AirPlayButton(icon: NaIcons.airPlay),
      };
}

final class AirPlayButton extends ConsumerWidget {
  const AirPlayButton({required this.icon, super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) => NaMediaButton(
    key: const Key('player-airplay'),
    icon: icon,
    label: NaLabel(AppLocalizations.of(context).playerAirplay),
    size: NaMediaButtonSize.regular,
    availability: NaAvailability.enabled,
    onPressed: () =>
        unawaited(ref.read(airPlayRouteProvider.notifier).choose()),
  );
}
