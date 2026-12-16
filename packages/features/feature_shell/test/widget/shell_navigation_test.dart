@Tags(['widget'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:na_design/na_design.dart';
import 'package:na_l10n/na_l10n.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('menu', () {
    testWidgets('back closes an open menu first', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/home'),
      );
      await fixture.openMenu();

      await fixture.systemBack();

      expect(fixture.menu, NaDrawerVisibility.closed);
    });

    testWidgets('a menu tap navigates', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/home'),
      );
      await fixture.openMenu();

      await fixture.tap(key: _eventsEntry);

      expect(find.text('page events'), findsOneWidget);
    });

    testWidgets('a menu tap closes the menu', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/home'),
      );
      await fixture.openMenu();

      await fixture.tap(key: _eventsEntry);

      expect(fixture.menu, NaDrawerVisibility.closed);
    });

    testWidgets('back from a menu page goes home', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/home'),
      );
      await fixture.openMenu();
      await fixture.tap(key: _eventsEntry);

      await fixture.systemBack();

      expect(find.text('page home'), findsOneWidget);
    });
  });

  group('book pages', () {
    testWidgets('the back button goes back to audiobooks', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/basic-text'),
      );

      await fixture.tap(key: const Key('back-button'));

      expect(find.text('page audiobooks'), findsOneWidget);
    });

    testWidgets('system back goes back to audiobooks', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/how-and-why'),
      );

      await fixture.systemBack();

      expect(find.text('page audiobooks'), findsOneWidget);
    });
  });
}

const Key _eventsEntry = Key('menu-events');

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  final WidgetTester _tester;
  final TestContainer _harness;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required RoutePath location,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: harness.container,
        child: NaTheme(
          data: NaThemeData.light(),
          child: WidgetsApp.router(
            color: NaColors.light.primary,
            routerConfig: _router(location: location),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: supportedLocales,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return _Fixture._(tester: tester, harness: harness);
  }

  static GoRouter _router({required RoutePath location}) => GoRouter(
    initialLocation: location.value,
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            NaShell(location: RoutePath(state.uri.path), child: child),
        routes: [
          ...MenuDestination.values.map(
            (d) => GoRoute(
              path: d.path.value,
              builder: (context, state) => ShellPage(
                title: d.label(l10n: AppLocalizations.of(context)),
                back: const NoBack(),
                footer: const NoFooter(),
                body: Text('page ${d.name}'),
              ),
            ),
          ),
          ...BookRoute.values.map(
            (b) => GoRoute(
              path: b.path.value,
              builder: (context, state) => ShellPage(
                title: b.label(l10n: AppLocalizations.of(context)),
                back: BackTo(parent: MenuDestination.audiobooks.path),
                footer: const NoFooter(),
                body: Text('page ${b.name}'),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  NaDrawerVisibility get menu => _harness.read(menuControllerProvider);

  Future<void> openMenu() => tap(key: const Key('menu-button'));

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> systemBack() async {
    await _tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        const MethodCall('popRoute'),
      ),
      (data) {},
    );
    await _tester.pumpAndSettle();
  }
}
