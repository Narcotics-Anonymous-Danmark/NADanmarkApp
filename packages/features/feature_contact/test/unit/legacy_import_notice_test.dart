@Tags(['unit'])
library;

import 'package:feature_contact/feature_contact.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('import notice', () {
    test('is shown after a marker with imported keys', () async {
      final fixture = _Fixture.withMarker(importedKeys: const KeyCount(2));

      final notice = await fixture.notice();

      expect(notice, ImportNotice.shown);
    });

    test('is hidden without a marker', () async {
      final fixture = _Fixture.withoutMarker();

      final notice = await fixture.notice();

      expect(notice, ImportNotice.hidden);
    });

    test('is hidden after a marker with zero imports', () async {
      final fixture = _Fixture.withMarker(importedKeys: const KeyCount(0));

      final notice = await fixture.notice();

      expect(notice, ImportNotice.hidden);
    });

    test('is hidden after a malformed marker', () async {
      final fixture = _Fixture.withMalformedMarker();

      final notice = await fixture.notice();

      expect(notice, ImportNotice.hidden);
    });
  });

  group('standard links', () {
    test('the website points at the legacy target', () {
      expect(ContactLinks.standard.website.toString(), 'https://nadanmark.dk/');
    });

    test('bug reports are mailed', () {
      expect(ContactLinks.standard.bugReports.scheme, 'mailto');
    });
  });
}

const _markerKey = 'legacyMigration.completed';

final class _Fixture {
  _Fixture._({required Map<String, String> storedValues})
    : _harness = TestContainer.build(storedValues: storedValues) {
    addTearDown(_harness.dispose);
  }

  factory _Fixture.withMarker({required KeyCount importedKeys}) => _Fixture._(
    storedValues: {
      _markerKey: aStoredMigrationMarker(importedKeys: importedKeys.value),
    },
  );

  factory _Fixture.withoutMarker() => _Fixture._(storedValues: {});

  factory _Fixture.withMalformedMarker() =>
      _Fixture._(storedValues: {_markerKey: 'garbage'});

  final TestContainer _harness;

  Future<ImportNotice> notice() =>
      _harness.read(legacyImportNoticeProvider.future);
}
