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
      // A blank eye scribbled round and round: one line that never
      // closes, wandering in and out, its ends flying off.
      final rx = ew * 0.52, ry = math.max(eh * 0.5, r * 1.15);
      p.ellipse(ex, ey, rx, ry, _white);
      final pts = <(double, double)>[];
      const n = 46;
      for (var i = 0; i <= n; i++) {
        final t = i / n;
        final a = d * (0.9 + t * 2 * math.pi * 2.7);
        final k =
            (i == 0 || i == n ? 1.28 : 1.0) *
            (0.82 + 0.2 * math.sin(t * 17 + 1) + 0.06 * math.sin(t * 41));
        pts.add((
          ex + 0.5 * math.sin(t * 9) + math.cos(a) * rx * k,
          ey + 0.4 * math.cos(t * 7) + math.sin(a) * ry * k,
        ));
      }
      p.path(pts, c.line, width: 0.85);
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
      const n = 3;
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
          (x1 - step * 0.4, my + 4),
          (x1 + step * 0.4, my + 4),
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
      for (final k in [-0.45, 0.0, 0.45]) {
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

const _tear = 0xFF8FD0FF, _tearLight = 0xFFE4F6FF;

/// Waterfall tears ([FaceState.tears] 3): a sheet of water pouring from
/// under the eye at ([ex], [ey]) straight down to [chin], splashing out.
void paintWaterfall(
  Painter p,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
  double chin,
) {
  final w = ew * 0.36, y0 = ey + eh * 0.3;
  p.rect(ex - w, y0, ex + w, chin - 1, _tear);
  // (Streaks of light and a scalloped foot.)
  for (final k in [-0.5, 0.3]) {
    final x = (ex + k * w).roundToDouble();
    p.rect(x, y0 + 1, x + 1, chin - 2, _tearLight);
  }
  for (final k in [-1.0, 0.0, 1.0]) {
    p.ellipse(ex + k * w, chin - 1, w * 0.55, 1.5, _tear);
  }
  p.rect(ex - w - 0.6, y0 - 0.6, ex + w + 0.6, y0 + 0.6, _tearLight);
}

/// The hard shadow of a cel ([FaceState.cel]) on the skin, under the eyes
/// and brows: 1 across the character's right side of the face, its edge
/// running down from the brow past the nose to the jaw; 2 over the whole
/// upper face down to under the eyes.
void paintCelShadow(
  Painter p,
  FacetSpec s,
  FaceState look,
  double cx,
  double top,
  double underEyes,
  double chin,
) {
  if (look.cel < 0.5) return;
  final c = s.palette;
  final shade = mixColor(c.skinShade, 0xFF3A2C5C, 0.1);
  if (look.cel >= 1.5) {
    final deep = mixColor(c.skinShade, 0xFF30285C, 0.18);
    // (Ragged along its lower edge, like the fringe that casts it.)
    final edge = <(double, double)>[(0, top), (64, top)];
    for (var i = 8; i >= 0; i--) {
      edge.add((i * 8.0, underEyes + (i.isEven ? 1.2 : -0.6)));
    }
    p.poly(edge, deep);
    return;
  }
  p.poly([
    (0, top),
    (cx + 5, top),
    (cx + 1.5, top + (underEyes - top) * 0.55),
    (cx - 2.5, underEyes + 1),
    (cx - 1, underEyes + 6),
    (cx - 7, chin - 6),
    (cx - 9, chin),
    (0, chin),
  ], shade);
}

/// Drawn over the finished face: cheek hatching, bags under the eyes,
/// grime, a stuffed cheek, shake lines ([FaceState.hatch] and after).
/// [half]: the face's half width at the cheeks; [gap]: from the middle
/// to an eye.
void paintGagOver(
  Painter p,
  FacetSpec s,
  FaceState look,
  double cx,
  double half,
  double gap,
  double ey,
  double ew,
  double eh,
  double blushY,
  double my,
) {
  final c = s.palette;
  const dark = _dark;
  if (look.hatch >= 0.5) {
    final ink = mixColor(c.blush, dark, 0.5);
    for (final d in [-1.0, 1.0]) {
      final bx = cx + d * (gap + 2.2);
      if (look.hatch >= 1.5) {
        // A zigzag of blush across the cheek.
        p.path(
          [
            for (var i = 0; i <= 6; i++)
              (bx - 4.5 + i * 1.5, blushY + (i.isEven ? 1.3 : -1.3)),
          ],
          ink,
          width: 1,
        );
      } else {
        for (final o in [-3.6, -1.2, 1.2, 3.6]) {
          p.line(
            bx + o - 1,
            blushY + 1.9,
            bx + o + 1,
            blushY - 1.9,
            ink,
            width: 0.9,
          );
        }
      }
    }
  }
  if (look.bags >= 0.5) {
    final ink = mixColor(c.skinShade, 0xFF4A3668, 0.55);
    for (final d in [-1.0, 1.0]) {
      final ex = cx + d * gap, y = ey + eh * 0.5 + 2.2;
      if (look.bags >= 1.5) {
        p.shape(
          ex - ew * 0.6,
          y - 0.6,
          ex + ew * 0.6,
          y + 3,
          (x, yy) => yy >= y - 0.6 && _in(x, yy, ex, y - 0.6, ew * 0.56, 3.2),
          ink,
          dither: 0.5,
        );
      }
      p.path(
        [
          (ex - ew * 0.46, y - 0.6),
          (ex - ew * 0.2, y + 0.8),
          (ex + ew * 0.2, y + 0.8),
          (ex + ew * 0.46, y - 0.6),
        ],
        ink,
        width: 0.9,
      );
      p.line(ex - d * ew * 0.1, y + 2.2, ex + d * ew * 0.3, y + 2.2, ink);
    }
  }
  if (look.grime >= 0.5) {
    // Scuffs: short scratched strokes, a few together.
    final ink = mixColor(c.skinShade, c.line, 0.45);
    final spots = [
      (cx + gap + 3.5, blushY + 2.5),
      (cx - gap - 1, ey - eh * 1.5),
      if (look.grime >= 1.5) ...[
        (cx - gap - 3, blushY + 4),
        (cx + 3.5, my + 3.5),
        (cx + gap * 0.3, ey - eh * 1.7),
      ],
    ];
    for (final (i, (x, y)) in spots.indexed) {
      final lean = i.isEven ? 1.0 : -1.0;
      for (final (o, len) in [(-1.8, 1.4), (0.0, 2.2), (1.8, 1.6)]) {
        p.line(
          x + o - lean * len * 0.5,
          y + len * 0.6,
          x + o + lean * len * 0.5,
          y - len * 0.6,
          ink,
          width: 0.8,
        );
      }
    }
  }
  if (look.chew.abs() >= 0.5) {
    // A cheek stuffed full: a round swell beside the mouth, lit on top,
    // its outline bulging past the cheek.
    final d = look.chew.sign;
    final x = cx + d * (gap + 2.8), y = my - 2.8;
    final light = mixColor(c.skin, _white, 0.4);
    p.ellipse(x, y, 5.6, 4.8, mixColor(c.skin, c.blush, 0.3));
    p.ellipse(x - d * 0.8, y - 1.2, 4, 3, c.skin);
    p.rect(x - 1.4, y - 2.6, x + 0.6, y - 1.6, light);
    final ink = mixColor(c.skinShade, c.line, 0.55);
    p.path(
      [
        for (var i = 0; i <= 6; i++)
          () {
            final a = -1.1 + i * 2.5 / 6;
            return (x + d * math.cos(a) * 5.8, y + math.sin(a) * 5);
          }(),
      ],
      ink,
      width: 0.9,
    );
  }
  if (look.shake >= 0.5) {
    // Trembling: wavering strokes beside the face.
    final rows = look.shake >= 1.5 ? [-7.0, 0.0, 7.0] : [-4.0, 4.0];
    for (final d in [-1.0, 1.0]) {
      for (final (i, o) in rows.indexed) {
        final x = cx + d * (half - 10.6 - (i.isOdd ? 1.4 : 0)), y = blushY + o;
        p.path(
          [
            (x, y - 2.4),
            (x + d * 1.1, y - 0.8),
            (x, y + 0.8),
            (x + d * 1.1, y + 2.4),
          ],
          c.line,
          width: 1,
        );
      }
    }
  }
}
