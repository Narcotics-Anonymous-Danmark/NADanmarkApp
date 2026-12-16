@Tags(['widget'])
library;

import 'package:feature_jft/feature_jft.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('the body', () {
    testWidgets('shows the entry', (tester) async {
      await _Fixture.open(
        tester: tester,
        jft: _Jft.loaded,
        child: const JftBody(),
      );

      expect(find.text('10. september'), findsOneWidget);
      expect(find.text('Titel 10. september'), findsOneWidget);
    });

    testWidgets('shows the closing lead and the copyright', (tester) async {
      await _Fixture.open(
        tester: tester,
        jft: _Jft.loaded,
        child: const JftBody(),
      );

      expect(find.byKey(const Key('jft-closing')), findsOneWidget);
      expect(find.textContaining('Copyright (c) 2007-2026'), findsOneWidget);
    });

    testWidgets('shows nothing while loading', (tester) async {
      await _Fixture.open(
        tester: tester,
        jft: _Jft.notLoaded,
        child: const JftBody(),
      );

      expect(find.byType(NaCard), findsNothing);
    });

    testWidgets('shows the error card when loading fails', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        jft: _Jft.notLoaded,
        child: const JftBody(),
      );

      await fixture.failLoading();

      expect(find.byType(NaErrorState), findsOneWidget);
      expect(find.text('Dagens tekst kunne ikke indlæses'), findsOneWidget);
    });

    testWidgets('a missing day also shows the error card', (tester) async {
      await _Fixture.open(
        tester: tester,
        jft: _Jft.missingDay,
        child: const JftBody(),
      );

      expect(find.byType(NaErrorState), findsOneWidget);
    });
  });

  group('the preview card', () {
    testWidgets('is absent until loaded', (tester) async {
      await _Fixture.open(
        tester: tester,
        jft: _Jft.notLoaded,
        child: const JftPreviewCard(onTap: _ignore),
      );

      expect(_card, findsNothing);
    });

    testWidgets('appears once loaded without the closing', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        jft: _Jft.notLoaded,
        child: const JftPreviewCard(onTap: _ignore),
      );

      await fixture.load();

      expect(_card, findsOneWidget);
      expect(find.byKey(const Key('jft-closing')), findsNothing);
    });

    testWidgets('reports a tap', (tester) async {
      final fixture = await _Fixture.openTappable(
        tester: tester,
        jft: _Jft.loaded,
      );

      await tester.tap(_card);

      expect(fixture.taps, [_Tapped.previewCard]);
    });
  });

  group('the entry view', () {
    testWidgets('renders a closing without the lead as plain text', (
      tester,
    ) async {
      await _Fixture.open(
        tester: tester,
        jft: _Jft.notLoaded,
        child: JftEntryView(
          entry: aJftEntry(closing: 'Noget andet'),
          scale: JftScale.full,
        ),
      );

      expect(find.text('Noget andet'), findsOneWidget);
    });
  });
}

void _ignore() {}

final Finder _card = find.byKey(const Key('jft-preview-card'));

enum _Jft { loaded, notLoaded, missingDay }

enum _Tapped { previewCard }

final class _Fixture {
  const _Fixture._({
    required TestContainer harness,
    required WidgetTester tester,
    required this.taps,
  }) : _harness = harness,
       _tester = tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Jft jft,
    required Widget child,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    switch (jft) {
      case _Jft.loaded:
        await harness.read(jftControllerProvider.notifier).load();
      case _Jft.notLoaded:
        break;
      case _Jft.missingDay:
        harness.jft.outcome = const Ok(value: JftCalendar(entries: []));
        await harness.read(jftControllerProvider.notifier).load();
    }
    await pumpFeature(tester: tester, harness: harness, child: child);
    return _Fixture._(harness: harness, tester: tester, taps: []);
  }

  static Future<_Fixture> openTappable({
    required WidgetTester tester,
    required _Jft jft,
  }) async {
    final taps = <_Tapped>[];
    final opened = await open(
      tester: tester,
      jft: jft,
      child: JftPreviewCard(onTap: () => taps.add(_Tapped.previewCard)),
    );
    return _Fixture._(
      harness: opened._harness,
      tester: tester,
      taps: taps,
    );
  }

  final TestContainer _harness;
  final WidgetTester _tester;
  final List<_Tapped> taps;

  Future<void> load() async {
    await _harness.read(jftControllerProvider.notifier).load();
    await _tester.pumpAndSettle();
  }

  Future<void> failLoading() async {
    _harness.jft.outcome = const Err(error: UnavailableFailure(what: 'asset'));
    await load();
  }
}
