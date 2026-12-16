@Tags(['unit'])
library;

import 'package:adapter_links/adapter_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/url_launcher_mimic.dart';

void main() {
  group('open', () {
    test('reports the launcher verdict', () async {
      final fixture = _Fixture();

      expect(await fixture.links.open(uri: _mail), LinkOpening.opened);
    });

    test('launches the uri', () async {
      final fixture = _Fixture();

      await fixture.links.open(uri: _mail);

      expect(fixture.launched, [_mail.toString()]);
    });

    test('launches in an external application', () async {
      final fixture = _Fixture();

      await fixture.links.open(uri: _mail);

      expect(fixture.modes, [PreferredLaunchMode.externalApplication]);
    });

    test('a refused launch reads as refused', () async {
      final fixture = _Fixture(launch: UrlLaunchBehaviour.refuses);

      expect(await fixture.links.open(uri: _web), LinkOpening.refused);
    });

    test('a platform error reads as refused', () async {
      final fixture = _Fixture(launch: UrlLaunchBehaviour.throws);

      expect(await fixture.links.open(uri: _web), LinkOpening.refused);
    });
  });

  group('openInApp', () {
    test('reports the launcher verdict', () async {
      final fixture = _Fixture();

      expect(await fixture.links.openInApp(uri: _event), LinkOpening.opened);
    });

    test('launches the uri', () async {
      final fixture = _Fixture();

      await fixture.links.openInApp(uri: _event);

      expect(fixture.launched, [_event.toString()]);
    });

    test('launches in the in-app browser view', () async {
      final fixture = _Fixture();

      await fixture.links.openInApp(uri: _event);

      expect(fixture.modes, [PreferredLaunchMode.inAppBrowserView]);
    });
  });

  group('linksOverrides', () {
    test('binds the port', () {
      final container = ProviderContainer(overrides: linksOverrides());
      addTearDown(container.dispose);

      expect(
        container.read(externalLinksPortProvider),
        isA<UrlLauncherLinks>(),
      );
    });
  });
}

final Uri _mail = Uri.parse('mailto:app@nadanmark.dk');
final Uri _event = Uri.parse('https://nadanmark.dk/event/x');
final Uri _web = Uri.parse('https://na.org/');

final class _Fixture {
  factory _Fixture({UrlLaunchBehaviour launch = UrlLaunchBehaviour.accepts}) {
    TestWidgetsFlutterBinding.ensureInitialized();
    final launcher = UrlLauncherMimic(behaviour: launch);
    UrlLauncherPlatform.instance = launcher;
    return _Fixture._(launcher: launcher);
  }

  const _Fixture._({required UrlLauncherMimic launcher}) : _launcher = launcher;

  final UrlLauncherMimic _launcher;

  UrlLauncherLinks get links => const UrlLauncherLinks();

  List<String> get launched => _launcher.launched;

  List<PreferredLaunchMode> get modes => _launcher.modes;
}
