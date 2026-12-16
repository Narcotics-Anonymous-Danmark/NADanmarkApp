@Tags(['widget'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('home', () {
    testWidgets('the home page', (tester) async {
      await _Fixture.open(tester: tester, screen: _Screen.home);

      await expectGolden(finder: goldenTarget, name: 'home_page');
      await expectAccessible(tester);
    });
  });

  group('menu', () {
    testWidgets('the shell with the menu open', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.settingsShell,
      );

      await fixture.openMenu();

      await expectGolden(finder: goldenTarget, name: 'shell_menu_open');
      await expectTapTargetsAccessible(tester);
    });
  });
}

enum _Screen { home, settingsShell }

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Screen screen,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    switch (screen) {
      case _Screen.home:
        break;
      case _Screen.settingsShell:
        tester.view.physicalSize = const Size(1200, 2400);
        addTearDown(tester.view.resetPhysicalSize);
    }
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: switch (screen) {
        _Screen.home => goldenFrame(
          child: const SizedBox(
            height: 480,
            child: ShellPage(
              title: 'Hjem',
              back: NoBack(),
              footer: NoFooter(),
              body: HomeBody(
                cards: [NaCard(child: NaCardTitle(text: 'Dagens tekst'))],
              ),
            ),
          ),
        ),
        _Screen.settingsShell => goldenFrame(
          width: 400,
          child: SizedBox(
            height: 780,
            child: NaShell(
              location: MenuDestination.settings.path,
              child: const ShellPage(
                title: 'Indstillinger',
                back: NoBack(),
                footer: NoFooter(),
                body: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      },
    );
    return _Fixture._(tester: tester);
  }

  Future<void> openMenu() async {
    await _tester.tap(find.byKey(const Key('menu-button')));
    await _tester.pumpAndSettle();
  }
}
