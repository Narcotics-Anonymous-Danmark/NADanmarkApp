@Tags(['widget'])
library;

import 'package:feature_contact/feature_contact.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('trial builds', () {
    testWidgets('show the warning first', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.trial);

      expect(find.byKey(const Key('contact-not-approved')), findsOneWidget);
      expect(find.text('Buildtype: dev'), findsOneWidget);
    });

    testWidgets('the meeting list servant button opens its mail link', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester, build: _Build.trial);

      await fixture.tapLink(name: const _LinkName('meeting-list-servant'));

      expect(fixture.openedLinks, ['mailto:modelisteansvarlig@nadanmark.dk']);
    });

    testWidgets('the website button opens its link', (tester) async {
      final fixture = await _Fixture.open(tester: tester, build: _Build.trial);

      await fixture.tapLink(name: const _LinkName('website'));

      expect(fixture.openedLinks, ['https://nadanmark.dk/']);
    });

    testWidgets('the NA world button opens its link', (tester) async {
      final fixture = await _Fixture.open(tester: tester, build: _Build.trial);

      await fixture.tapLink(name: const _LinkName('na-world'));

      expect(fixture.openedLinks, ['https://na.org/']);
    });

    testWidgets('the source code button opens its link', (tester) async {
      final fixture = await _Fixture.open(tester: tester, build: _Build.trial);

      await fixture.tapLink(name: const _LinkName('source-code'));

      expect(fixture.openedLinks, [
        'https://github.com/Narcotics-Anonymous-Danmark/App',
      ]);
    });

    testWidgets('the bug reports button opens its mail link', (tester) async {
      final fixture = await _Fixture.open(tester: tester, build: _Build.trial);

      await fixture.tapLink(name: const _LinkName('bug-reports'));

      expect(fixture.openedLinks, ['mailto:app@nadanmark.dk']);
    });

    testWidgets('hide the import notice without a marker', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.trial);

      expect(find.byKey(const Key('contact-imported-settings')), findsNothing);
    });
  });

  group('approved builds', () {
    testWidgets('hide the warning', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.imported);

      expect(find.byKey(const Key('contact-not-approved')), findsNothing);
    });

    testWidgets('show the import notice', (tester) async {
      await _Fixture.open(tester: tester, build: _Build.imported);

      expect(
        find.byKey(const Key('contact-imported-settings')),
        findsOneWidget,
      );
    });
  });
}

enum _Build { trial, imported }

extension type const _LinkName(String value) {}

final class _Fixture {
  _Fixture._({required TestContainer harness, required WidgetTester tester})
    : _harness = harness,
      _tester = tester;

  final TestContainer _harness;
  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Build build,
  }) async {
    final harness = switch (build) {
      _Build.trial => TestContainer.build(
        appInfo: anAppInfo(approval: BuildApproval.trial, buildType: 'dev'),
      ),
      _Build.imported => TestContainer.build(
        storedValues: {
          'legacyMigration.completed': aStoredMigrationMarker(),
        },
      ),
    };
    addTearDown(harness.dispose);
    tester.view.physicalSize = const Size(600, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: const ContactBody(),
    );
    return _Fixture._(harness: harness, tester: tester);
  }

  Future<void> tapLink({required _LinkName name}) =>
      _tester.tap(find.byKey(Key('contact-link-${name.value}')));

  List<String> get openedLinks =>
      _harness.links.opened.map((link) => link.toString()).toList();
}
