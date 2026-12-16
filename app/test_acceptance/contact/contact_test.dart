@Tags(['acceptance'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/pump_app.dart';

void main() {
  group('Requirement: Cards in order', () {
    testWidgets('Cards are shown in order', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        build: _Build.release,
      );
      await scrollPageTo(tester, find.byKey(const Key('contact-fine-print')));
      await scrollPageTo(tester, find.byKey(const Key('contact-meeting-list')));

      final tops = fixture.cardTops();

      expect(find.byKey(const Key('contact-not-approved')), findsNothing);
      expect(tops, List.of(tops)..sort());
      expect(find.text('Ændringer til mødelisten'), findsOneWidget);
      expect(find.text('Det med småt'), findsOneWidget);
    });
  });

  group('Requirement: Links', () {
    testWidgets('Website opens externally', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tapLink(name: _Link.website);

      expect(fixture.openedLinks, ['https://nadanmark.dk/']);
    });

    testWidgets('Mail link opens the mail app', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await scrollPageTo(tester, fixture.link(name: _Link.bugReports));

      await fixture.tapLink(name: _Link.bugReports);

      expect(fixture.openedLinks, ['mailto:app@nadanmark.dk']);
    });
  });

  group('Requirement: Build information', () {
    testWidgets('Release build information', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.release);
      await scrollPageTo(tester, find.byKey(const Key('contact-version')));

      expect(pageText('Buildtype: release'), findsOneWidget);
      expect(pageText('Version: 2.0.0'), findsOneWidget);
    });
  });

  group('Requirement: Not-approved warning', () {
    testWidgets('Warning hidden in approved builds', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.approved);

      expect(find.byKey(const Key('contact-not-approved')), findsNothing);
    });

    testWidgets('Warning shown in trial builds', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.trial);

      final warning = find.byKey(const Key('contact-not-approved'));
      expect(warning, findsOneWidget);
      expect(
        tester.getTopLeft(warning).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('contact-meeting-list'))).dy,
        ),
      );
      expect(find.text('Denne app er [endnu] ikke godkendt!'), findsOneWidget);
    });
  });
}

enum _Build { standard, release, approved, trial }

enum _Link {
  website('website'),
  bugReports('bug-reports')
  ;

  const _Link(this.key);

  final String key;
}

const _cardKeys = [
  'contact-meeting-list',
  'contact-na-online',
  'contact-about-app',
  'contact-fine-print',
];

final class _Fixture {
  _Fixture._({required this.tester, required this.app});

  final WidgetTester tester;
  final AppHarness app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Build build = _Build.standard,
  }) async {
    final app = await switch (build) {
      _Build.standard => pumpApp(tester: tester, initialLocation: '/contact'),
      _Build.release => pumpApp(
        tester: tester,
        initialLocation: '/contact',
        container: realJftContainer(
          appInfo: anAppInfo(version: '2.0.0', buildType: 'release'),
        ),
      ),
      _Build.approved => pumpApp(
        tester: tester,
        initialLocation: '/contact',
        container: realJftContainer(
          appInfo: anAppInfo(approval: BuildApproval.approved),
        ),
      ),
      _Build.trial => pumpApp(
        tester: tester,
        initialLocation: '/contact',
        container: realJftContainer(
          appInfo: anAppInfo(approval: BuildApproval.trial),
        ),
      ),
    };
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  List<String> get openedLinks =>
      app.links.opened.map((link) => link.toString()).toList();

  List<double> cardTops() => _cardKeys
      .map((key) => tester.getTopLeft(find.byKey(Key(key))).dy)
      .toList();

  Finder link({required _Link name}) =>
      find.byKey(Key('contact-link-${name.key}'));

  Future<void> tapLink({required _Link name}) async {
    await tester.tap(link(name: name));
    await tester.pumpAndSettle();
  }
}
