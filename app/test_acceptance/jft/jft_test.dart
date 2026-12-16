@Tags(['acceptance'])
library;

import 'package:feature_jft/feature_jft.dart';
import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/pump_app.dart';

void main() {
  group('Requirement: Bundled entries', () {
    testWidgets('Every day has an entry', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final calendar = await fixture.loadCalendar();

      expect(calendar.entries, hasLength(366));
      expect(calendar.missingDays, isEmpty);
    });
  });

  group("Requirement: Today's entry", () {
    testWidgets('Entry for the current date', (tester) async {
      await _Fixture.open(
        tester: tester,
        page: _Page.jft,
        today: const LocalDate(year: 2026, month: 5, day: 3),
      );

      expect(find.text('3. maj'), findsOneWidget);
    });

    testWidgets('Leap day', (tester) async {
      await _Fixture.open(
        tester: tester,
        page: _Page.jft,
        today: const LocalDate(year: 2028, month: 2, day: 29),
      );

      expect(find.text('29. februar'), findsOneWidget);
    });
  });

  group('Requirement: Full page layout', () {
    testWidgets('Page fields in order', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        page: _Page.jft,
        today: _newYear,
      );

      final lead = fixture.closingLead;

      expect(pageText('Dagens tekst'), findsOneWidget);
      expect(find.text('1. januar'), findsOneWidget);
      expect(find.text('Årvågenhed'), findsOneWidget);
      expect(lead.text, 'Bare for i dag:');
      expect(lead.style?.fontWeight, FontWeight.w700);
      expect(fixture.topOf(key: _date), lessThan(fixture.topOf(key: _title)));
      expect(
        fixture.topOf(key: _title),
        lessThan(fixture.topOf(key: _closing)),
      );

      await fixture.scrollTo(key: _copyright);

      expect(find.text(_copyrightText), findsOneWidget);
    });
  });

  group('Requirement: Home preview card', () {
    testWidgets('Preview is clipped', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final clip = find.byType(NaFadeClip);

      expect(clip, findsOneWidget);
      expect(fixture.heightOf(finder: clip), lessThanOrEqualTo(120));
      expect(find.byType(ShaderMask), findsOneWidget);
    });

    testWidgets('Preview opens the page', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openPreview();

      expect(find.byKey(_copyright), findsOneWidget);
      expect(find.byType(JftPreviewCard), findsNothing);
    });
  });

  group('Requirement: Text remains Danish', () {
    testWidgets('English UI keeps Danish text', (tester) async {
      await _Fixture.open(
        tester: tester,
        page: _Page.jft,
        today: _newYear,
        language: Language.english,
      );

      expect(pageText('Just for today'), findsOneWidget);
      expect(find.text('Årvågenhed'), findsOneWidget);
      expect(find.text('1. januar'), findsOneWidget);
    });
  });
}

const LocalDate _newYear = LocalDate(year: 2026, month: 1, day: 1);

const Key _date = Key('jft-date');
const Key _title = Key('jft-title');
const Key _closing = Key('jft-closing');
const Key _copyright = Key('jft-copyright');

const String _copyrightText =
    'Copyright (c) 2007-2026, NA World Services, Inc. '
    'All Rights Reserved';

enum _Page {
  home(location: RoutePath('/home')),
  jft(location: RoutePath('/jft'))
  ;

  const _Page({required this.location});

  final RoutePath location;
}

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Page page = _Page.home,
    LocalDate today = const LocalDate(year: 2026, month: 9, day: 10),
    Language language = Language.danish,
  }) async {
    final app = await pumpApp(
      tester: tester,
      initialLocation: page.location.value,
      container: realJftContainer(
        storedValues: switch (language) {
          Language.danish => const {},
          Language.english => const {'language': 'en'},
        },
        time: TestTime.copenhagen(
          startAt: anInstant(
            year: today.year,
            month: today.month,
            day: today.day,
          ),
        ),
      ),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  Future<JftCalendar> loadCalendar() async =>
      switch (await _app.container.read(jftPortProvider).load()) {
        Ok(:final value) => value,
        Err(:final error) => fail('calendar failed to load: $error'),
      };

  TextSpan get closingLead =>
      switch (_tester.widget<Text>(find.byKey(_closing)).textSpan) {
        TextSpan(children: [final TextSpan first, ...]) => first,
        final InlineSpan? other => fail('unexpected closing span: $other'),
      };

  double topOf({required Key key}) => _tester.getTopLeft(find.byKey(key)).dy;

  double heightOf({required Finder finder}) => _tester.getSize(finder).height;

  Future<void> scrollTo({required Key key}) =>
      scrollPageTo(_tester, find.byKey(key));

  Future<void> openPreview() async {
    await _tester.tap(find.byKey(const Key('jft-preview-card')));
    await _tester.pumpAndSettle();
  }
}
