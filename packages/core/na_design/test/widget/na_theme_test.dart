@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('NaTheme', () {
    testWidgets('exposes the light colours to descendants', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.seen.colors.primary, const Color(0xFF0A61AD));
    });

    testWidgets('exposes the light typography to descendants', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(
        fixture.seen.typography.body.fontFamily,
        'packages/na_design/Plex',
      );
    });

    testWidgets('fails loudly when missing', (tester) async {
      await tester.pumpWidget(
        Builder(builder: (context) => Text('${NaTheme.of(context)}')),
      );

      expect(tester.takeException(), isA<StateError>());
    });
  });
}

final class _Fixture {
  const _Fixture._({required List<NaThemeData> seenThemes})
    : _seenThemes = seenThemes;

  final List<NaThemeData> _seenThemes;

  static Future<_Fixture> open({required WidgetTester tester}) async {
    final seenThemes = <NaThemeData>[];
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: Builder(
          builder: (context) {
            seenThemes.add(NaTheme.of(context));
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return _Fixture._(seenThemes: seenThemes);
  }

  NaThemeData get seen => _seenThemes.last;
}
