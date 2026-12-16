@Tags(['widget'])
library;

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

import '../support/framed.dart';

void main() {
  group('no image', () {
    testWidgets('shows the fallback', (tester) async {
      await _Fixture.open(tester: tester, image: const NaNoImage());

      expect(_fallback, findsOneWidget);
      expect(_remote, findsNothing);
    });

    testWidgets('keeps the thumbnail size', (tester) async {
      await _Fixture.open(tester: tester, image: const NaNoImage());

      expect(
        tester.getSize(find.byType(NaThumbnail)),
        const Size.square(NaThumbnail.size),
      );
    });
  });

  group('a remote image', () {
    testWidgets('is requested', (tester) async {
      await _Fixture.open(tester: tester, image: _missingRemote);

      expect(_remote, findsOneWidget);
    });

    testWidgets('that fails shows the fallback', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        image: _missingRemote,
      );

      await fixture.letTheLoadFail();

      expect(_fallback, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('semantics', () {
    testWidgets('thumbnails are hidden from semantics', (tester) async {
      await _Fixture.open(tester: tester, image: const NaNoImage());

      expect(tester.getSemantics(find.byType(NaThumbnail)).label, isEmpty);
    });
  });
}

final Finder _fallback = find.byKey(const Key('thumbnail-fallback'));

final Finder _remote = find.byKey(const Key('thumbnail-remote'));

final NaRemoteImage _missingRemote = NaRemoteImage(
  uri: Uri.parse('https://images.test/missing.jpg'),
);

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  static final MemoryImage _pixel = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
      'hgGAWjR9awAAAABJRU5ErkJggg==',
    ),
  );

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required NaThumbnailImage image,
  }) async {
    await pumpFramed(
      tester,
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: NaThumbnail(image: image, fallback: _pixel),
      ),
    );
    return _Fixture._(tester: tester);
  }

  Future<void> letTheLoadFail() async {
    await _tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await _tester.pump();
  }
}
