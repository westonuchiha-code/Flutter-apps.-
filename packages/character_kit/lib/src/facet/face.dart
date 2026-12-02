import 'dart:typed_data';

import 'body.dart';
import 'mesh.dart';
import 'painter.dart';
import 'spec.dart';

const _page = Tex.facePage;

bool _inPoly(List<(double, double)> p, double x, double y) {
  var inside = false;
  for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
    final (xi, yi) = p[i];
    final (xj, yj) = p[j];
    if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

bool _inEllipse(
  double x,
  double y,
  double cx,
  double cy,
  double rx,
  double ry,
) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return dx * dx + dy * dy <= 1;
}

/// Paints the face picture of [s] wearing [face]: the head seen from the
/// front, chin at the bottom edge, crown at the top ([scale] device pixels
/// per PS1 texel).
Uint32List paintFace(FacetSpec s, FacetFace face, int scale) {
  final p = Painter(_page, scale)..region(TexRect(0, 0, 64, 64));
  final c = s.palette, h = s.head;
  double row(double y) => _page - y * _page;
  const cx = _page / 2;
  final white = 0xFFFFFFFF;
  final mouthLine = mixColor(c.skinShade, c.line, 0.6);
  final skinLight = mixColor(c.skin, white, 0.45);

  p.fill(c.skin);
  // Hair above the hairline and its shadow on the forehead (ragged, like
  // the fringe that casts it).
  final hairline = row(s.hair == HairStyle.spikes ? 0.82 : 0.78);
  final shadow = <(double, double)>[(0, 0), (64, 0)];
  final edge = switch (s.hair) {
    HairStyle.bob => 0.615,
    HairStyle.spikes => 0.66,
    HairStyle.bucketHat => 0.6,
  };
  for (var i = 8; i >= 0; i--) {
    shadow.add((i * 8.0, row(edge + (i.isEven ? 0.035 : -0.025))));
  }
  p.poly(shadow, c.skinShade);
  // (The shadow thins out below its edge, and the face turns away into
  // shade at its sides.)
  p.poly(
    [for (final (x, y) in shadow) (x, y < 1 ? y : y + 1.3)],
    c.skinShade,
    dither: 0.5,
  );
  p.poly(shadow, c.skinShade);
  p.tint(
    0,
    hairline,
    64,
    row(0.1),
    c.skinShade,
    (x, y) {
      final half = headOutline(s, (_page - y) / _page).$1 / h.height * _page;
      return ((x - cx).abs() - (half - 3.6)) / 3.6;
    },
    max: 0.45,
    levels: 2,
  );
  p.rect(0, 0, 64, hairline, c.hair);
  p.rect(0, hairline, 64, hairline + 1.2, c.hairShade);
  if (h.ears) {
    // The ear's own picture: its front edge at the left, the rim behind.
    p.rect(
      earTex.x,
      earTex.y,
      earTex.x + earTex.w,
      earTex.y + earTex.h,
      c.skin,
    );
    p.rect(
      earTex.x,
      earTex.y,
      earTex.x + 1.2,
      earTex.y + earTex.h,
      c.skinShade,
    );
    p.ellipse(
      earTex.x + 3,
      earTex.y + 3.4,
      1.7,
      2.5,
      mixColor(c.skinShade, c.line, 0.2),
    );
    p.ellipse(earTex.x + 2.4, earTex.y + 3.8, 0.9, 1.5, c.skinShade);
    p.rect(
      earTex.x + 4.8,
      earTex.y + 0.6,
      earTex.x + 5.6,
      earTex.y + 4.6,
      skinLight,
    );
    p.rect(
      earTex.x + 2,
      earTex.y + 5.8,
      earTex.x + 4.4,
      earTex.y + earTex.h,
      mixColor(c.skin, c.blush, 0.35),
    );
  }

  // Blush.
  final blushY = row(h.eyeY - h.eyeH * 0.62);
  for (final d in [-1.0, 1.0]) {
    final bx = cx + d * (h.eyeGap + 0.035) * _page;
    final strong = face == FacetFace.smile;
    p.ellipse(bx, blushY, 4.6, 2.3, c.blush, dither: 0.5);
    p.ellipse(bx, blushY, strong ? 3.6 : 2.4, strong ? 1.7 : 1.0, c.blush);
    if (h.freckles) {
      for (final (fx, fy) in [(-2.0, -3.0), (1.0, -2.2), (3.2, -3.2)]) {
        p.rect(
          bx + fx * d - 0.5,
          blushY + fy - 0.5,
          bx + fx * d + 0.5,
          blushY + fy + 0.5,
          mixColor(c.skinShade, c.line, 0.35),
        );
      }
    }
  }

  // Eyes and brows.
  final ey = row(h.eyeY), ew = h.eyeW * _page, eh = h.eyeH * _page;
  for (final d in [-1.0, 1.0]) {
    final ex = cx + d * h.eyeGap * _page;
    switch (h.eyes) {
      case EyeStyle.tall:
        _tallEye(p, s, face, ex, ey, ew, eh, d);
      case EyeStyle.sharp:
        _sharpEye(p, s, face, ex, ey, ew, eh, d);
      case EyeStyle.round:
        _roundEye(p, s, face, ex, ey, ew, eh, d);
    }
    // Brow: thicker at the nose, lifting (or frowning) to the outside.
    final by =
        ey -
        eh * (h.eyes == EyeStyle.sharp ? 0.92 : 0.8) -
        (face == FacetFace.talk ? 1.0 : 0);
    final t = h.browThick;
    final inX = ex - d * ew * 0.48, outX = ex + d * ew * 0.56;
    final lift = h.browTilt * ew * 0.3;
    p.poly(
      [
        (inX, by + lift - 0.8 * t),
        (ex + d * ew * 0.1, by - 1.0 * t - lift * 0.2),
        (outX, by - lift + 0.1),
        (outX, by - lift + 0.9),
        (ex + d * ew * 0.1, by + 0.5 * t - lift * 0.2),
        (inX, by + lift + 0.9 * t),
      ],
      h.eyes == EyeStyle.tall
          ? c.hairShade
          : mixColor(c.hairShade, c.line, 0.5),
    );
  }

  // Nose: only a hint, where the model's own nose stands out: shade
  // under the tip and down one side, a touch of light on it.
  final ny = row(h.noseY);
  p.poly([
    (cx + 0.4, ny - 1.6),
    (cx + 1.9, ny + 1),
    (cx - 0.2, ny + 1),
  ], c.skinShade);
  p.rect(cx - 0.9, ny - 1.5, cx + 0.1, ny - 0.5, skinLight);
  if (h.eyes == EyeStyle.sharp) {
    p.rect(
      cx - 1.4 * h.noseW,
      ny + 1,
      cx + 1.9 * h.noseW,
      ny + 1.9,
      c.skinShade,
    );
    p.line(
      cx + 1.3,
      ny - 5 * h.nose,
      cx + 1.9,
      ny - 1,
      mixColor(c.skin, c.skinShade, 0.6),
    );
  }

  // Mouth.
  final my = row(h.mouthY);
  final wide = h.eyes == EyeStyle.round ? 1.3 : 1.0;
  switch (face) {
    case FacetFace.neutral || FacetFace.blink:
      p.path(
        [
          (cx - 2.8 * wide, my - 0.3),
          (cx - 1, my + 0.5),
          (cx + 1, my + 0.5),
          (cx + 2.8 * wide, my - 0.3),
        ],
        mouthLine,
        width: 1.1,
      );
      p.rect(cx - 1.4, my + 1.9, cx + 1.4, my + 2.7, c.skinShade);
    case FacetFace.smile:
      if (h.eyes == EyeStyle.round) {
        // A big open grin with a gap in the teeth.
        final m = [
          (cx - 6.5, my - 2.0),
          (cx + 6.5, my - 2.0),
          (cx + 4.5, my + 2.4),
          (cx, my + 3.8),
          (cx - 4.5, my + 2.4),
        ];
        p.poly(m, 0xFF6E2630);
        p.shape(
          cx - 7,
          my - 2,
          cx + 7,
          my - 0.2,
          (x, y) => _inPoly(m, x, y),
          white,
        );
        p.rect(cx - 0.5, my - 2, cx + 0.5, my - 0.2, 0xFF6E2630);
        p.shape(
          cx - 7,
          my + 1.4,
          cx + 7,
          my + 4,
          (x, y) => _inPoly(m, x, y) && _inEllipse(x, y, cx, my + 3.6, 3.4, 2),
          0xFFE8747C,
        );
      } else {
        p.path(
          [
            (cx - 4.6, my - 1.5),
            (cx - 2.6, my + 0.5),
            (cx, my + 1.2),
            (cx + 2.6, my + 0.5),
            (cx + 4.6, my - 1.5),
          ],
          mouthLine,
          width: 1.15,
        );
        p.rect(cx - 1.5, my + 2.6, cx + 1.5, my + 3.3, c.skinShade);
      }
    case FacetFace.talk:
      bool mouth(double x, double y) =>
          _inEllipse(x, y, cx, my + 0.6, 3.3 * wide, 3.3);
      p.shape(cx - 6, my - 4, cx + 6, my + 5, mouth, 0xFF6E2630);
      p.shape(cx - 6, my - 4, cx + 6, my - 1.4, mouth, white);
      p.shape(
        cx - 6,
        my + 1.6,
        cx + 6,
        my + 5,
        (x, y) => mouth(x, y) && _inEllipse(x, y, cx, my + 3.6, 2.6, 1.9),
        0xFFE8747C,
      );
  }
  // Under the chin and jaw: shade.
  p.rect(0, row(0.02), 64, 64, c.skinShade);

  // The strip the sides and back of the head are coloured from, by height:
  // hair, then skin, then the shade under the jaw.
  final stripHair = switch (s.hair) {
    HairStyle.bob => 0.1,
    HairStyle.spikes => 0.46,
    HairStyle.bucketHat => 0.4,
  };
  // (Skin turns from the lit cheek to the shade under the jaw; hair from
  // its shade up to the lit crown.)
  for (final (x0, x1, k) in [(0.0, 1.5, 0.3), (1.5, 2.8, 0.12)]) {
    p.rect(x0, 0, x1, 64, mixColor(c.skin, c.skinShade, k));
    p.tint(
      x0,
      row(0.45),
      x1,
      64,
      c.skinShade,
      (x, y) => (y - row(0.45)) / (row(0.06) - row(0.45)),
      max: 0.85,
    );
  }
  p.rect(0, 0, 1.5, row(stripHair), c.hairShade);
  p.tint(0, 0, 1.5, row(0.7), c.hair, (x, y) => 1 - y / row(0.7), max: 0.8);
  // (The third strip is the back of the ears.)
  p.rect(2.8, 0, 4, 64, c.skinShade);
  p.rect(0, row(0.03), 4, 64, c.skinShade);
  if (scale == 1) p.to15Bit();
  return p.px;
}

void _tallEye(
  Painter p,
  FacetSpec s,
  FacetFace face,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  if (face == FacetFace.blink) {
    p.path(
      [
        (ex - rx, ey + ry * 0.05),
        (ex - rx * 0.5, ey + ry * 0.42),
        (ex + rx * 0.5, ey + ry * 0.42),
        (ex + rx, ey + ry * 0.05),
      ],
      c.line,
      width: 1.5,
    );
    p.line(
      ex + d * rx,
      ey + ry * 0.05,
      ex + d * (rx + 1.6),
      ey + ry * 0.4,
      c.line,
    );
    p.line(
      ex + d * rx * 0.6,
      ey + ry * 0.4,
      ex + d * (rx * 0.6 + 1),
      ey + ry * 0.75,
      c.line,
    );
    return;
  }
  bool white(double x, double y) =>
      _inEllipse(x, y, ex, ey + 0.9, rx - 0.3, ry - 0.9);
  // Lid and lashes: a thick dark crescent, a flick at the outer corner.
  p.shape(
    ex - rx - 1,
    ey - ry - 1,
    ex + rx + 1,
    ey + ry * 0.2,
    (x, y) => _inEllipse(x, y, ex, ey, rx + 0.7, ry + 0.7),
    c.line,
  );
  if (s.head.lashes) {
    p.poly([
      (ex + d * rx * 0.55, ey - ry * 0.75),
      (ex + d * (rx + 2.6), ey - ry * 0.95),
      (ex + d * (rx + 0.6), ey - ry * 0.05),
    ], c.line);
  }
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry + 1, white, 0xFFFFFFFF);
  p.shape(ex - rx, ey - ry, ex + rx, ey - ry * 0.42, white, 0xFFC4CAE4);
  // Iris: dark rim, deep at the top, bright at the bottom.
  final ix = ex - d * 0.35, iy = ey + 0.7;
  final irx = ew * 0.34, iry = eh * 0.42;
  bool iris(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, irx, iry);
  bool inner(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, irx - 0.9, iry - 0.9);
  p.shape(
    ex - rx,
    ey - ry,
    ex + rx,
    ey + ry + 1,
    iris,
    shadeColor(c.eye, 0.36),
  );
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry + 1, inner, c.eye);
  p.shape(
    ex - rx,
    ey - ry,
    ex + rx,
    iy - iry * 0.05,
    inner,
    shadeColor(c.eye, 0.58),
  );
  p.shape(
    ex - rx,
    iy + iry * 0.42,
    ex + rx,
    ey + ry + 1,
    inner,
    mixColor(c.eye, 0xFFFFFFFF, 0.45),
  );
  p.shape(
    ex - rx,
    ey - ry,
    ex + rx,
    ey + ry,
    (x, y) =>
        inner(x, y) &&
        _inEllipse(x, y, ix, iy - iry * 0.1, irx * 0.36, iry * 0.4),
    shadeColor(c.eye, 0.18),
  );
  // Highlights, on the same side of both eyes.
  p.ellipse(ix - irx * 0.42, iy - iry * 0.5, irx * 0.36, iry * 0.3, 0xFFFFFFFF);
  p.ellipse(ix + irx * 0.45, iy + iry * 0.5, 0.75, 0.75, 0xFFFFFFFF);
  // Lower lid: a short line under the outer half; the crease above.
  p.line(
    ex + d * rx * 0.15,
    ey + ry + 0.3,
    ex + d * rx * 0.8,
    ey + ry * 0.75,
    mixColor(c.skinShade, c.line, 0.45),
    width: 0.9,
  );
  if (face == FacetFace.smile) {
    // Cheeks push the lower lids up.
    p.shape(
      ex - rx - 1,
      ey + ry * 0.45,
      ex + rx + 1,
      ey + ry + 2,
      (x, y) => !_inEllipse(x, y, ex, ey - ry * 0.9, rx * 1.5, ry * 1.62),
      c.skin,
    );
    p.path(
      [
        (ex - rx * 0.8, ey + ry * 0.5),
        (ex, ey + ry * 0.74),
        (ex + rx * 0.8, ey + ry * 0.5),
      ],
      mixColor(c.skinShade, c.line, 0.5),
      width: 0.9,
    );
  }
}

void _sharpEye(
  Painter p,
  FacetSpec s,
  FacetFace face,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  final inX = ex - d * rx, outX = ex + d * rx;
  if (face == FacetFace.blink) {
    p.path(
      [(inX, ey + 0.2), (ex, ey + ry * 0.5), (outX, ey - 0.2)],
      c.line,
      width: 1.5,
    );
    return;
  }
  final squint = face == FacetFace.smile ? 0.7 : 1.0;
  final shape = [
    (inX, ey - ry * 0.35),
    (outX, ey - ry * 0.95),
    (outX - d * 0.4, ey + ry * 0.3 * squint),
    (ex + d * rx * 0.2, ey + ry * 0.95 * squint),
    (inX + d * 1.2, ey + ry * 0.6 * squint),
  ];
  bool white(double x, double y) => _inPoly(shape, x, y);
  // The lid: one heavy angled stroke.
  p.poly([
    (inX - d * 0.6, ey - ry * 0.35 - 1.1),
    (outX + d * 1.6, ey - ry * 0.95 - 1.7),
    (outX + d * 0.4, ey - ry * 0.95 + 0.9),
    (inX, ey - ry * 0.35 + 0.6),
  ], c.line);
  p.shape(
    ex - rx - 1,
    ey - ry - 1,
    ex + rx + 1,
    ey + ry + 1,
    white,
    0xFFFFFFFF,
  );
  p.shape(
    ex - rx - 1,
    ey - ry - 1,
    ex + rx + 1,
    ey - ry * 0.25,
    white,
    0xFFC4CAE4,
  );
  final ix = ex - d * 0.3, iy = ey - ry * 0.05;
  final ir = ry * 1.05;
  bool iris(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, ir, ir * 1.1);
  bool inner(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, ir - 0.8, ir * 1.1 - 0.8);
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry, iris, shadeColor(c.eye, 0.34));
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry, inner, c.eye);
  p.shape(ex - rx, ey - ry, ex + rx, iy, inner, shadeColor(c.eye, 0.6));
  p.shape(
    ex - rx,
    ey - ry,
    ex + rx,
    ey + ry,
    (x, y) => inner(x, y) && _inEllipse(x, y, ix, iy, ir * 0.36, ir * 0.42),
    shadeColor(c.eye, 0.15),
  );
  p.ellipse(ix - ir * 0.4, iy - ir * 0.35, 0.95, 0.95, 0xFFFFFFFF);
  p.line(
    ex - d * rx * 0.1,
    ey + ry * squint + 0.3,
    outX - d * 0.5,
    ey + ry * 0.4 * squint + 0.3,
    mixColor(c.skinShade, c.line, 0.45),
    width: 0.9,
  );
}

void _roundEye(
  Painter p,
  FacetSpec s,
  FacetFace face,
  double ex0,
  double ey0,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  // On whole texels, so the PS1 page keeps the shapes whole: a dark lid
  // over the top only, a big dark iris with a warm glow low in it, one
  // square highlight. (An outline all round turns to noise that small.)
  final ex = ex0.roundToDouble(), ey = ey0.roundToDouble();
  final rx = (ew).round() / 2, ry = (eh).round() / 2;
  if (face == FacetFace.blink || face == FacetFace.smile) {
    // Shut tight, arching up when grinning.
    final up = face == FacetFace.smile ? -1.0 : 1.0;
    p.path(
      [
        (ex - rx, ey + up * ry * 0.3),
        (ex - rx * 0.5, ey - up * ry * 0.12),
        (ex + rx * 0.5, ey - up * ry * 0.12),
        (ex + rx, ey + up * ry * 0.3),
      ],
      c.line,
      width: 1.6,
    );
    return;
  }
  bool white(double x, double y) => _inEllipse(x, y, ex, ey + 0.5, rx, ry);
  p.shape(
    ex - rx - 2,
    ey - ry - 2,
    ex + rx + 2,
    ey - ry * 0.2,
    (x, y) => _inEllipse(x, y, ex, ey + 0.2, rx + 0.9, ry + 1.3),
    c.line,
  );
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry + 1, white, 0xFFFFFFFF);
  p.shape(ex - rx, ey - ry, ex + rx, ey - ry * 0.5, white, 0xFFC4CAE4);
  final ix = ex - d * 0.5, iy = ey + 0.5;
  final irx = rx * 0.7, iry = ry * 0.78;
  bool iris(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, irx, iry);
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry + 1, iris, shadeColor(c.eye, 0.4));
  p.shape(
    ex - rx,
    iy + iry * 0.1,
    ex + rx,
    ey + ry + 1,
    (x, y) =>
        iris(x, y) &&
        _inEllipse(x, y, ix, iy + iry * 0.2, irx * 0.72, iry * 0.7),
    mixColor(c.eye, 0xFFF0A860, 0.5),
  );
  p.shape(
    ex - rx,
    ey - ry,
    ex + rx,
    ey + ry,
    (x, y) =>
        iris(x, y) && _inEllipse(x, y, ix, iy - 0.3, irx * 0.42, iry * 0.42),
    shadeColor(c.eye, 0.16),
  );
  final hx = (ix - irx * 0.75).roundToDouble(),
      hy = (iy - iry * 0.8).roundToDouble();
  p.rect(hx, hy, hx + 2, hy + 2, 0xFFFFFFFF);
  // The lower lid: a soft line under the outer half.
  p.line(
    ex - d * rx * 0.2,
    ey + ry + 1.1,
    ex + d * rx * 0.8,
    ey + ry + 0.5,
    mixColor(c.skinShade, c.line, 0.3),
    width: 0.9,
  );
}
