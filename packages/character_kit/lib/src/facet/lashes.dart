import 'dart:math' as math;

import 'emotion.dart';
import 'face_parts.dart' show FaceFeature;
import 'painter.dart';
import 'parts.dart';
import 'spec.dart';

/// Lash styles a creator can offer, as a row like the other face
/// features (ids for `FaceDesign.lashStyle`; null there is the eye
/// shape's own lashes). Each is drawn on whole texels
/// along the eye shape's own lids, so it reads on the 64-texel PS1 face
/// page, and follows the eye through every mood: lids coming down,
/// squints, blinks, winks and happy shut arches.
const lashStyles = [
  FaceFeature('none', 'None'),
  FaceFeature('natural', 'Natural'),
  FaceFeature('long', 'Long'),
  FaceFeature('doll', 'Doll'),
  FaceFeature('catFlick', 'Cat flick'),
  FaceFeature('wispy', 'Wispy'),
  FaceFeature('spiky', 'Spiky anime'),
  FaceFeature('bottom60s', 'Bottom-heavy 60s'),
  FaceFeature('clumpy', 'Clumpy mascara'),
];

/// The style [id] of [lashStyles], or null.
FaceFeature? lashStyle(String? id) {
  for (final l in lashStyles) {
    if (l.id == id) return l;
  }
  return null;
}

/// Lash colours a creator can offer beside the line colour (any colour
/// will do).
const lashColors = <(String, int)>[
  ('Black', 0xFF141218),
  ('Brown', 0xFF4A2E1E),
  ('Navy', 0xFF1E2A5C),
  ('Plum', 0xFF5A1E4E),
  ('Electric blue', 0xFF2A6AF0),
  ('Hot pink', 0xFFFF4FA0),
  ('Emerald', 0xFF1E9A5A),
  ('White', 0xFFF4F0E8),
];

/// Where an eye shape's lids are, for its lashes: texels from the eye's
/// middle, x toward the outer corner, y down. The upper lid runs from
/// ([rx], [inY]) at the inner corner over [topY] (at the middle) to
/// [outY] at the outer corner; [lowY] is the lower lid's lowest point.
/// Shut, the lid is a curve through [shutIn], [shutMid] and [shutOut];
/// [smileShut] eyes shut in an arch when the cheeks push up.
class EyeLids {
  const EyeLids({
    required this.rx,
    required this.inY,
    required this.topY,
    required this.outY,
    required this.lowY,
    required this.shutIn,
    required this.shutMid,
    required this.shutOut,
    this.shutRx,
    this.smileShut = false,
  });
  final double rx, inY, topY, outY, lowY, shutIn, shutMid, shutOut;
  final double? shutRx;
  final bool smileShut;
}

/// The lids of the built-in eye families ([EyePart.lids] for the
/// library's), for an eye [ew] by [eh] texels.
EyeLids eyeLidsOf(FacetHead h, double ew, double eh) {
  final own = FacetParts.eyes(h.eyePart);
  if (own?.lids != null) return own!.lids!(ew, eh);
  final rx = ew / 2, ry = eh / 2;
  return switch (h.eyes) {
    EyeStyle.tall => EyeLids(
      rx: rx + 0.4,
      inY: 0,
      topY: -ry - 0.7,
      outY: 0,
      lowY: ry + 0.5,
      shutIn: ry * 0.05,
      shutMid: ry * 0.42,
      shutOut: ry * 0.05,
    ),
    EyeStyle.sharp => EyeLids(
      rx: rx + 1.2,
      inY: -ry * 0.35 - 1.2,
      topY: -ry * 0.65 - 1.6,
      outY: -ry * 0.95 - 2,
      lowY: ry * 0.95,
      shutIn: 0.2,
      shutMid: ry * 0.5,
      shutOut: -0.2,
    ),
    EyeStyle.round => EyeLids(
      rx: ew.round() / 2 + 0.6,
      inY: 0.2,
      topY: -eh.round() / 2 - 1.1,
      outY: 0.2,
      lowY: eh.round() / 2 + 0.5,
      shutIn: eh.round() / 2 * 0.3,
      shutMid: -eh.round() / 2 * 0.12,
      shutOut: eh.round() / 2 * 0.3,
      smileShut: true,
    ),
  };
}

/// Lids of the library's eye shapes (face_parts.dart), by the same
/// measures their painters use.
EyeLids glossyLids(double ew, double eh) {
  final rx = ew / 2 * 1.06, ry = eh / 2 * 1.08;
  return EyeLids(
    rx: rx + 0.8,
    inY: 0,
    topY: -ry - 1.2,
    outY: 0,
    lowY: ry + 0.5,
    shutIn: ry * 0.05,
    shutMid: ry * 0.45,
    shutOut: ry * 0.05,
  );
}

EyeLids narrowLids(double ew, double eh) {
  final rx = ew / 2 * 1.14, ry = eh / 2 * 0.62;
  return EyeLids(
    rx: rx + 1,
    inY: ry * 0.15 - 0.6,
    topY: -ry * 0.85 - 2,
    outY: -ry * 1.05 - 2,
    lowY: ry * 0.95 + 0.5,
    shutIn: ry * 0.5,
    shutMid: ry * 0.75,
    shutOut: -ry * 0.2,
  );
}

EyeLids dotLids(double ew, double eh) {
  final rx = (ew * 0.27).roundToDouble(), ry = (eh * 0.4).roundToDouble();
  return EyeLids(
    rx: rx * 1.6,
    inY: -ry * 0.75,
    topY: -ry * 1.15 - 0.6,
    outY: -ry * 0.8,
    lowY: ry + 1,
    shutIn: 1.2,
    shutMid: -1.2,
    shutOut: 1.2,
    shutRx: rx * 1.5,
    smileShut: true,
  );
}

EyeLids heavyLids(double ew, double eh) {
  final rx = ew / 2 * 1.04, ry = eh / 2 * 0.84;
  final lid = -ry * 0.22;
  return EyeLids(
    rx: rx + 1,
    inY: lid - 1.4,
    topY: lid - 1.5,
    outY: lid - 1.6,
    lowY: ry + 0.5,
    shutIn: lid + ry * 0.5,
    shutMid: lid + ry * 0.8,
    shutOut: lid + ry * 0.45,
  );
}

EyeLids innocentLids(double ew, double eh) {
  final r = (math.min(ew, eh) * 0.53).roundToDouble();
  final ry = r * (eh > ew ? 1.08 : 1.0);
  return EyeLids(
    rx: r + 0.6,
    inY: 0.2,
    topY: -ry - 1,
    outY: 0.2,
    lowY: ry + 0.5,
    shutIn: ry * 0.3,
    shutMid: -ry * 0.15,
    shutOut: ry * 0.3,
    shutRx: r,
    smileShut: true,
  );
}

EyeLids catLids(double ew, double eh) {
  final rx = ew / 2 * 1.08, ry = eh / 2 * 0.84;
  return EyeLids(
    rx: rx + 1,
    inY: ry * 0.4 - 0.5,
    topY: -ry * 0.75 - 1.8,
    outY: -ry - 1.8,
    lowY: ry * 0.95 + 0.4,
    shutIn: ry * 0.55,
    shutMid: ry * 0.7,
    shutOut: -ry * 0.5,
  );
}

/// Paints the lashes of [s]'s chosen style (`FacetHead.lashStyle`) on the
/// eye at ([ex], [ey]), [ew] by [eh] texels, its outer corner toward
/// +[d]: after the eye and any mood lids are drawn. [mode] is how the
/// eye is painted; [happy] is for the shut happy arch every eye shares.
void paintLashes(
  Painter p,
  FacetSpec s,
  EyeState eye,
  EyeMode mode,
  double ex,
  double ey,
  double ew,
  double eh,
  double d, {
  bool happy = false,
}) {
  final h = s.head;
  final style = h.lashStyle;
  // (The lashes switch is over any style: off, there are none.)
  if (!h.lashes || style == null || style == 'none') return;
  final col = h.lashColor ?? s.palette.line;
  final lids = eyeLidsOf(h, ew, eh);
  final ry = eh / 2;

  // The lid the lashes grow from, inner (t = 0) to outer (t = 1), and
  // whether it is shut (lashes hang down; from a shut arch, they flick
  // up and out) or open (they rise).
  late final (double, double) Function(double t) lid;
  var shut = false, arch = false;
  if (happy) {
    shut = arch = true;
    lid = (t) {
      final u = t * 2 - 1;
      return (ex + d * u * ew / 2, ey + eh * (0.16 - 0.26 * (1 - u * u)));
    };
  } else if (mode == EyeMode.shut ||
      (mode == EyeMode.cheeks && lids.smileShut)) {
    shut = true;
    final smile = mode == EyeMode.cheeks ? -1.0 : 1.0;
    final srx = lids.shutRx ?? lids.rx;
    arch = smile * lids.shutMid < smile * (lids.shutIn + lids.shutOut) / 2;
    lid = (t) {
      final u = t * 2 - 1;
      final a = smile * lids.shutIn, b = smile * lids.shutOut;
      final m = smile * lids.shutMid;
      final line = a + (b - a) * t;
      return (ex + d * u * srx, ey + line + (m - (a + b) / 2) * (1 - u * u));
    };
  } else {
    // (A mood's upper lid coming down: the lashes ride on its edge.)
    final down = eye.open < 1.0 ? (1.0 - eye.open) * 0.9 : 0.0;
    final lidIn = eye.lidIn + down, lidOut = eye.lidOut + down;
    lid = (t) {
      final u = t * 2 - 1;
      final line = lids.inY + (lids.outY - lids.inY) * t;
      var y =
          line +
          (lids.topY - (lids.inY + lids.outY) / 2) *
              math.sqrt(math.max(0, 1 - u * u));
      if (lidIn > 0 || lidOut > 0) {
        final edge = -ry - 0.6 + (lidIn + (lidOut - lidIn) * t) * eh;
        y = math.max(y, edge - 0.8);
      }
      return (ex + d * u * lids.rx, ey + y);
    };
  }
  final up = shut && !arch ? 1.0 : -1.0;

  // One lash at t: [len] long, leaning out (more toward the corner),
  // [w] thick at its root (tapered when above one texel), curling out
  // by [curl] at its tip.
  void lash(
    double t,
    double len, {
    double w = 1,
    double lean = 0,
    double curl = 0,
  }) {
    final (bx, by) = lid(t);
    var dx = 0.15 + 1.2 * t * t + lean, dy = 1.0;
    if (shut) dx += 0.3;
    final l = math.sqrt(dx * dx + dy * dy);
    dx /= l;
    dy /= l;
    final tx = bx + d * dx * len + d * curl, ty = by + up * dy * len;
    if (w <= 1) {
      if (curl == 0) {
        p.line(bx, by, tx, ty, col);
      } else {
        final mx = bx + d * dx * len * 0.6, my = by + up * dy * len * 0.7;
        p.path([(bx, by), (mx, my), (tx, ty)], col);
      }
      return;
    }
    // A tapered spike: wide at the lid, a point at its tip.
    final px = -up * dy * w / 2, py = d * dx * w / 2;
    p.poly([(bx + px, by + py), (bx - px, by - py), (tx, ty)], col);
  }

  // Lower lashes, open eyes only (a smile's cheek covers them).
  final lowLid = mode == EyeMode.open && !shut;
  (double, double) low(double t) {
    final u = t * 2 - 1;
    var y = lids.lowY * math.sqrt(math.max(0, 1 - u * u * 0.8));
    if (eye.lower > 0) {
      y = math.min(y, ry + 0.8 - eye.lower * eh * 0.42);
    }
    return (ex + d * u * lids.rx * 0.9, ey + y);
  }

  void under(double t, double len, {double w = 1, double lean = 0.15}) {
    final (bx, by) = low(t);
    p.line(bx, by, bx + d * (lean + 0.5 * t) * len, by + len, col, width: w);
  }

  // The lid line itself, thickened along part of it.
  void liner(double from, double to, double w) {
    p.path(
      [for (var t = from; t <= to + 1e-6; t += 0.125) lid(t)],
      col,
      width: w,
    );
  }

  final k = shut ? 0.9 : 1.0;
  switch (style) {
    case 'natural':
      for (final (t, len) in [(0.55, 1.6), (0.75, 1.9), (0.94, 2.2)]) {
        if (!shut || t > 0.5) lash(t, len * k);
      }
    case 'long':
      for (final (t, len) in [
        (0.3, 2.4),
        (0.47, 2.9),
        (0.63, 3.3),
        (0.8, 3.6),
        (0.96, 3.6),
      ]) {
        if (!shut || t > 0.45) lash(t, len * k, curl: shut ? 0 : 0.8);
      }
    case 'doll':
      // Spaced evenly right across the lid, each curled round at its tip,
      // and a few under the eye: a doll's painted lashes.
      for (final t in [0.12, 0.32, 0.52, 0.72, 0.92]) {
        lash(t, 2.4 * k, lean: -0.1, curl: shut ? 0.4 : 1.0);
      }
      if (lowLid) {
        for (final t in [0.35, 0.6, 0.85]) {
          under(t, 1.6);
        }
      }
    case 'catFlick':
      // A heavy line thickening to the corner, swept out and up past it.
      liner(0.45, 1, 1.4);
      final (ox, oy) = lid(1);
      final (mx, my) = lid(0.72);
      final rise = shut ? 1.2 : 2.6;
      p.poly([
        (mx, my - 0.6),
        (ox + d * 3.8, oy - rise),
        (ox - d * 0.2, oy + 1.2),
      ], col);
    case 'wispy':
      // Thin and uneven: long and short, leaning every which way.
      for (final (t, len, lean) in [
        (0.25, 1.3, -0.2),
        (0.38, 2.6, 0.1),
        (0.5, 1.2, 0.4),
        (0.6, 3.0, -0.25),
        (0.72, 1.7, 0.3),
        (0.84, 3.2, 0.0),
        (0.97, 2.1, 0.5),
      ]) {
        if (!shut || t > 0.45) lash(t, len * k, lean: lean);
      }
    case 'spiky':
      // Three or four thick points, anime style.
      for (final (t, len, w) in [
        (0.3, 2.2, 1.6),
        (0.55, 3.2, 2.0),
        (0.78, 3.6, 2.2),
        (0.98, 3.2, 2.0),
      ]) {
        if (!shut || t > 0.5) lash(t, len * k, w: w, lean: 0.2);
      }
    case 'bottom60s':
      // Short top lashes; under the eye, long painted strokes spaced
      // apart.
      for (final (t, len) in [(0.6, 1.6), (0.8, 2.0), (0.96, 2.2)]) {
        lash(t, len * k);
      }
      if (lowLid) {
        for (final t in [0.12, 0.32, 0.52, 0.72, 0.92]) {
          under(t, 3.2, lean: 0.05);
        }
      }
    case 'clumpy':
      // Heavy mascara: a thick lid line and the lashes stuck in clumps.
      liner(0, 1, shut ? 1.6 : 2);
      for (final (t, len) in [(0.38, 2.6), (0.66, 3.2), (0.93, 3.4)]) {
        if (!shut || t > 0.5) lash(t, len * k, w: 1.8, lean: 0.1);
      }
      if (lowLid) {
        for (final t in [0.5, 0.82]) {
          under(t, 1.8, w: 1.4);
        }
      }
  }
}
