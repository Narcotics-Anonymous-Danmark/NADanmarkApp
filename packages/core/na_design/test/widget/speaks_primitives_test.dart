@Tags(['widget'])
library;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

import '../support/framed.dart';

void main() {
  setUpAll(loadNaFonts);

  group('NaToggleChip and NaChipStrip', () {
    testWidgets('selected chips are filled', (tester) async {
      await _Fixture.openChips(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'toggle_chips');
      await expectAccessible(tester);
    });

    testWidgets('chips report taps', (tester) async {
      final fixture = await _Fixture.openChips(tester: tester);

      await tester.tap(find.text('KOKNA'));

      expect(fixture.taps, const [NaLabel('KOKNA')]);
    });

    testWidgets('a selected chip is announced as selected', (tester) async {
      await _Fixture.openChips(tester: tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('KOKNA')),
        matchesSemantics(
          label: 'KOKNA',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
    });
  });

  group('NaMessageBlock, NaSkeletonRow and NaToolbarButton', () {
    testWidgets('a message with a button', (tester) async {
      await _Fixture.openMessageWithButton(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'message_block');
      await expectAccessible(tester);
    });

    testWidgets('the message button reports taps', (tester) async {
      final fixture = await _Fixture.openMessageWithButton(tester: tester);

      await tester.tap(find.text('TRY AGAIN'));

      expect(fixture.taps, const [NaLabel('retry')]);
    });

    testWidgets('a message without a button', (tester) async {
      await _Fixture.openMessageWithoutButton(tester: tester);

      expect(find.byType(NaButton), findsNothing);
    });

    testWidgets('skeleton rows and a toolbar button', (tester) async {
      await _Fixture.openSkeletonToolbar(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'skeleton_toolbar');
      await expectAccessible(tester);
    });

    testWidgets('the toolbar button reports taps', (tester) async {
      final fixture = await _Fixture.openSkeletonToolbar(tester: tester);

      await tester.tap(find.text('Filters'));

      expect(fixture.taps, const [NaLabel('filters')]);
    });
  });

  group('NaSearchField', () {
    testWidgets('shows the placeholder while empty', (tester) async {
      await _Fixture.openSearch(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'search_field_empty');
      await expectAccessible(tester);
    });

    testWidgets('reports what is typed', (tester) async {
      final fixture = await _Fixture.openSearch(tester: tester);

      await fixture.type(text: const NaInputText('kokna'));

      expect(fixture.searchText, const NaInputText('kokna'));
    });

    testWidgets('hides the placeholder once something is typed', (
      tester,
    ) async {
      final fixture = await _Fixture.openSearch(tester: tester);

      await fixture.type(text: const NaInputText('kokna'));

      expect(find.text(_placeholder.value), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'search_field_text');
    });

    testWidgets('clear empties the field and reports it', (tester) async {
      final fixture = await _Fixture.openSearch(tester: tester);
      await fixture.type(text: const NaInputText('kokna'));

      await tester.tap(find.byKey(_clear));
      await tester.pump();

      expect(fixture.searchText, const NaInputText(''));
    });

    testWidgets('clear hides itself', (tester) async {
      final fixture = await _Fixture.openSearch(tester: tester);
      await fixture.type(text: const NaInputText('kokna'));

      await tester.tap(find.byKey(_clear));
      await tester.pump();

      expect(find.byKey(_clear), findsNothing);
    });

    testWidgets('a new text from outside replaces the typed one', (
      tester,
    ) async {
      final fixture = await _Fixture.openSearch(tester: tester);
      await fixture.type(text: const NaInputText('kokna'));

      await fixture.replaceFromOutside(text: const NaInputText(''));

      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '',
      );
      expect(find.text(_placeholder.value), findsOne);
    });

    testWidgets('submitting drops the focus', (tester) async {
      await _Fixture.openSearch(tester: tester);

      await tester.showKeyboard(find.byType(EditableText));
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isFalse,
      );
    });
  });

  group('NaSwipeActions', () {
    testWidgets('a swipe reveals the action', (tester) async {
      final fixture = await _Fixture.openSwipe(tester: tester);

      await fixture.swipeRow(by: const Offset(-200, 0));

      await expectGolden(finder: goldenTarget, name: 'swipe_open');
    });

    testWidgets('a tap on the revealed action runs it', (tester) async {
      final fixture = await _Fixture.openSwipe(tester: tester);
      await fixture.swipeRow(by: const Offset(-200, 0));

      await tester.tap(find.text(_removeAction.value));
      await tester.pumpAndSettle();

      expect(fixture.taps, const [_removeAction]);
    });

    testWidgets('a short swipe snaps back', (tester) async {
      final fixture = await _Fixture.openSwipe(tester: tester);

      await fixture.swipeRow(by: const Offset(-30, 0));
      await tester.tap(find.byKey(_row));

      expect(fixture.taps, const [_rowTap]);
    });

    testWidgets('a tap on an open row closes it', (tester) async {
      final fixture = await _Fixture.openSwipe(tester: tester);
      await fixture.swipeRow(by: const Offset(-200, 0));

      await fixture.tapSwipeCentre();

      expect(fixture.taps, isEmpty);
    });

    testWidgets('a closed row reports taps again', (tester) async {
      final fixture = await _Fixture.openSwipe(tester: tester);
      await fixture.swipeRow(by: const Offset(-200, 0));
      await fixture.tapSwipeCentre();

      await tester.tap(find.byKey(_row));

      expect(fixture.taps, const [_rowTap]);
    });

    testWidgets('screen readers reach the action without swiping', (
      tester,
    ) async {
      final fixture = await _Fixture.openSwipe(tester: tester);

      tester.semantics.customAction(
        find.semantics.byAction(SemanticsAction.customAction),
        CustomSemanticsAction(label: _removeAction.value),
      );
      await tester.pumpAndSettle();

      expect(fixture.taps, const [_removeAction]);
    });
  });

  group('NaPullToRefresh', () {
    testWidgets('pulling far enough at the top refreshes once', (
      tester,
    ) async {
      final fixture = await _Fixture.openRefresh(tester: tester);

      await fixture.dragList(by: const Offset(0, 500));

      expect(fixture.taps, const [NaLabel('refresh')]);
    });

    testWidgets('a short pull does not refresh', (tester) async {
      final fixture = await _Fixture.openRefresh(tester: tester);

      await fixture.dragList(by: const Offset(0, 60));

      expect(fixture.taps, isEmpty);
    });

    testWidgets('a scroll does not refresh', (tester) async {
      final fixture = await _Fixture.openRefresh(tester: tester);

      await fixture.dragList(by: const Offset(0, -300));

      expect(fixture.taps, isEmpty);
    });

    testWidgets('while busy it shows a spinner', (tester) async {
      await _Fixture.openRefresh(tester: tester, activity: NaActivity.busy);

      expect(find.byKey(const Key('na-refreshing')), findsOneWidget);
    });

    testWidgets('while busy it ignores pulls', (tester) async {
      final fixture = await _Fixture.openRefresh(
        tester: tester,
        activity: NaActivity.busy,
      );

      await tester.drag(find.byKey(_list), const Offset(0, 500));
      await tester.pump(const Duration(seconds: 1));

      expect(fixture.taps, isEmpty);
    });
  });
}

const NaLabel _placeholder = NaLabel('Search name, convention, city, year …');

const NaLabel _removeAction = NaLabel('Remove from list');

const NaLabel _rowTap = NaLabel('row');

const Key _clear = Key('na-search-clear');

const Key _row = Key('row');

const Key _list = Key('list');

final class _Fixture {
  factory _Fixture._create({required WidgetTester tester}) {
    final searchText = ValueNotifier(const NaInputText(''));
    addTearDown(searchText.dispose);
    return _Fixture._(tester: tester, searchText: searchText, taps: []);
  }

  const _Fixture._({
    required WidgetTester tester,
    required ValueNotifier<NaInputText> searchText,
    required List<NaLabel> taps,
  }) : _tester = tester,
       _searchText = searchText,
       _taps = taps;

  final WidgetTester _tester;
  final ValueNotifier<NaInputText> _searchText;
  final List<NaLabel> _taps;

  static Future<_Fixture> openChips({required WidgetTester tester}) async {
    final fixture = _Fixture._create(tester: tester);
    await pumpFramed(
      tester,
      NaChipStrip(
        chips: [
          NaToggleChip(
            label: const NaLabel('All'),
            selection: NaSelection.unselected,
            onTap: fixture._tapOf(label: const NaLabel('All')),
          ),
          NaToggleChip(
            label: const NaLabel('KOKNA'),
            selection: NaSelection.selected,
            onTap: fixture._tapOf(label: const NaLabel('KOKNA')),
          ),
          NaToggleChip(
            label: const NaLabel('Konvent-camp Skanderborg'),
            selection: NaSelection.unselected,
            onTap: fixture._tapOf(label: const NaLabel('camp')),
          ),
        ],
      ),
    );
    return fixture;
  }

  static Future<_Fixture> openMessageWithButton({
    required WidgetTester tester,
  }) async {
    final fixture = _Fixture._create(tester: tester);
    await pumpFramed(
      tester,
      NaMessageBlock(
        title: const NaLabel('Could not load the speaks'),
        body: const NaLabel('Check your internet connection and try again.'),
        action: NaMessageButton(
          label: const NaLabel('Try again'),
          onPressed: fixture._tapOf(label: const NaLabel('retry')),
        ),
      ),
    );
    return fixture;
  }

  static Future<_Fixture> openMessageWithoutButton({
    required WidgetTester tester,
  }) async {
    final fixture = _Fixture._create(tester: tester);
    await pumpFramed(
      tester,
      const NaMessageBlock(
        title: NaLabel('No speaks found'),
        body: NaLabel('Try another search word, or reset the filters.'),
        action: NoMessageAction(),
      ),
    );
    return fixture;
  }

  static Future<_Fixture> openSkeletonToolbar({
    required WidgetTester tester,
  }) async {
    final fixture = _Fixture._create(tester: tester);
    await pumpFramed(
      tester,
      Column(
        children: [
          const NaSkeletonRow(),
          const NaSkeletonRow(),
          NaToolbarButton(
            icon: NaIcons.funnel,
            label: const NaLabel('Filters'),
            semanticLabel: const NaLabel('Filters'),
            onPressed: fixture._tapOf(label: const NaLabel('filters')),
          ),
        ],
      ),
    );
    return fixture;
  }

  static Future<_Fixture> openSearch({required WidgetTester tester}) async {
    final fixture = _Fixture._create(tester: tester);
    await fixture._pumpMedia(
      child: ValueListenableBuilder<NaInputText>(
        valueListenable: fixture._searchText,
        builder: (context, value, child) => NaSearchField(
          text: value,
          placeholder: _placeholder,
          clearLabel: const NaLabel('Clear'),
          onChanged: (typed) => fixture._searchText.value = typed,
        ),
      ),
    );
    return fixture;
  }

  static Future<_Fixture> openSwipe({required WidgetTester tester}) async {
    final fixture = _Fixture._create(tester: tester);
    await fixture._pumpMedia(
      child: NaSwipeActions(
        actionLabel: _removeAction,
        onAction: fixture._tapOf(label: _removeAction),
        child: GestureDetector(
          key: _row,
          onTap: fixture._tapOf(label: _rowTap),
          child: const NaListBlock(child: Text('A speak row')),
        ),
      ),
    );
    return fixture;
  }

  static Future<_Fixture> openRefresh({
    required WidgetTester tester,
    NaActivity activity = NaActivity.idle,
  }) async {
    final fixture = _Fixture._create(tester: tester);
    await fixture._pumpMedia(
      child: SizedBox(
        height: 400,
        child: NaPullToRefresh(
          activity: activity,
          busyLabel: const NaLabel('Loading'),
          onRefresh: fixture._tapOf(label: const NaLabel('refresh')),
          child: ListView(
            key: _list,
            physics: NaPullToRefresh.physics,
            children: [
              for (final row in List.generate(20, (index) => index))
                NaListBlock(child: Text('Row $row')),
            ],
          ),
        ),
      ),
    );
    return fixture;
  }

  List<NaLabel> get taps => _taps;

  NaInputText get searchText => _searchText.value;

  Future<void> type({required NaInputText text}) async {
    await _tester.enterText(find.byType(EditableText), text.value);
    await _tester.pump();
  }

  Future<void> replaceFromOutside({required NaInputText text}) async {
    _searchText.value = text;
    await _tester.pump();
  }

  Future<void> swipeRow({required Offset by}) async {
    await _tester.drag(find.byKey(_row), by);
    await _tester.pumpAndSettle();
  }

  Future<void> tapSwipeCentre() async {
    await _tester.tapAt(_tester.getCenter(find.byType(NaSwipeActions)));
    await _tester.pumpAndSettle();
  }

  Future<void> dragList({required Offset by}) async {
    await _tester.drag(find.byKey(_list), by);
    await _tester.pumpAndSettle();
  }

  VoidCallback _tapOf({required NaLabel label}) =>
      () => _taps.add(label);

  Future<void> _pumpMedia({required Widget child}) => pumpFramed(
    _tester,
    MediaQuery(data: const MediaQueryData(), child: child),
  );
}
