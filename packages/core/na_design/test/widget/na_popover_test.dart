@Tags(['widget'])
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('content', () {
    testWidgets('shows its title and content', (tester) async {
      await _Fixture.open(tester: tester);

      expect(find.text('Mødeformater'), findsOneWidget);
      expect(find.text('Åben Møde'), findsOneWidget);
    });

    testWidgets('stays within the width limit', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.size.width, lessThanOrEqualTo(NaPopover.maxWidth));
    });

    testWidgets('stays within the height limit', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(
        fixture.size.height,
        lessThanOrEqualTo(fixture.screen.height * 0.7),
      );
    });
  });

  group('closing', () {
    testWidgets('closes on the close button', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tapClose();

      expect(_popover, findsNothing);
    });

    testWidgets('closes on the barrier', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tapBarrier();

      expect(_popover, findsNothing);
    });

    testWidgets('closes on system back', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pressSystemBack();

      expect(_popover, findsNothing);
      expect(find.text('OPEN'), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('the close button is labelled for assistive technology', (
      tester,
    ) async {
      await _Fixture.open(tester: tester);

      expect(
        tester.getSemantics(find.byKey(_close)),
        matchesSemantics(label: 'Luk', isButton: true, hasTapAction: true),
      );
    });
  });
}

const Key _popoverKey = Key('popover');

const Key _close = Key('popover-close');

final Finder _popover = find.byKey(_popoverKey);

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  final WidgetTester _tester;

  static Future<_Fixture> open({required WidgetTester tester}) async {
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: WidgetsApp(
          color: const Color(0xFF000000),
          onGenerateRoute: (settings) => PageRouteBuilder<void>(
            settings: settings,
            pageBuilder: (context, animation, secondaryAnimation) => Center(
              child: NaButton(
                label: 'Open',
                onPressed: () => showNaPopover(
                  context: context,
                  popoverKey: _popoverKey,
                  closeKey: _close,
                  title: 'Mødeformater',
                  closeLabel: 'Luk',
                  child: const Text('Åben Møde'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    return _Fixture._(tester: tester);
  }

  Size get size => _tester.getSize(
    find.descendant(of: _popover, matching: find.byType(DecoratedBox)).first,
  );

  Size get screen => _tester.view.physicalSize / _tester.view.devicePixelRatio;

  Future<void> tapClose() async {
    await _tester.tap(find.byKey(_close));
    await _tester.pumpAndSettle();
  }

  Future<void> tapBarrier() async {
    await _tester.tapAt(const Offset(5, 5));
    await _tester.pumpAndSettle();
  }

  Future<void> pressSystemBack() async {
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
