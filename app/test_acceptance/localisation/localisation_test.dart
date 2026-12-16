@Tags(['acceptance'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

import '../support/pump_app.dart';

void main() {
  group('Requirement: Supported languages and default', () {
    testWidgets('Device locale does not override the default', (tester) async {
      await _Fixture.open(tester: tester, device: _DeviceLocale.englishUs);

      expect(find.text('Narcotics Anonymous Danmark'), findsOneWidget);
    });
  });

  group('Requirement: Immediate switch', () {
    testWidgets('Live switch on Settings', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/settings'),
      );

      await fixture.chooseLanguage(option: const NaLabel('Engelsk'));

      expect(pageText('Settings'), findsOneWidget);
      expect(pageText('First day of week'), findsOneWidget);

      await fixture.openSideMenu();

      expect(inMenu(find.text('Just for today')), findsOneWidget);
    });
  });
}

enum _DeviceLocale { untouched, englishUs }

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _DeviceLocale device = _DeviceLocale.untouched,
    RoutePath location = const RoutePath('/home'),
  }) async {
    switch (device) {
      case _DeviceLocale.untouched:
        break;
      case _DeviceLocale.englishUs:
        tester.platformDispatcher.localesTestValue = const [
          Locale('en', 'US'),
        ];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    }
    final app = await pumpApp(tester: tester, initialLocation: location.value);
    addTearDown(app.dispose);
    return _Fixture._(tester: tester);
  }

  Future<void> chooseLanguage({required NaLabel option}) => chooseOption(
    tester: _tester,
    row: const Key('settings-language'),
    option: option.value,
  );

  Future<void> openSideMenu() => openMenu(_tester);
}
