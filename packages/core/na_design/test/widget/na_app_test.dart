@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

import '../support/static_router.dart';

void main() {
  group('NaApp', () {
    testWidgets('renders the routed home', (tester) async {
      await _Fixture.open(tester: tester, home: const Text('home'));

      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('renders the routed home under the theme', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        home: const Text('home'),
      );

      expect(
        fixture.themeAt(finder: find.text('home')).colors.primary,
        NaColors.light.primary,
      );
    });

    testWidgets('keeps the text of the home', (tester) async {
      await _Fixture.open(tester: tester, home: const Text('styled'));

      expect(tester.widget<Text>(find.text('styled')).data, 'styled');
    });

    testWidgets('applies the body text style by default', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        home: const Text('styled'),
      );

      expect(
        fixture.textStyleAt(finder: find.text('styled')).fontSize,
        NaThemeData.light().typography.body.fontSize,
      );
    });
  });
}

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required Widget home,
  }) async {
    await tester.pumpWidget(
      NaApp(
        title: 'NA Danmark',
        theme: NaThemeData.light(),
        routerConfig: aStaticRouter(home: home),
        localizationsDelegates: const [DefaultWidgetsLocalizations.delegate],
        supportedLocales: const [Locale('da'), Locale('en')],
        locale: const Locale('da'),
      ),
    );
    await tester.pumpAndSettle();
    return _Fixture._(tester: tester);
  }

  NaThemeData themeAt({required Finder finder}) =>
      NaTheme.of(_tester.element(finder));

  TextStyle textStyleAt({required Finder finder}) =>
      DefaultTextStyle.of(_tester.element(finder)).style;
}
