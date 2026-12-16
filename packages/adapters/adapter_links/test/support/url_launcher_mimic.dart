import 'package:flutter/services.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

enum UrlLaunchBehaviour { accepts, refuses, throws }

final class UrlLauncherMimic extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  UrlLauncherMimic({this.behaviour = UrlLaunchBehaviour.accepts});

  final UrlLaunchBehaviour behaviour;
  final List<String> launched = [];
  final List<PreferredLaunchMode> modes = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    modes.add(options.mode);
    return switch (behaviour) {
      UrlLaunchBehaviour.accepts => true,
      UrlLaunchBehaviour.refuses => false,
      UrlLaunchBehaviour.throws => throw PlatformException(code: 'boom'),
    };
  }
}
