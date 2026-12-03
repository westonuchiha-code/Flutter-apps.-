import 'dart:math' as math;

import 'emotion.dart';
import 'painter.dart';
import 'spec.dart';

/// Gag drawings for the face (comedy and chibi faces): eyes swapped for
/// simple signs, oversized mouths. All in PS1 texels of the face page,
/// like the rest of the face.

const _white = 0xFFFFFFFF, _dark = 0xFF6E2630, _tongue = 0xFFE8747C;

bool _in(double x, double y, double cx, double cy, double rx, double ry) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return dx * dx + dy * dy <= 1;
}

/// Draws [swap] where the eye at ([ex], [ey]) was, [ew] by [eh] texels;
/// [d]: 1 for the character's left eye (the picture's right), -1 for
/// the other.
void paintEyeSwap(
  Painter p,
  FacetSpec s,
  EyeSwap swap,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  // (Gag eyes are round whatever the style's own: as tall as wide.)
  final r = math.min(ew, eh) / 2;
  switch (swap) {
    case EyeSwap.none:
      return;
    case EyeSwap.dot:
      final x = ex.roundToDouble(), y = (ey + 0.5).roundToDouble();
      p.rect(x - 1, y - 1.5, x + 1, y + 1.5, c.line);
      p.rect(x - 1.5, y - 1, x + 1.5, y + 1, c.line);
    case EyeSwap.plate:
      // A plate cut flat across the top by a heavy lid.
      final top = ey - r * 0.25, rx = ew * 0.56, ry = r * 1.05;
      bool plate(double x, double y) => y >= top && _in(x, y, ex, top, rx, ry);
      p.shape(
        ex - rx - 1,
        top,
        ex + rx + 1,
        top + ry + 1,
        (x, y) => y >= top && _in(x, y, ex, top, rx + 0.9, ry + 0.9),
        c.line,
      );
      p.shape(ex - rx, top, ex + rx, top + ry, plate, _white);
      p.rect(ex - rx - 1.6, top - 0.9, ex + rx + 1.6, top + 0.9, c.line);
      final px = (ex - d * 0.6).roundToDouble(),
          py = (top + ry * 0.45).roundToDouble();
      p.rect(px - 0.5, py - 0.5, px + 0.5, py + 0.5, c.line);
    case EyeSwap.blank:
      final rx = ew * 0.52, ry = math.max(eh * 0.5, r * 1.15);
      p.ellipse(ex, ey, rx + 1, ry + 1, c.line);
      p.ellipse(ex, ey, rx, ry, _white);
      // (A pale shade under the lid keeps it from being a hole.)
      p.shape(
        ex - rx,
        ey - ry,
        ex + rx,
        ey - ry * 0.45,
        (x, y) => _in(x, y, ex, ey, rx, ry),
        0xFFD4DCEC,
      );
    case EyeSwap.cross:
      // ">" on the picture's left, "<" on its right: squeezed shut.
      final w = ew * 0.42, h2 = r * 0.72;
      p.path(
        [
          (ex + d * w, ey - h2),
          (ex - d * w, ey + 0.3),
          (ex + d * w, ey + h2 + 0.6),
        ],
        c.line,
        width: 1.5,
      );
    case EyeSwap.line:
      p.rect(ex - ew * 0.5, ey - 0.2, ex + ew * 0.5, ey + 1.2, c.line);
      // (A lash at the outer end.)
      p.rect(
        ex + d * ew * 0.5 - 0.6,
        ey + 1.2,
        ex + d * ew * 0.5 + 0.6,
        ey + 2.2,
        c.line,
      );
    case EyeSwap.ring:
      // A blank eye in two scribbled rings, a little off each other.
      final rx = ew * 0.5, ry = math.max(eh * 0.48, r * 1.1);
      p.ellipse(ex, ey, rx + 0.4, ry + 0.4, _white);
      for (final (ox, oy, k, turn) in [
        (-0.5, 0.3, 1.0, 0.0),
        (0.6, -0.4, 0.86, 1.9),
      ]) {
        final pts = <(double, double)>[];
        for (var i = 0; i <= 26; i++) {
          final a = turn + i * 2 * math.pi / 24;
          // (Scribbled: the radius wavers and the ends overlap.)
          final w = 1 + 0.07 * math.sin(i * 1.1 + turn);
          pts.add((
            ex + ox + math.cos(a) * rx * k * w,
            ey + oy + math.sin(a) * ry * k * w,
          ));
        }
        p.path(pts, c.line, width: 0.9);
      }
  }
}

/// The wet highlights of a cel close-up over an open eye: a big window
/// of light up by the lid, a smaller one opposite, a speck between.
void paintEyeGloss(
  Painter p,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final rx = ew / 2, ry = eh / 2;
  final ax = (ex - rx * 0.36).roundToDouble(),
      ay = (ey - ry * 0.42).roundToDouble();
  p.rect(ax - 1.5, ay - 1.5, ax + 1.5, ay + 1.5, _white);
  p.rect(ax - 1, ay - 2, ax + 1, ay + 2, _white);
  final bx = (ex + rx * 0.4).roundToDouble(),
      by = (ey + ry * 0.42).roundToDouble();
  p.rect(bx - 1, by - 1, bx + 1, by + 1, _white);
  final cx = (ex + rx * 0.05).roundToDouble() + 0.5,
      cy = (ey + ry * 0.05).roundToDouble() + 0.5;
  p.rect(cx - 0.5, cy - 0.5, cx + 0.5, cy + 0.5, _white);
}

/// The box a gag mouth takes: half width, corners' height, top, bottom
/// (all but the half width as heights from the mouth's line [my]), and
/// whether it is open; null if [shape] is not a gag mouth.
(double, double, double, double, bool)? gagMouthBox(
  MouthShape shape,
  double wide,
) => switch (shape) {
  MouthShape.shark => (5.8 * wide, -1.6, -2.4, 4, true),
  MouthShape.bigGrin => (6.4 * wide, -3.2, -3.2, 4, true),
  MouthShape.bleh => (3.2 * wide, -0.4, 0.4, 0.4, false),
  MouthShape.pressed => (4.6 * wide, 0.1, 0.1, 0.9, false),
  MouthShape.box => (3.7 * wide, -3.6, -3.6, 7, true),
  MouthShape.tiny => (1, 0.4, -0.6, 1.4, true),
  MouthShape.wobble => (4.4 * wide, 0.8, -0.5, 2.4, true),
  _ => null,
};

/// Draws a gag mouth ([MouthShape.shark] and after) centred on [cx], its
/// line at [my]; false if [look]'s mouth is not one of them.
bool paintGagMouth(
  Painter p,
  FacetSpec s,
  FaceState look,
  double cx,
  double my,
  double wide,
  int line,
) {
  final c = s.palette;
  switch (look.mouth) {
    case MouthShape.shark:
      // A snarl full of points: the corners pulled out and down.
      final w = 5.8 * wide;
      final g = [
        (cx - w, my - 1.6),
        (cx - w * 0.5, my - 2.4),
        (cx + w * 0.5, my - 2.4),
        (cx + w, my - 1.6),
        (cx + w * 0.8, my + 4),
        (cx - w * 0.8, my + 4),
      ];
      p.poly(g, _dark);
      const n = 5;
      final step = w * 1.76 / n;
      for (var i = 0; i < n; i++) {
        final x0 = cx - w * 0.88 + i * step, x1 = x0 + step;
        p.poly([
          (x0, my - 2.4),
          (x1, my - 2.4),
          ((x0 + x1) / 2, my + 1.1),
        ], _white);
        if (i == n - 1) break;
        // (The lower row fits between the upper.)
        p.poly([
          (x1 - step * 0.45, my + 4),
          (x1 + step * 0.45, my + 4),
          (x1, my + 0.9),
        ], _white);
      }
      p.path([...g, g.first], line, width: 0.8);
    case MouthShape.bigGrin:
      // A grin too big for the face: a slab of square teeth.
      final w = 6.4 * wide;
      final g = [
        (cx - w, my - 3.2),
        (cx + w, my - 3.2),
        (cx + w * 0.9, my + 1.8),
        (cx + w * 0.5, my + 4),
        (cx - w * 0.5, my + 4),
        (cx - w * 0.9, my + 1.8),
      ];
      bool inG(double x, double y) {
        var inside = false;
        for (var i = 0, j = g.length - 1; i < g.length; j = i++) {
          final (xi, yi) = g[i];
          final (xj, yj) = g[j];
          if ((yi > y) != (yj > y) &&
              x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
            inside = !inside;
          }
        }
        return inside;
      }
      p.poly(g, _white);
      final grid = mixColor(_white, c.sockShade, 0.7);
      for (final k in [-0.6, -0.2, 0.2, 0.6]) {
        final x = (cx + k * w).roundToDouble();
        p.shape(x - 0.5, my - 3.2, x + 0.5, my + 4, inG, grid);
      }
      final my0 = (my + 0.4).roundToDouble();
      p.shape(cx - w, my0 - 0.5, cx + w, my0 + 0.5, inG, grid);
      p.path([...g, g.first], _dark, width: 0.9);
      // (The corners, pulled up into the cheeks.)
      for (final d in [-1.0, 1.0]) {
        p.line(cx + d * w, my - 3.2, cx + d * (w + 0.9), my - 4.6, line);
      }
    case MouthShape.bleh:
      final w = 3.2 * wide;
      p.path(
        [
          (cx - w, my - 0.4),
          (cx - w * 0.4, my + 0.4),
          (cx + w * 0.4, my + 0.4),
          (cx + w, my - 0.4),
        ],
        line,
        width: 1.1,
      );
      p.rect(cx - 1.8, my + 0.4, cx + 1.8, my + 2.8, _tongue);
      p.ellipse(cx, my + 2.8, 1.8, 1.7, _tongue);
      p.rect(
        cx - 0.35,
        my + 0.9,
        cx + 0.35,
        my + 3.4,
        mixColor(_tongue, _dark, 0.55),
      );
    case MouthShape.pressed:
      // Lips pressed flat: a long thin line, nipped in at each end.
      final w = 4.6 * wide;
      p.rect(cx - w, my + 0.1, cx + w, my + 0.9, line);
      for (final d in [-1.0, 1.0]) {
        p.rect(cx + d * w - 0.4, my - 0.7, cx + d * w + 0.4, my + 1.7, line);
      }
    case MouthShape.box:
      // A tall rectangle of shock.
      final w = 3.7 * wide, top = my - 3.6, bottom = my + 7;
      p.rect(cx - w - 0.6, top - 0.6, cx + w + 0.6, bottom + 0.6, line);
      p.rect(cx - w, top, cx + w, bottom, _dark);
      p.rect(cx - w, top, cx + w, top + 1.6, _white);
      p.shape(
        cx - w,
        bottom - 2.4,
        cx + w,
        bottom,
        (x, y) => _in(x, y, cx, bottom, w * 0.8, 2.4),
        _tongue,
      );
    case MouthShape.tiny:
      final x = cx.roundToDouble(), y = (my + 0.4).roundToDouble();
      p.rect(x - 1.5, y - 1, x + 1.5, y + 1, line);
      p.rect(x - 1, y - 1.5, x + 1, y + 1.5, line);
      p.rect(x - 0.5, y - 0.5, x + 0.5, y + 0.5, _dark);
    case MouthShape.wobble:
      // Open a little, both lips trembling.
      final w = 4.4 * wide;
      final top = <(double, double)>[], low = <(double, double)>[];
      for (var i = 0; i <= 8; i++) {
        final x = cx - w + i * w / 4;
        final e = i == 0 || i == 8;
        top.add((x, my + (e ? 0.8 : (i.isOdd ? -0.5 : 0.3))));
        low.add((x, my + (e ? 0.8 : (i.isOdd ? 1.5 : 2.4))));
      }
      p.poly([...top, ...low.reversed], _dark);
      p.path([...top, ...low.reversed, top.first], line, width: 0.9);
    default:
      return false;
  }
  return true;
}
