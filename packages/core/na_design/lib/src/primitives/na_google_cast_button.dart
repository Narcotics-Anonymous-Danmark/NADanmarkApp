import 'package:flutter/widgets.dart';
import 'package:na_design/src/theme/na_theme.dart';
import 'package:na_design/src/values/na_values.dart';
import 'package:path_parsing/path_parsing.dart';

enum NaGoogleCastGlyph { disconnected, connecting, connected }

enum NaGoogleCastPhase { oneBar, twoBars, threeBars }

final class NaGoogleCastButton extends StatelessWidget {
  const NaGoogleCastButton({
    required this.glyph,
    required this.label,
    required this.onPressed,
    super.key,
  });

  static const double size = 28;

  final NaGoogleCastGlyph glyph;
  final NaLabel label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: true,
    label: label.value,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Center(
          child: NaGoogleCastIcon(glyph: glyph, size: size),
        ),
      ),
    ),
  );
}

final class NaGoogleCastIcon extends StatelessWidget {
  const NaGoogleCastIcon({required this.glyph, required this.size, super.key});

  static const Duration frame = Duration(milliseconds: 400);

  final NaGoogleCastGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = NaTheme.of(context).colors.primary;
    return SizedBox.square(
      dimension: size,
      child: switch (glyph) {
        NaGoogleCastGlyph.disconnected => CustomPaint(
          painter: GoogleCastPainter(
            color: color,
            frame: GoogleCastFrame.idle,
          ),
        ),
        NaGoogleCastGlyph.connected => CustomPaint(
          painter: GoogleCastPainter(
            color: color,
            frame: GoogleCastFrame.connected,
          ),
        ),
        NaGoogleCastGlyph.connecting => RepeatingAnimationBuilder<double>(
          animatable: Tween(
            begin: 0,
            end: NaGoogleCastPhase.values.length.toDouble(),
          ),
          duration: frame * NaGoogleCastPhase.values.length,
          builder: (context, value, child) => CustomPaint(
            painter: GoogleCastPainter(
              color: color,
              frame: GoogleCastFrame.connecting(
                phase:
                    NaGoogleCastPhase.values[value.floor().clamp(
                      0,
                      NaGoogleCastPhase.values.length - 1,
                    )],
              ),
            ),
          ),
        ),
      },
    );
  }
}

enum GlyphPart { lit, dim, hidden }

@immutable
final class GoogleCastFrame {
  const GoogleCastFrame({
    required this.dot,
    required this.inner,
    required this.outer,
    required this.screen,
  });

  factory GoogleCastFrame.connecting({required NaGoogleCastPhase phase}) =>
      switch (phase) {
        NaGoogleCastPhase.oneBar => const GoogleCastFrame(
          dot: GlyphPart.lit,
          inner: GlyphPart.dim,
          outer: GlyphPart.dim,
          screen: GlyphPart.hidden,
        ),
        NaGoogleCastPhase.twoBars => const GoogleCastFrame(
          dot: GlyphPart.lit,
          inner: GlyphPart.lit,
          outer: GlyphPart.dim,
          screen: GlyphPart.hidden,
        ),
        NaGoogleCastPhase.threeBars => GoogleCastFrame.idle,
      };

  static const GoogleCastFrame idle = GoogleCastFrame(
    dot: GlyphPart.lit,
    inner: GlyphPart.lit,
    outer: GlyphPart.lit,
    screen: GlyphPart.hidden,
  );

  static const GoogleCastFrame connected = GoogleCastFrame(
    dot: GlyphPart.lit,
    inner: GlyphPart.lit,
    outer: GlyphPart.lit,
    screen: GlyphPart.lit,
  );

  final GlyphPart dot;
  final GlyphPart inner;
  final GlyphPart outer;
  final GlyphPart screen;

  @override
  int get hashCode => Object.hash(dot, inner, outer, screen);

  @override
  bool operator ==(Object other) =>
      other is GoogleCastFrame &&
      other.dot == dot &&
      other.inner == inner &&
      other.outer == outer &&
      other.screen == screen;
}

final class GoogleCastPainter extends CustomPainter {
  const GoogleCastPainter({required this.color, required this.frame});

  static const double viewBox = 24;
  static const double dimmed = 0.3;

  static const String frameData =
      'M21 3H3c-1.1 0-2 .9-2 2v3h2V5h18v14h-7v2h7c1.1 0 2-.9 2-2V5 '
      'c0-1.1-.9-2-2-2z';
  static const String dotData = 'M1 18v3h3c0-1.66-1.34-3-3-3z';
  static const String innerData =
      'M1 14v2c2.76 0 5 2.24 5 5h2c0-3.87-3.13-7-7-7z';
  static const String outerData =
      'M1 10v2c4.97 0 9 4.03 9 9h2c0-6.08-4.93-11-11-11z';
  static const String screenData =
      'M19 7H5v1.63c3.96 1.28 7.09 4.41 8.37 8.37H19V7z';

  final Color color;
  final GoogleCastFrame frame;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / viewBox, size.height / viewBox);
    _draw(canvas: canvas, data: frameData, part: GlyphPart.lit);
    _draw(canvas: canvas, data: dotData, part: frame.dot);
    _draw(canvas: canvas, data: innerData, part: frame.inner);
    _draw(canvas: canvas, data: outerData, part: frame.outer);
    _draw(canvas: canvas, data: screenData, part: frame.screen);
    canvas.restore();
  }

  void _draw({
    required Canvas canvas,
    required String data,
    required GlyphPart part,
  }) {
    final paint = Paint()..style = PaintingStyle.fill;
    switch (part) {
      case GlyphPart.lit:
        paint.color = color;
      case GlyphPart.dim:
        paint.color = color.withValues(alpha: dimmed);
      case GlyphPart.hidden:
        return;
    }
    canvas.drawPath(GlyphPath.of(data: data), paint);
  }

  @override
  bool shouldRepaint(GoogleCastPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.frame != frame;
}

final class GlyphPath implements PathProxy {
  GlyphPath();

  final Path path = Path();

  static Path of({required String data}) {
    final proxy = GlyphPath();
    writeSvgPathDataToPath(data, proxy);
    return proxy.path;
  }

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
