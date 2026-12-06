import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'widgets.dart' show compactUi;

/// The creator's look: a PS1 / Dreamcast / N64 character-select screen.
/// Deep indigo, chunky bevelled panels, an orange that glows when
/// something is chosen, cyan for the cursor. Everything that is read
/// (labels, values, prompts) is in a plain, clear face (Barlow, OFL); the
/// pixel font (Pixelify Sans, OFL) is kept for the title and the name of
/// what is being made.
abstract final class Cc {
  static const ink = Color(0xFF0C0B1E);
  static const night = Color(0xFF15143A);
  static const panel = Color(0xFF1E1D52);
  static const panelHi = Color(0xFF2C2B78);
  static const bevelHi = Color(0xFF5B5AC8);
  static const bevelLo = Color(0xFF07061A);
  static const line = Color(0xFF3B3A8C);
  static const orange = Color(0xFFFF7A1A);
  static const amber = Color(0xFFFFC23A);
  static const cyan = Color(0xFF3CE6FF);
  static const pink = Color(0xFFFF4FA3);
  static const text = Color(0xFFF2F0FF);
  static const dim = Color(0xFFB9B7E6);

  static const pixel = 'PixelifySans';
  static const body = 'Barlow';

  /// The title and the character's name, in the pixel font.
  static TextStyle title(double size, {Color color = text}) => TextStyle(
    fontFamily: pixel,
    fontSize: size,
    letterSpacing: 0.5,
    color: color,
    height: 1.1,
    shadows: const [Shadow(color: bevelLo, offset: Offset(1.5, 1.5))],
  );

  /// A heading or a value: bold.
  static TextStyle head(double size, {Color color = text}) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: size,
    letterSpacing: 0.2,
    color: color,
    height: 1.1,
    shadows: const [Shadow(color: bevelLo, offset: Offset(1, 1.5))],
  );

  /// A label.
  static TextStyle label(double size, {Color color = text}) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: size,
    letterSpacing: 0.2,
    color: color,
    height: 1.15,
  );

  /// Small print (numbers, notes).
  static TextStyle small(double size, {Color color = text}) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: size,
    color: color,
    height: 1.15,
  );

  static ThemeData theme() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: orange,
          brightness: Brightness.dark,
        ).copyWith(
          primary: orange,
          onPrimary: ink,
          secondary: cyan,
          surface: panel,
          onSurface: text,
          surfaceContainerHighest: panelHi,
        );
    return ThemeData(
      // (Buttons answer to a finger-sized square on every platform.)
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          visualDensity: VisualDensity.standard,
        ),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: ink,
      fontFamily: body,
      visualDensity: VisualDensity.compact,
      focusColor: cyan.withValues(alpha: 0.22),
      sliderTheme: SliderThemeData(
        activeTrackColor: orange,
        inactiveTrackColor: bevelLo,
        thumbColor: amber,
        overlayColor: cyan.withValues(alpha: 0.18),
        trackHeight: 6,
        trackShape: const RectangularSliderTrackShape(),
        thumbShape: const _BlockThumb(),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: panel,
        shape: BeveledRectangleBorder(
          side: BorderSide(color: bevelHi, width: 2),
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: panelHi,
        contentTextStyle: TextStyle(
          fontFamily: body,
          fontWeight: FontWeight.w600,
          fontSize: 18,
          color: text,
        ),
        behavior: SnackBarBehavior.floating,
      ),
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(color: panelHi),
        textStyle: TextStyle(
          fontFamily: body,
          fontWeight: FontWeight.w600,
          color: text,
          fontSize: 14,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: ink,
        border: OutlineInputBorder(borderRadius: BorderRadius.zero),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: cyan, width: 2),
        ),
      ),
    );
  }
}

/// A square slider knob, like a console menu's.
class _BlockThumb extends SliderComponentShape {
  const _BlockThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(14, 20);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final c = context.canvas;
    final r = Rect.fromCenter(center: center, width: 12, height: 18);
    c.drawRect(r.shift(const Offset(2, 2)), Paint()..color = Cc.bevelLo);
    c.drawRect(r, Paint()..color = Cc.amber);
    c.drawRect(
      Rect.fromLTWH(r.left, r.top, r.width, 3),
      Paint()..color = const Color(0xFFFFF0B0),
    );
  }
}

/// A chunky bevelled panel: a light edge top-left, a dark one
/// bottom-right, corners cut, a faint scanline texture.
class BevelPanel extends StatelessWidget {
  const BevelPanel({
    super.key,
    required this.child,
    this.color = Cc.panel,
    this.padding = EdgeInsets.zero,
    this.cut = 10,
    this.depth = 3,
    this.glow,
  });
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final double cut, depth;

  /// An outer glow (a chosen or focused panel).
  final Color? glow;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BevelPainter(color, cut, depth, glow),
    child: Padding(padding: padding, child: child),
  );
}

Path _cutRect(Rect r, double cut) => Path()
  ..moveTo(r.left + cut, r.top)
  ..lineTo(r.right - cut, r.top)
  ..lineTo(r.right, r.top + cut)
  ..lineTo(r.right, r.bottom - cut)
  ..lineTo(r.right - cut, r.bottom)
  ..lineTo(r.left + cut, r.bottom)
  ..lineTo(r.left, r.bottom - cut)
  ..lineTo(r.left, r.top + cut)
  ..close();

class _BevelPainter extends CustomPainter {
  _BevelPainter(this.color, this.cut, this.depth, this.glow);
  final Color color;
  final double cut, depth;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    final cutK = math.min(cut, math.min(s.width, s.height) / 3);
    if (glow != null) {
      canvas.drawPath(
        _cutRect(r, cutK),
        Paint()
          ..color = glow!.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 8),
      );
    }
    final outer = _cutRect(r, cutK);
    canvas.drawPath(outer, Paint()..color = Cc.bevelLo);
    canvas.save();
    canvas.clipPath(outer);
    // Light edge: the top-left part of the outline.
    canvas.drawPath(
      _cutRect(r.deflate(0), cutK).shift(Offset(-depth, -depth)),
      Paint()..color = Cc.bevelHi,
    );
    canvas.restore();
    final inner = _cutRect(r.deflate(depth), math.max(0, cutK - depth * 0.6));
    canvas.drawPath(
      inner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.06)!, color],
        ).createShader(r),
    );
    // Scanlines.
    canvas.save();
    canvas.clipPath(inner);
    final line = Paint()..color = Colors.black.withValues(alpha: 0.07);
    for (var y = depth; y < s.height; y += 3) {
      canvas.drawRect(Rect.fromLTWH(0, y, s.width, 1), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BevelPainter old) =>
      old.color != color || old.glow != glow || old.cut != cut;
}

/// A section heading: a slanted orange tab with the title, a thin rule.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // (On a small screen, the Retroid's, a long title takes two lines
    // rather than being cut short.)
    final compact = compactUi(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
      child: Row(
        children: [
          Container(width: 8, height: 8, color: Cc.orange),
          const SizedBox(width: 6),
          Flexible(
            flex: 6,
            child: Text(
              title.toUpperCase(),
              style: Cc.head(compact ? 14 : 18, color: Cc.amber),
              maxLines: compact ? 2 : 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Container(height: 2, color: Cc.line)),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}
