@Tags(['unit'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('spacing', () {
    test('the scale is ascending', () {
      final scale = [
        Space.none,
        Space.xs,
        Space.sm,
        Space.md,
        Space.lg,
        Space.xl,
        Space.xxl,
      ];

      expect(scale, [0, 4, 8, 12, 16, 24, 32]);
    });
  });

  group('radii and motion', () {
    test('cards use the card radius', () {
      expect(Radius.card, 5);
    });

    test('standard motion has a normal duration', () {
      expect(NaMotion.standard.normal, const Duration(milliseconds: 220));
    });
  });

  group('colours', () {
    test('primary keeps the legacy blue, darkened for contrast', () {
      expect(NaColors.light.primary, const Color(0xFF0A61AD));
    });

    test('secondary keeps the legacy blue, darkened for contrast', () {
      expect(NaColors.light.secondary, const Color(0xFF0B77D3));
    });

    test('tertiary carries the legacy palette', () {
      expect(NaColors.light.tertiary, const Color(0xFF3F4BD9));
    });

    test('dark carries the legacy palette', () {
      expect(NaColors.light.dark, const Color(0xFF222428));
    });

    test('danger is darkened for contrast', () {
      expect(NaColors.light.danger, const Color(0xFFB71C1C));
    });
  });

  group('icons', () {
    test('meeting icons are distinct', () {
      final icons = {
        NaIcons.play,
        NaIcons.add,
        NaIcons.close,
        NaIcons.dismiss,
        NaIcons.note,
        NaIcons.mapPin,
        NaIcons.cloud,
        NaIcons.phone,
        NaIcons.clock,
      };

      expect(icons, hasLength(9));
    });
  });

  group('typography', () {
    test('uses the bundled Plex family everywhere', () {
      final typography = NaTypography.plex(colors: NaColors.light);

      final families = [
        typography.title,
        typography.heading,
        typography.body,
        typography.label,
        typography.caption,
      ].map((style) => style.fontFamily).toSet();

      expect(families, {'packages/na_design/Plex'});
    });
  });
}
