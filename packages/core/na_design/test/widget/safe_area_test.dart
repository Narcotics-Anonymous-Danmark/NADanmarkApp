@Tags(['widget'])
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('the page frame on a notched device', () {
    testWidgets('the header clears the status bar', (tester) async {
      await _Fixture.openPageFrame(tester: tester);

      expect(
        tester.getSize(find.byType(NaHeaderBar)).height,
        _notchedInsets.top + NaHeaderBar.height,
      );
    });

    testWidgets('the body starts below the header and beside the cutout', (
      tester,
    ) async {
      await _Fixture.openPageFrame(tester: tester);

      expect(
        tester.getTopLeft(find.byKey(_Fixture.content)),
        Offset(_notchedInsets.left, _notchedInsets.top + NaHeaderBar.height),
      );
    });

    testWidgets('the body clears the cutouts and the home indicator', (
      tester,
    ) async {
      await _Fixture.openPageFrame(tester: tester);

      expect(
        tester.widget<ListView>(find.byType(ListView)).padding,
        EdgeInsets.only(
          left: _notchedInsets.left,
          right: _notchedInsets.right,
          bottom: _notchedInsets.bottom,
        ),
      );
    });
  });

  group('the status bar', () {
    testWidgets('is black', (tester) async {
      final fixture = await _Fixture.openHeaderBar(tester: tester);

      expect(fixture.statusBar.statusBarColor, const Color(0xFF000000));
    });

    testWidgets('has light icons', (tester) async {
      final fixture = await _Fixture.openHeaderBar(tester: tester);

      expect(fixture.statusBar.statusBarIconBrightness, Brightness.light);
      expect(fixture.statusBar.statusBarBrightness, Brightness.dark);
    });

    testWidgets('is painted black behind the header', (tester) async {
      final fixture = await _Fixture.openHeaderBar(tester: tester);

      expect(fixture.headerColour, const Color(0xFF000000));
    });
  });

  group('the side menu', () {
    testWidgets('the footer scrolls with the entries', (tester) async {
      await _Fixture.openSideMenu(tester: tester);

      expect(find.text('footer'), findsNothing);
    });

    testWidgets('the entries clear the cutout', (tester) async {
      await _Fixture.openSideMenu(tester: tester);

      expect(
        tester.getTopLeft(find.text('entry 0')).dx,
        greaterThanOrEqualTo(_notchedInsets.left),
      );
    });

    testWidgets('the footer ends above the home indicator', (tester) async {
      final fixture = await _Fixture.openSideMenu(tester: tester);

      await fixture.scrollToTheEnd();

      expect(
        tester.getBottomLeft(find.text('footer')).dy,
        lessThanOrEqualTo(600 - _notchedInsets.bottom - Space.md),
      );
    });

    testWidgets('the footer follows the last entry', (tester) async {
      final fixture = await _Fixture.openSideMenu(tester: tester);

      await fixture.scrollToTheEnd();

      expect(
        tester.getTopLeft(find.text('footer')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('entry 19')).dy),
      );
    });
  });
}

const EdgeInsets _notchedInsets = EdgeInsets.fromLTRB(44, 47, 30, 34);

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  static const Key content = Key('content');

  static const NaHeaderBar _header = NaHeaderBar(
    leading: NaHeaderSpacer(),
    title: 'Hjem',
    trailing: NaHeaderSpacer(),
  );

  final WidgetTester _tester;

  static Future<_Fixture> openPageFrame({required WidgetTester tester}) =>
      _open(
        tester: tester,
        child: const NaPageFrame(
          header: _header,
          body: NaScrollBody(
            children: [SizedBox(key: content, height: 10)],
          ),
          footer: SizedBox.shrink(),
          bottomInset: 0,
        ),
      );

  static Future<_Fixture> openHeaderBar({required WidgetTester tester}) =>
      _open(tester: tester, child: _header);

  static Future<_Fixture> openSideMenu({required WidgetTester tester}) => _open(
    tester: tester,
    child: NaSideMenu(
      title: 'Menu',
      entries: List.generate(
        20,
        (index) => SizedBox(height: 50, child: Text('entry $index')),
      ),
      footer: const Text('footer'),
    ),
  );

  static Future<_Fixture> _open({
    required WidgetTester tester,
    required Widget child,
  }) async {
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: _notchedInsets,
              viewPadding: _notchedInsets,
            ),
            child: child,
          ),
        ),
      ),
    );
    return _Fixture._(tester: tester);
  }

  SystemUiOverlayStyle get statusBar => _tester
      .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      )
      .value;

  Color get headerColour => _tester
      .widget<ColoredBox>(
        find.descendant(
          of: find.byType(NaHeaderBar),
          matching: find.byType(ColoredBox),
        ),
      )
      .color;

  Future<void> scrollToTheEnd() async {
    await _tester.drag(find.byType(ListView), const Offset(0, -2000));
    await _tester.pumpAndSettle();
  }
}
