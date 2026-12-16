@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('chips and badges', () {
    testWidgets('a danger chip takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.danger,
      );

      expect(
        fixture.colourOf(finder: _chip),
        fixture.colourFor(tone: NaChipTone.danger),
      );
    });

    testWidgets('a danger badge takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.danger,
      );

      expect(
        fixture.colourOf(finder: _badge),
        fixture.colourFor(tone: NaChipTone.danger),
      );
    });

    testWidgets('a language chip takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.language,
      );

      expect(
        fixture.colourOf(finder: _chip),
        fixture.colourFor(tone: NaChipTone.language),
      );
    });

    testWidgets('a language badge takes the colour of its tone', (
      tester,
    ) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.language,
      );

      expect(
        fixture.colourOf(finder: _badge),
        fixture.colourFor(tone: NaChipTone.language),
      );
    });

    testWidgets('a primary chip takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.primary,
      );

      expect(
        fixture.colourOf(finder: _chip),
        fixture.colourFor(tone: NaChipTone.primary),
      );
    });

    testWidgets('a primary badge takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.primary,
      );

      expect(
        fixture.colourOf(finder: _badge),
        fixture.colourFor(tone: NaChipTone.primary),
      );
    });

    testWidgets('a dark chip takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.dark,
      );

      expect(
        fixture.colourOf(finder: _chip),
        fixture.colourFor(tone: NaChipTone.dark),
      );
    });

    testWidgets('a dark badge takes the colour of its tone', (tester) async {
      final fixture = await _Fixture.openChips(
        tester: tester,
        tone: NaChipTone.dark,
      );

      expect(
        fixture.colourOf(finder: _badge),
        fixture.colourFor(tone: NaChipTone.dark),
      );
    });

    testWidgets('a chip shows its label', (tester) async {
      await _Fixture.openChips(tester: tester, tone: NaChipTone.dark);

      expect(find.text('Åben'), findsOneWidget);
    });

    testWidgets('a badge is at least its minimum width', (tester) async {
      await _Fixture.openChips(tester: tester, tone: NaChipTone.dark);

      expect(
        tester.getSize(_badge).width,
        greaterThanOrEqualTo(NaBadge.minWidth),
      );
    });
  });

  group('the section header', () {
    testWidgets('a highlighted header uses the secondary colour', (
      tester,
    ) async {
      final fixture = await _Fixture.openSectionHeader(
        tester: tester,
        tone: NaSectionTone.highlighted,
        expansion: NaExpansion.collapsed,
      );

      expect(fixture.textColourOf(text: _monday), NaColors.light.secondary);
    });

    testWidgets('a normal header uses the primary colour', (tester) async {
      final fixture = await _Fixture.openSectionHeader(
        tester: tester,
        tone: NaSectionTone.normal,
        expansion: NaExpansion.expanded,
      );

      expect(fixture.textColourOf(text: _monday), NaColors.light.primary);
    });

    testWidgets('a collapsed header offers to expand', (tester) async {
      await _Fixture.openSectionHeader(
        tester: tester,
        tone: NaSectionTone.highlighted,
        expansion: NaExpansion.collapsed,
      );

      expect(find.byIcon(NaIcons.add), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(NaSectionHeader)),
        matchesSemantics(
          label: 'Mandag (2)',
          isButton: true,
          isHeader: true,
          hasExpandedState: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('an expanded header offers to collapse', (tester) async {
      await _Fixture.openSectionHeader(
        tester: tester,
        tone: NaSectionTone.normal,
        expansion: NaExpansion.expanded,
      );

      expect(find.byIcon(NaIcons.close), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(NaSectionHeader)),
        matchesSemantics(
          label: 'Mandag (2)',
          isButton: true,
          isHeader: true,
          hasExpandedState: true,
          isExpanded: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('reports taps', (tester) async {
      final fixture = await _Fixture.openSectionHeader(
        tester: tester,
        tone: NaSectionTone.highlighted,
        expansion: NaExpansion.collapsed,
      );

      await tester.tap(find.byType(NaSectionHeader));

      expect(fixture.tapped, [_Tap.sectionHeader]);
    });
  });

  group('the note', () {
    testWidgets('shows its text in the legacy callout ink', (tester) async {
      final fixture = await _Fixture.openNote(tester: tester);

      expect(
        fixture.textColourOf(text: const NaLabel('Ingen dyr')),
        NaColors.light.noteInk,
      );
    });

    testWidgets('sits on the legacy callout surface', (tester) async {
      final fixture = await _Fixture.openNote(tester: tester);

      expect(
        fixture.colourOf(finder: find.byType(NaNote)),
        NaColors.light.noteSurface,
      );
    });

    testWidgets('shows the note icon', (tester) async {
      await _Fixture.openNote(tester: tester);

      expect(find.byIcon(NaIcons.note), findsOneWidget);
    });
  });

  group('the disclosure row and the action button', () {
    testWidgets('report taps', (tester) async {
      final fixture = await _Fixture.openRowAndAction(tester: tester);

      await tester.tap(find.byType(NaDisclosureRow));
      await tester.tap(find.byType(NaActionButton));

      expect(fixture.tapped, [_Tap.disclosureRow, _Tap.actionButton]);
    });

    testWidgets('the action button shows its label in capitals', (
      tester,
    ) async {
      await _Fixture.openRowAndAction(tester: tester);

      expect(find.text('KØRSELSVEJLEDNING'), findsOneWidget);
    });

    testWidgets('the disclosure row shows the disclosure icon', (
      tester,
    ) async {
      await _Fixture.openRowAndAction(tester: tester);

      expect(find.byIcon(NaIcons.play), findsOneWidget);
    });

    testWidgets('the action button is a labelled button', (tester) async {
      await _Fixture.openRowAndAction(tester: tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Kørselsvejledning')),
        matchesSemantics(
          label: 'Kørselsvejledning',
          isButton: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('the disclosure row is a labelled button', (tester) async {
      await _Fixture.openRowAndAction(tester: tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Aarhus')),
        matchesSemantics(label: 'Aarhus', isButton: true, hasTapAction: true),
      );
    });
  });
}

const NaLabel _monday = NaLabel('Mandag (2)');

final Finder _chip = find.byKey(const Key('chip'));

final Finder _badge = find.byKey(const Key('badge'));

enum _Tap { sectionHeader, disclosureRow, actionButton }

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required List<_Tap> tapped})
    : _tester = tester,
      _tapped = tapped;

  final WidgetTester _tester;
  final List<_Tap> _tapped;

  static Future<_Fixture> openChips({
    required WidgetTester tester,
    required NaChipTone tone,
  }) => _open(
    tester: tester,
    child: (tapped) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NaChip(key: const Key('chip'), label: 'Åben', tone: tone),
        NaBadge(key: const Key('badge'), label: 'ÅM', tone: tone),
      ],
    ),
  );

  static Future<_Fixture> openSectionHeader({
    required WidgetTester tester,
    required NaSectionTone tone,
    required NaExpansion expansion,
  }) => _open(
    tester: tester,
    child: (tapped) => NaSectionHeader(
      label: _monday.value,
      tone: tone,
      expansion: expansion,
      onTap: () => tapped.add(_Tap.sectionHeader),
    ),
  );

  static Future<_Fixture> openNote({required WidgetTester tester}) => _open(
    tester: tester,
    child: (tapped) => const NaNote(text: 'Ingen dyr'),
  );

  static Future<_Fixture> openRowAndAction({required WidgetTester tester}) =>
      _open(
        tester: tester,
        child: (tapped) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NaDisclosureRow(
              label: 'Aarhus',
              onTap: () => tapped.add(_Tap.disclosureRow),
            ),
            NaActionButton(
              icon: NaIcons.mapPin,
              label: 'Kørselsvejledning',
              onPressed: () => tapped.add(_Tap.actionButton),
            ),
          ],
        ),
      );

  static Future<_Fixture> _open({
    required WidgetTester tester,
    required Widget Function(List<_Tap> tapped) child,
  }) async {
    final tapped = <_Tap>[];
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: child(tapped)),
        ),
      ),
    );
    return _Fixture._(tester: tester, tapped: tapped);
  }

  List<_Tap> get tapped => _tapped;

  Color colourFor({required NaChipTone tone}) => switch (tone) {
    NaChipTone.danger => NaColors.light.danger,
    NaChipTone.language => NaColors.light.tertiary,
    NaChipTone.primary => NaColors.light.primary,
    NaChipTone.dark => NaColors.light.dark,
  };

  Color colourOf({required Finder finder}) =>
      (_tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: finder,
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration)
          .color ??
      const Color(0x00000000);

  Color textColourOf({required NaLabel text}) =>
      _tester.widget<Text>(find.text(text.value)).style?.color ??
      const Color(0x00000000);
}
