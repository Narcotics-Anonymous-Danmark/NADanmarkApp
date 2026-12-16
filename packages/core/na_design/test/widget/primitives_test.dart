@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('tappable controls', () {
    testWidgets('the button shows its label in capitals', (tester) async {
      await _Fixture.openControls(tester: tester);

      expect(find.text('SEND'), findsOneWidget);
    });

    testWidgets('the button reports taps', (tester) async {
      final fixture = await _Fixture.openControls(tester: tester);

      await fixture.tap(control: _Tap.button);

      expect(fixture.tapped, [_Tap.button]);
    });

    testWidgets('the icon button reports taps', (tester) async {
      final fixture = await _Fixture.openControls(tester: tester);

      await fixture.tap(control: _Tap.iconButton);

      expect(fixture.tapped, [_Tap.iconButton]);
    });

    testWidgets('the list row reports taps', (tester) async {
      final fixture = await _Fixture.openControls(tester: tester);

      await fixture.tap(control: _Tap.listRow);

      expect(fixture.tapped, [_Tap.listRow]);
    });

    testWidgets('the menu tile reports taps', (tester) async {
      final fixture = await _Fixture.openControls(tester: tester);

      await fixture.tap(control: _Tap.menuTile);

      expect(fixture.tapped, [_Tap.menuTile]);
    });
  });

  group('the option dialog', () {
    testWidgets('returns the pick', (tester) async {
      final fixture = await _Fixture.openOptionDialog(tester: tester);

      await fixture.tapText(text: const NaLabel('Two'));

      expect(
        fixture.choice,
        isA<NaOptionPicked<int>>().having((c) => c.value, 'value', 2),
      );
    });

    testWidgets('returns a cancellation', (tester) async {
      final fixture = await _Fixture.openOptionDialog(tester: tester);

      await fixture.tapText(text: const NaLabel('Cancel'));

      expect(fixture.choice, isA<NaOptionCancelled<int>>());
    });
  });

  group('the slider', () {
    testWidgets('reports a tap at the end', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      await fixture.tapSliderEnd();

      expect(fixture.ends, [50]);
    });

    testWidgets('reports drags while dragging', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      await fixture.dragSliderToTheStart();

      expect(fixture.changes.last, 5);
    });

    testWidgets('reports the end of a drag', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      await fixture.dragSliderToTheStart();

      expect(fixture.ends.last, 5);
    });

    testWidgets('exposes its value as a semantic step', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      await fixture.dragSliderToTheStart();

      expect(tester.getSemantics(find.byType(NaSlider)).value, '5');
    });
  });

  group('the open drawer layout', () {
    testWidgets('renders the drawer', (tester) async {
      await _Fixture.openOpenDrawer(tester: tester);

      expect(find.text('entry'), findsOneWidget);
    });

    testWidgets('renders the error state', (tester) async {
      await _Fixture.openOpenDrawer(tester: tester);

      expect(find.text('Nope'), findsOneWidget);
    });

    testWidgets('clips the fade clip to its height', (tester) async {
      await _Fixture.openOpenDrawer(tester: tester);

      expect(tester.getSize(find.byType(NaFadeClip)).height, 40);
    });

    testWidgets('a tap outside the drawer dismisses it', (tester) async {
      final fixture = await _Fixture.openOpenDrawer(tester: tester);

      await tester.tapAt(const Offset(700, 500));

      expect(fixture.tapped, [_Tap.scrim]);
    });
  });

  group('the closed drawer layout', () {
    testWidgets('renders the page', (tester) async {
      await _Fixture.openClosedDrawer(tester: tester);

      expect(find.text('Card'), findsOneWidget);
    });
  });
}

enum _Tap { button, iconButton, listRow, menuTile, scrim }

final class _Fixture {
  factory _Fixture._empty({required WidgetTester tester}) => _Fixture._(
    tester: tester,
    tapped: [],
    choices: [],
    changes: [],
    ends: [],
  );

  const _Fixture._({
    required WidgetTester tester,
    required List<_Tap> tapped,
    required List<NaOptionChoice<int>> choices,
    required List<int> changes,
    required List<int> ends,
  }) : _tester = tester,
       _tapped = tapped,
       _choices = choices,
       _changes = changes,
       _ends = ends;

  final WidgetTester _tester;
  final List<_Tap> _tapped;
  final List<NaOptionChoice<int>> _choices;
  final List<int> _changes;
  final List<int> _ends;

  static Future<_Fixture> openControls({required WidgetTester tester}) {
    final fixture = _Fixture._empty(tester: tester);
    return fixture._pump(
      child: Column(
        children: [
          NaButton(
            label: 'Send',
            onPressed: () => fixture._tapped.add(_Tap.button),
          ),
          NaIconButton(
            icon: NaIcons.menu,
            label: 'Menu',
            tone: NaTone.neutral,
            onPressed: () => fixture._tapped.add(_Tap.iconButton),
          ),
          NaListRow(
            label: 'Sprog',
            value: 'Dansk',
            onTap: () => fixture._tapped.add(_Tap.listRow),
          ),
          NaMenuTile(
            icon: NaIcons.home,
            label: 'Hjem',
            selected: NaSelection.selected,
            onTap: () => fixture._tapped.add(_Tap.menuTile),
          ),
        ],
      ),
    );
  }

  static Future<_Fixture> openOptionDialog({
    required WidgetTester tester,
  }) async {
    final fixture = _Fixture._empty(tester: tester);
    await fixture._pump(
      child: WidgetsApp(
        color: const Color(0xFF000000),
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) => Center(
            child: NaButton(
              label: 'Open',
              onPressed: () async => fixture._choices.add(
                await showNaOptionDialog<int>(
                  context: context,
                  title: 'Pick',
                  options: const [
                    NaOption(value: 1, label: 'One'),
                    NaOption(value: 2, label: 'Two'),
                  ],
                  selected: 1,
                  cancelLabel: 'Cancel',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await fixture.tapText(text: const NaLabel('OPEN'));
    return fixture;
  }

  static Future<_Fixture> openSlider({required WidgetTester tester}) {
    final fixture = _Fixture._empty(tester: tester);
    return fixture._pump(
      child: Center(
        child: SizedBox(
          width: 224,
          child: NaSlider(
            value: 15,
            min: 5,
            max: 50,
            label: 'Radius',
            onChanged: fixture._changes.add,
            onChangeEnd: fixture._ends.add,
          ),
        ),
      ),
    );
  }

  static Future<_Fixture> openOpenDrawer({
    required WidgetTester tester,
  }) async {
    final fixture = _Fixture._empty(tester: tester);
    await fixture._pump(
      child: NaDrawerLayout(
        visibility: NaDrawerVisibility.open,
        drawer: const NaSideMenu(
          title: 'Menu',
          entries: [Text('entry')],
          footer: Text('footer'),
        ),
        body: const Column(
          children: [
            NaIndeterminateBar(statusText: 'Loading'),
            NaErrorState(message: 'Nope'),
            NaFadeClip(maxHeight: 40, child: SizedBox(height: 200)),
            NaHeaderBar(
              leading: NaHeaderSpacer(),
              title: 'Title',
              trailing: NaHeaderSpacer(),
            ),
          ],
        ),
        onDismiss: () => fixture._tapped.add(_Tap.scrim),
        dismissLabel: 'Close',
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    return fixture;
  }

  static Future<_Fixture> openClosedDrawer({
    required WidgetTester tester,
  }) async {
    final fixture = _Fixture._empty(tester: tester);
    await fixture._pump(
      child: NaDrawerLayout(
        visibility: NaDrawerVisibility.closed,
        drawer: const SizedBox(),
        body: const NaPageFrame(
          header: SizedBox(),
          body: NaScrollBody(
            children: [NaCard(child: NaCardTitle(text: 'Card'))],
          ),
          footer: SizedBox.shrink(),
          bottomInset: 0,
        ),
        onDismiss: () => fixture._tapped.add(_Tap.scrim),
        dismissLabel: 'Close',
      ),
    );
    await tester.pumpAndSettle();
    return fixture;
  }

  List<_Tap> get tapped => _tapped;

  NaOptionChoice<int> get choice => _choices.single;

  List<int> get changes => _changes;

  List<int> get ends => _ends;

  Rect get _slider => _tester.getRect(find.byType(NaSlider));

  Future<void> tap({required _Tap control}) => _tester.tap(switch (control) {
    _Tap.button => find.text('SEND'),
    _Tap.iconButton => find.byType(NaIconButton),
    _Tap.listRow => find.text('Sprog'),
    _Tap.menuTile => find.text('Hjem'),
    _Tap.scrim => find.byType(NaDrawerLayout),
  });

  Future<void> tapText({required NaLabel text}) async {
    await _tester.tap(find.text(text.value));
    await _tester.pumpAndSettle();
  }

  Future<void> tapSliderEnd() async {
    await _tester.tapAt(Offset(_slider.right - 12, _slider.center.dy));
    await _tester.pump();
  }

  Future<void> dragSliderToTheStart() async {
    final gesture = await _tester.startGesture(
      Offset(_slider.right - 12, _slider.center.dy),
    );
    await gesture.moveTo(Offset(_slider.left + 12, _slider.center.dy));
    await gesture.up();
    await _tester.pump();
  }

  Future<_Fixture> _pump({required Widget child}) async {
    await _tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: Directionality(textDirection: TextDirection.ltr, child: child),
      ),
    );
    return this;
  }
}
