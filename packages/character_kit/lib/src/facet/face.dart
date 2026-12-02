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

enum _Eyes { open, shut, cheeks, arcs }

enum _Mouth {
  flat,
  smile,
  talk,
  frown,
  smirk,
  pout,
  wavy,
  grit,
  round,
  wide,
  teeth,
  shut,
  laugh,
  wail,
  yuck,
  aside,
}

/// What a face is made of. [eyes] 'cheeks' is the style's own smiling
/// eye, 'arcs' eyes shut in happy arches; [wink] shuts one eye (the side
/// it is on: 1 the character's left). [open] and [iris] scale the eye and
/// its iris, [lookX] / [lookY] move the gaze (texels). [lidIn] / [lidOut]
/// lower the upper lid over the inner / outer end of the eye (0..1 of its
/// height). Brows: [browRaise] lifts both, [browCock] the character's
/// left one more, [browTilt] turns them (above 0: a frown).
class _Look {
  const _Look({
    this.eyes = _Eyes.open,
    this.wink = 0,
    this.open = 1,
    this.iris = 1,
    this.lookX = 0,
    this.lookY = 0,
    this.lidIn = 0,
    this.lidOut = 0,
    this.browRaise = 0,
    this.browCock = 0,
    this.browTilt = 0,
    this.mouth = _Mouth.flat,
    this.blush = 0,
    this.tears = 0,
    this.sweat = false,
    this.anger = false,
    this.sparkle = false,
    this.gloom = false,
  });
  final _Eyes eyes;
  final _Mouth mouth;
  final double wink, open, iris, lookX, lookY, lidIn, lidOut;
  final double browRaise, browCock, browTilt;
  final int blush, tears;
  final bool sweat, anger, sparkle, gloom;
}

const _looks = <FacetFace, _Look>{
  FacetFace.neutral: _Look(),
  FacetFace.smile: _Look(eyes: _Eyes.cheeks, mouth: _Mouth.smile, blush: 1),
  FacetFace.blink: _Look(eyes: _Eyes.shut),
  FacetFace.talk: _Look(browRaise: 1.0, mouth: _Mouth.talk),
  FacetFace.angry: _Look(
    lidIn: 0.36,
    lidOut: 0.04,
    browTilt: 1.1,
    browRaise: -1.6,
    mouth: _Mouth.grit,
    anger: true,
  ),
  FacetFace.sad: _Look(
    lidOut: 0.22,
    lookY: 0.8,
    browTilt: -1.0,
    browRaise: 0.6,
    mouth: _Mouth.frown,
    tears: 1,
  ),
  FacetFace.crying: _Look(
    eyes: _Eyes.shut,
    browTilt: -1.1,
    browRaise: 0.4,
    mouth: _Mouth.wail,
    blush: 1,
    tears: 2,
  ),
  FacetFace.surprised: _Look(
    open: 1.14,
    iris: 0.76,
    browRaise: 2.4,
    mouth: _Mouth.round,
  ),
  FacetFace.scared: _Look(
    open: 1.16,
    iris: 0.52,
    browTilt: -0.9,
    browRaise: 1.8,
    mouth: _Mouth.wail,
    sweat: true,
    gloom: true,
  ),
  FacetFace.worried: _Look(
    lookX: -0.8,
    browTilt: -0.8,
    browRaise: 0.9,
    mouth: _Mouth.wavy,
    sweat: true,
  ),
  FacetFace.determined: _Look(
    lidIn: 0.24,
    browTilt: 0.8,
    browRaise: -1.0,
    mouth: _Mouth.shut,
  ),
  FacetFace.smirk: _Look(
    lidIn: 0.16,
    lidOut: 0.16,
    browCock: 1.6,
    browTilt: 0.3,
    mouth: _Mouth.smirk,
  ),
  FacetFace.winkLeft: _Look(wink: 1, mouth: _Mouth.smile, blush: 1),
  FacetFace.winkRight: _Look(wink: -1, mouth: _Mouth.smile, blush: 1),
  FacetFace.laughing: _Look(
    eyes: _Eyes.arcs,
    browRaise: 1.2,
    mouth: _Mouth.laugh,
    blush: 1,
  ),
  FacetFace.pout: _Look(
    lidIn: 0.18,
    lookX: 1.0,
    browTilt: 0.6,
    browRaise: -0.6,
    mouth: _Mouth.pout,
    blush: 1,
  ),
  FacetFace.sleepy: _Look(
    lidIn: 0.52,
    lidOut: 0.52,
    lookY: 0.6,
    browTilt: -0.3,
    mouth: _Mouth.round,
  ),
  FacetFace.embarrassed: _Look(
    lookX: 1.0,
    lookY: 0.7,
    browTilt: -0.6,
    browRaise: 0.5,
    mouth: _Mouth.wavy,
    blush: 2,
    sweat: true,
  ),
  FacetFace.disgusted: _Look(
    lidIn: 0.3,
    lidOut: 0.3,
    browTilt: 0.5,
    browCock: -1.2,
    mouth: _Mouth.yuck,
    gloom: true,
  ),
  FacetFace.excited: _Look(
    open: 1.08,
    iris: 1.08,
    browRaise: 1.6,
    mouth: _Mouth.laugh,
    blush: 1,
    sparkle: true,
  ),
  FacetFace.thinking: _Look(
    lookX: 1.3,
    lookY: -1.1,
    browCock: 1.6,
    mouth: _Mouth.aside,
  ),
  FacetFace.mouthA: _Look(browRaise: 1.0, mouth: _Mouth.wide),
  FacetFace.mouthO: _Look(browRaise: 0.5, mouth: _Mouth.round),
  FacetFace.mouthE: _Look(mouth: _Mouth.teeth),
  FacetFace.mouthClosed: _Look(mouth: _Mouth.shut),
};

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
  final look = _looks[face]!;
  const dark = 0xFF6E2630, tongue = 0xFFE8747C;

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
  if (h.sidePaint) {
    // Sideburns: the short hair of the head's sides (see the body page's
    // side picture) comes round onto the cheeks' edges, to a point.
    final under = mixColor(c.hair, c.hairShade, 0.6);
    for (final d in [-1.0, 1.0]) {
      double edgeX(double y) =>
          cx + d * headOutline(s, y).$1 / h.height * _page;
      p.poly([
        (edgeX(0.6) - d * 7, 0),
        (edgeX(0.6) - d * 5.5, row(0.62)),
        (edgeX(0.5) - d * 2.2, row(0.47)),
        (edgeX(0.45) + d * 2, row(0.5)),
        (edgeX(0.6) + d * 2, 0),
      ], under);
      p.line(
        edgeX(0.6) - d * 4.4,
        row(0.7),
        edgeX(0.5) - d * 2.6,
        row(0.5),
        c.hairShade,
        width: 0.9,
      );
    }
  }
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
    final strong = look.blush == 1;
    p.ellipse(bx, blushY, 4.6, 2.3, c.blush, dither: 0.5);
    p.ellipse(bx, blushY, strong ? 3.6 : 2.4, strong ? 1.7 : 1.0, c.blush);
    if (look.blush > 1) {
      // Burning cheeks: a wide flush with hatching.
      p.ellipse(bx, blushY, 6.4, 3.3, c.blush, dither: 0.5);
      p.ellipse(bx, blushY, 5, 2.4, c.blush);
      for (final o in [-3.0, 0.0, 3.0]) {
        p.line(
          bx + o - 0.8,
          blushY + 1.6,
          bx + o + 0.8,
          blushY - 1.6,
          mixColor(c.blush, dark, 0.35),
          width: 0.9,
        );
      }
    }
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
    final mode = look.wink == d ? _Eyes.shut : look.eyes;
    if (mode == _Eyes.arcs) {
      // Shut in a happy arch.
      p.path(
        [
          (ex - ew * 0.5, ey + eh * 0.16),
          (ex - ew * 0.25, ey - eh * 0.1),
          (ex + ew * 0.25, ey - eh * 0.1),
          (ex + ew * 0.5, ey + eh * 0.16),
        ],
        c.line,
        width: 1.6,
      );
    } else {
      final eo = eh * look.open;
      switch (h.eyes) {
        case EyeStyle.tall:
          _tallEye(p, s, mode, look, ex, ey, ew, eo, d);
        case EyeStyle.sharp:
          _sharpEye(p, s, mode, look, ex, ey, ew, eo, d);
        case EyeStyle.round:
          _roundEye(p, s, mode, look, ex, ey, ew, eo, d);
      }
      if (mode != _Eyes.shut) _eyeExtras(p, s, look, ex, ey, ew, eo, d);
    }
    if (look.tears > 0) _tears(p, s, look, ex, ey, ew, eh, d, row(0.07));
    // Brow: thicker at the nose, lifting (or frowning) to the outside.
    final by =
        ey -
        eh * (h.eyes == EyeStyle.sharp ? 0.92 : 0.8) -
        look.browRaise -
        (d > 0 ? look.browCock : 0);
    final t = h.browThick;
    final inX = ex - d * ew * 0.48, outX = ex + d * ew * 0.56;
    final lift = (h.browTilt + look.browTilt) * ew * 0.3;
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
  switch (look.mouth) {
    case _Mouth.flat:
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
    case _Mouth.smile:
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
    case _Mouth.talk:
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
    case _Mouth.frown:
      p.path(
        [
          (cx - 3.4 * wide, my + 1.3),
          (cx - 1.4, my - 0.1),
          (cx + 1.4, my - 0.1),
          (cx + 3.4 * wide, my + 1.3),
        ],
        mouthLine,
        width: 1.1,
      );
      p.rect(cx - 1.4, my + 2, cx + 1.4, my + 2.8, c.skinShade);
    case _Mouth.smirk:
      p.path(
        [
          (cx - 3 * wide, my + 0.5),
          (cx, my + 0.7),
          (cx + 2.6 * wide, my - 0.2),
          (cx + 4.4 * wide, my - 1.9),
        ],
        mouthLine,
        width: 1.15,
      );
      p.line(cx + 4.6 * wide, my - 3, cx + 5.4 * wide, my - 1.2, c.skinShade);
      p.rect(cx - 1.2, my + 2.2, cx + 1.8, my + 3, c.skinShade);
    case _Mouth.pout:
      p.path(
        [(cx - 2, my + 0.9), (cx, my - 0.5), (cx + 2, my + 0.9)],
        mouthLine,
        width: 1.2,
      );
      p.rect(cx - 1.7, my + 2, cx + 1.7, my + 3, c.skinShade);
      p.rect(cx - 0.6, my + 0.9, cx + 0.6, my + 1.7, skinLight);
    case _Mouth.wavy:
      p.path(
        [
          (cx - 4.2, my + 0.2),
          (cx - 2.1, my - 0.9),
          (cx, my + 0.7),
          (cx + 2.1, my - 0.9),
          (cx + 4.2, my + 0.2),
        ],
        mouthLine,
        width: 1.1,
      );
    case _Mouth.grit:
      // Teeth bared, clenched.
      final g = [
        (cx - 4.4 * wide, my - 1.6),
        (cx + 4.4 * wide, my - 1.6),
        (cx + 3.6 * wide, my + 2.2),
        (cx - 3.6 * wide, my + 2.2),
      ];
      p.poly(g, dark);
      p.shape(
        cx - 5 * wide + 0.9,
        my - 0.8,
        cx + 5 * wide - 0.9,
        my + 1.4,
        (x, y) => _inPoly(g, x, y),
        white,
      );
      for (var x = cx - 3; x <= cx + 3.1; x += 2) {
        p.rect(x - 0.3, my - 0.8, x + 0.3, my + 1.4, c.sockShade);
      }
      p.rect(cx - 4 * wide, my + 0.1, cx + 4 * wide, my + 0.6, c.sockShade);
    case _Mouth.round:
      bool o(double x, double y) => _inEllipse(x, y, cx, my + 0.8, 2.3, 2.9);
      p.shape(cx - 4, my - 3, cx + 4, my + 5, o, dark);
      p.shape(
        cx - 4,
        my + 1.8,
        cx + 4,
        my + 5,
        (x, y) => o(x, y) && _inEllipse(x, y, cx, my + 3.6, 1.8, 1.5),
        tongue,
      );
    case _Mouth.wide:
      bool a(double x, double y) =>
          _inEllipse(x, y, cx, my + 1.2, 3.8 * wide, 4.4);
      p.shape(cx - 7, my - 4, cx + 7, my + 6, a, dark);
      p.shape(cx - 7, my - 4, cx + 7, my - 1.6, a, white);
      p.shape(
        cx - 7,
        my + 2.4,
        cx + 7,
        my + 6,
        (x, y) => a(x, y) && _inEllipse(x, y, cx, my + 5, 3, 2.4),
        tongue,
      );
    case _Mouth.teeth:
      // Lips drawn back: both rows of teeth.
      final e = [
        (cx - 5 * wide, my - 1.5),
        (cx + 5 * wide, my - 1.5),
        (cx + 3.8 * wide, my + 2.4),
        (cx - 3.8 * wide, my + 2.4),
      ];
      p.poly(e, dark);
      bool inE(double x, double y) => _inPoly(e, x, y);
      p.shape(cx - 7, my - 1.5, cx + 7, my - 0.1, inE, white);
      p.shape(cx - 7, my + 1.3, cx + 7, my + 2.4, inE, c.sock);
    case _Mouth.shut:
      // Lips pressed together: a short firm line, tucked in at the ends.
      p.rect(cx - 2.2 * wide, my - 0.5, cx + 2.2 * wide, my + 0.8, mouthLine);
      for (final d in [-1.0, 1.0]) {
        p.rect(
          cx + d * 2.2 * wide - 0.5,
          my + 0.8,
          cx + d * 2.2 * wide + 0.5,
          my + 1.8,
          c.skinShade,
        );
      }
      p.rect(cx - 1.2, my + 2.4, cx + 1.2, my + 3.2, c.skinShade);
    case _Mouth.laugh:
      final l = [
        (cx - 6, my - 2.2),
        (cx + 6, my - 2.2),
        (cx + 4.6, my + 2.6),
        (cx, my + 4.4),
        (cx - 4.6, my + 2.6),
      ];
      bool inL(double x, double y) => _inPoly(l, x, y);
      p.poly(l, dark);
      p.shape(cx - 7, my - 2.2, cx + 7, my - 0.4, inL, white);
      p.shape(
        cx - 7,
        my + 1.4,
        cx + 7,
        my + 5,
        (x, y) => inL(x, y) && _inEllipse(x, y, cx, my + 4.2, 3.4, 2.2),
        tongue,
      );
    case _Mouth.wail:
      // Open and turned down, trembling.
      final v = [
        (cx - 4.6, my + 1),
        (cx - 2.2, my - 1.6),
        (cx, my - 1),
        (cx + 2.2, my - 1.6),
        (cx + 4.6, my + 1),
        (cx + 3.2, my + 3.8),
        (cx - 3.2, my + 3.8),
      ];
      p.poly(v, dark);
      p.shape(
        cx - 5,
        my + 2,
        cx + 5,
        my + 4,
        (x, y) => _inPoly(v, x, y) && _inEllipse(x, y, cx, my + 4, 2.6, 1.6),
        tongue,
      );
    case _Mouth.yuck:
      p.path(
        [
          (cx - 4, my + 1),
          (cx - 2, my - 0.8),
          (cx, my + 0.3),
          (cx + 2, my - 0.8),
          (cx + 4, my + 1),
        ],
        mouthLine,
        width: 1.2,
      );
      p.ellipse(cx + 1.4, my + 2.2, 1.7, 1.9, tongue);
      p.line(cx + 1.4, my + 1.2, cx + 1.4, my + 3, dark, width: 0.7);
    case _Mouth.aside:
      p.path(
        [(cx + 0.4, my + 0.5), (cx + 2.4, my + 0.2), (cx + 4.2, my - 0.6)],
        mouthLine,
        width: 1.2,
      );
      p.rect(cx + 0.8, my + 2, cx + 3, my + 2.8, c.skinShade);
  }
  _marks(p, s, look, row);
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
  _Eyes mode,
  _Look look,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  if (mode == _Eyes.shut) {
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
  final ix = ex - d * 0.35 + look.lookX, iy = ey + 0.7 + look.lookY;
  final irx = ew * 0.34 * look.iris, iry = eh * 0.42 * look.iris;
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
  if (mode == _Eyes.cheeks) {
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
  _Eyes mode,
  _Look look,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  final inX = ex - d * rx, outX = ex + d * rx;
  if (mode == _Eyes.shut) {
    p.path(
      [(inX, ey + 0.2), (ex, ey + ry * 0.5), (outX, ey - 0.2)],
      c.line,
      width: 1.5,
    );
    return;
  }
  final squint = mode == _Eyes.cheeks ? 0.7 : 1.0;
  final shape = [
    (inX, ey - ry * 0.35),
    (outX, ey - ry * 0.95),
    (outX - d * 0.4, ey + ry * 0.3 * squint),
    (ex + d * rx * 0.2, ey + ry * 0.95 * squint),
    (inX + d * 1.2, ey + ry * 0.6 * squint),
  ];
  bool white(double x, double y) => _inPoly(shape, x, y);
  // The lid: one heavy angled stroke, turning down the outer corner (two
  // texels thick, so it survives the PS1 page seen small).
  p.poly([
    (inX - d * 0.6, ey - ry * 0.35 - 1.6),
    (outX + d * 1.8, ey - ry * 0.95 - 2.2),
    (outX + d * 1.2, ey + ry * 0.2 * squint),
    (outX - d * 0.2, ey + ry * 0.3 * squint),
    (outX - d * 0.2, ey - ry * 0.95 + 0.4),
    (inX, ey - ry * 0.35 + 0.5),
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
    ey - ry * 0.3,
    white,
    0xFFC4CAE4,
  );
  // A big iris: dark rim, deep at the top, glowing low, two highlights.
  final ix = ex - d * 0.4 + look.lookX, iy = ey - ry * 0.05 + look.lookY;
  final ir = (rx * 0.6 < ry * 0.95 ? rx * 0.6 : ry * 0.95) * look.iris;
  final iry = ir * 1.2;
  bool iris(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, ir, iry);
  bool inner(double x, double y) =>
      white(x, y) && _inEllipse(x, y, ix, iy, ir - 0.9, iry - 0.9);
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry, iris, shadeColor(c.eye, 0.34));
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry, inner, c.eye);
  p.shape(ex - rx, ey - ry, ex + rx, iy, inner, shadeColor(c.eye, 0.6));
  p.shape(
    ex - rx,
    iy + iry * 0.4,
    ex + rx,
    ey + ry,
    inner,
    mixColor(c.eye, 0xFFFFFFFF, 0.45),
  );
  p.shape(
    ex - rx,
    ey - ry,
    ex + rx,
    ey + ry,
    (x, y) => inner(x, y) && _inEllipse(x, y, ix, iy, ir * 0.36, iry * 0.4),
    shadeColor(c.eye, 0.15),
  );
  final hx = (ix - ir * 0.75).roundToDouble(),
      hy = (iy - iry * 0.7).roundToDouble();
  p.rect(hx, hy, hx + 2, hy + 2, 0xFFFFFFFF);
  p.ellipse(ix + ir * 0.45, iy + iry * 0.5, 0.75, 0.75, 0xFFFFFFFF);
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
  _Eyes mode,
  _Look look,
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
  if (mode == _Eyes.shut || mode == _Eyes.cheeks) {
    // Shut tight, arching up when grinning.
    final up = mode == _Eyes.cheeks ? -1.0 : 1.0;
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
  final ix = ex - d * 0.5 + look.lookX, iy = ey + 0.5 + look.lookY;
  final irx = rx * 0.7 * look.iris, iry = ry * 0.78 * look.iris;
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

/// What goes over an open eye: a lowered lid, sparkles.
void _eyeExtras(
  Painter p,
  FacetSpec s,
  _Look look,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  if (look.lidIn > 0 || look.lidOut > 0) {
    // The upper lid comes down over the eye: skin, with a heavy edge.
    final inX = ex - d * (rx + 1.2), outX = ex + d * (rx + 2.8);
    final top = ey - ry - 1.4;
    final yIn = ey - ry - 0.6 + look.lidIn * eh,
        yOut = ey - ry - 0.6 + look.lidOut * eh;
    p.poly([(inX, top), (outX, top), (outX, yOut), (inX, yIn)], c.skin);
    p.line(
      ex - d * (rx + 0.4),
      yIn + (yOut - yIn) * 0.1,
      ex + d * (rx + 1),
      yOut - (yOut - yIn) * 0.1,
      c.line,
      width: 1.6,
    );
  }
  if (look.sparkle) {
    // Stars in the eyes.
    const w = 0xFFFFFFFF;
    final sx = (ex - rx * 0.28).roundToDouble() + 0.5,
        sy = (ey - ry * 0.2).roundToDouble() + 0.5;
    p.rect(sx - 0.5, sy - 2.5, sx + 0.5, sy + 2.5, w);
    p.rect(sx - 2.5, sy - 0.5, sx + 2.5, sy + 0.5, w);
    p.rect(sx - 1.5, sy - 1.5, sx + 1.5, sy + 1.5, w);
    final tx = (ex + rx * 0.4).roundToDouble() + 0.5,
        ty = (ey + ry * 0.45).roundToDouble() + 0.5;
    p.rect(tx - 0.5, ty - 1.5, tx + 0.5, ty + 1.5, w);
    p.rect(tx - 1.5, ty - 0.5, tx + 1.5, ty + 0.5, w);
  }
}

const _tear = 0xFF8FD0FF, _tearLight = 0xFFE4F6FF;

/// Tears: a drop welling at the outer corner (1), or streaming down the
/// cheek to [chin] (2).
void _tears(
  Painter p,
  FacetSpec s,
  _Look look,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
  double chin,
) {
  if (look.tears == 1) {
    final x = ex + d * ew * 0.38, y = ey + eh * 0.5 + 1.6;
    p.poly([(x, y - 2.6), (x + 1.7, y + 0.6), (x - 1.7, y + 0.6)], _tear);
    p.ellipse(x, y + 0.6, 1.7, 1.6, _tear);
    p.rect(x - 0.9, y - 0.2, x, y + 0.8, _tearLight);
    return;
  }
  final x = ex + d * ew * 0.1, y0 = ey + eh * 0.2;
  p.poly([
    (x - 1.5, y0),
    (x + 1.5, y0),
    (x + 2 + d * 1.5, chin - 2),
    (x - 2 + d * 1.5, chin - 2),
  ], _tear);
  p.ellipse(x + d * 1.5, chin - 2, 2.3, 2, _tear);
  p.line(x - 0.5, y0 + 1, x - 0.6 + d * 1.2, chin - 3, _tearLight, width: 0.9);
}

/// Marks round the face: a bead of sweat, an anger vein, gloom lines,
/// sparkles beside the cheeks.
void _marks(Painter p, FacetSpec s, _Look look, double Function(double) row) {
  final h = s.head;
  const cx = _page / 2;
  final half = headOutline(s, 0.6).$1 / h.height * _page;
  if (look.sweat) {
    final x = cx + half - 6, y = row(h.eyeY + h.eyeH * 0.2);
    p.poly([(x, y - 3.4), (x + 1.9, y + 0.6), (x - 1.9, y + 0.6)], _tear);
    p.ellipse(x, y + 0.7, 1.9, 1.8, _tear);
    p.rect(x - 1, y - 0.2, x, y + 1, _tearLight);
  }
  if (look.anger) {
    // The cross of a throbbing vein, on the brow.
    final x = cx + half - 7.5, y = row(h.eyeY + h.eyeH * 0.95);
    const red = 0xFFE0283C;
    for (final (dx, dy) in [
      (-1.0, -1.0),
      (1.0, -1.0),
      (-1.0, 1.0),
      (1.0, 1.0),
    ]) {
      p.path(
        [
          (x + dx * 2.6, y + dy * 0.8),
          (x + dx * 0.9, y + dy * 0.9),
          (x + dx * 0.8, y + dy * 2.6),
        ],
        red,
        width: 1.1,
      );
    }
  }
  if (look.gloom) {
    // A chill down the brow: cold lines falling from the hairline.
    const cold = 0xFF5C6CB0;
    final y0 = row(h.eyeY + h.eyeH * 1.5);
    for (final (i, len) in [5.5, 7.5, 6.0, 4.5].indexed) {
      final x = cx + half - 15 + i * 2.6;
      p.rect(x - 0.45, y0, x + 0.45, y0 + len, cold);
    }
  }
  if (look.sparkle) {
    const gold = 0xFFFFE070;
    for (final (dx, dy, r) in [(-1.0, 0.1, 2.0), (1.0, 0.16, 1.5)]) {
      final x = (cx + dx * (half - 4.5)).roundToDouble() + 0.5,
          y = row(h.eyeY - h.eyeH * (0.9 + dy)).roundToDouble() + 0.5;
      p.rect(x - 0.5, y - r - 0.5, x + 0.5, y + r + 0.5, gold);
      p.rect(x - r - 0.5, y - 0.5, x + r + 0.5, y + 0.5, gold);
    }
  }
}
