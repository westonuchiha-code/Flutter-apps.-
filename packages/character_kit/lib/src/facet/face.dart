import 'dart:math' as math;
import 'dart:typed_data';

import 'body.dart';
import 'emotion.dart';
import 'face_gags.dart';
import 'face_parts.dart';
import 'hair_paint.dart';
import 'lashes.dart';
import 'mesh.dart';
import 'painter.dart';
import 'parts.dart';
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

const _both = FaceState.both;

/// The part-by-part face behind each of the named [FacetFace]s.
final _faceStates = <FacetFace, FaceState>{
  FacetFace.neutral: FaceState.neutral,
  FacetFace.smile: _both(
    eyes: EyeState(smile: 1),
    mouth: MouthShape.smile,
    blush: 1,
  ),
  FacetFace.blink: _both(eyes: EyeState(open: 0)),
  FacetFace.talk: _both(brows: BrowState(raise: 1.0), mouth: MouthShape.talk),
  FacetFace.angry: _both(
    eyes: EyeState(lidIn: 0.36, lidOut: 0.04),
    brows: BrowState(raise: -1.6, tilt: 1.1),
    mouth: MouthShape.grit,
    anger: 1,
  ),
  FacetFace.sad: _both(
    eyes: EyeState(lidOut: 0.22),
    brows: BrowState(raise: 0.6, tilt: -1.0),
    gazeY: 0.8,
    mouth: MouthShape.frown,
    tears: 1,
  ),
  FacetFace.crying: _both(
    eyes: EyeState(open: 0),
    brows: BrowState(raise: 0.4, tilt: -1.1),
    mouth: MouthShape.wail,
    blush: 1,
    tears: 2,
  ),
  FacetFace.surprised: _both(
    eyes: EyeState(open: 1.14, pupil: 0.76),
    brows: BrowState(raise: 2.4),
    mouth: MouthShape.round,
  ),
  FacetFace.scared: _both(
    eyes: EyeState(open: 1.16, pupil: 0.52),
    brows: BrowState(raise: 1.8, tilt: -0.9),
    mouth: MouthShape.wail,
    sweat: 1,
    gloom: 1,
  ),
  FacetFace.worried: _both(
    brows: BrowState(raise: 0.9, tilt: -0.8),
    gazeX: -0.8,
    mouth: MouthShape.wavy,
    sweat: 1,
  ),
  FacetFace.determined: _both(
    eyes: EyeState(lidIn: 0.24),
    brows: BrowState(raise: -1.0, tilt: 0.8),
    mouth: MouthShape.shut,
  ),
  FacetFace.smirk: FaceState(
    browL: BrowState(raise: 1.6, tilt: 0.3),
    browR: BrowState(tilt: 0.3),
    eyeL: EyeState(lidIn: 0.16, lidOut: 0.16),
    eyeR: EyeState(lidIn: 0.16, lidOut: 0.16),
    mouth: MouthShape.smirk,
  ),
  FacetFace.winkLeft: FaceState(
    eyeL: EyeState(open: 0),
    mouth: MouthShape.smile,
    blush: 1,
  ),
  FacetFace.winkRight: FaceState(
    eyeR: EyeState(open: 0),
    mouth: MouthShape.smile,
    blush: 1,
  ),
  FacetFace.laughing: _both(
    eyes: EyeState(happy: 1),
    brows: BrowState(raise: 1.2),
    mouth: MouthShape.laugh,
    blush: 1,
  ),
  FacetFace.pout: _both(
    eyes: EyeState(lidIn: 0.18),
    brows: BrowState(raise: -0.6, tilt: 0.6),
    gazeX: 1.0,
    mouth: MouthShape.pout,
    blush: 1,
  ),
  FacetFace.sleepy: _both(
    eyes: EyeState(lidIn: 0.52, lidOut: 0.52),
    brows: BrowState(tilt: -0.3),
    gazeY: 0.6,
    mouth: MouthShape.round,
  ),
  FacetFace.embarrassed: _both(
    brows: BrowState(raise: 0.5, tilt: -0.6),
    gazeX: 1.0,
    gazeY: 0.7,
    mouth: MouthShape.wavy,
    blush: 2,
    sweat: 1,
  ),
  FacetFace.disgusted: FaceState(
    browL: BrowState(raise: -1.2, tilt: 0.5),
    browR: BrowState(tilt: 0.5),
    eyeL: EyeState(lidIn: 0.3, lidOut: 0.3),
    eyeR: EyeState(lidIn: 0.3, lidOut: 0.3),
    mouth: MouthShape.yuck,
    gloom: 1,
  ),
  FacetFace.excited: _both(
    eyes: EyeState(open: 1.08, pupil: 1.08, sparkle: 1),
    brows: BrowState(raise: 1.6),
    mouth: MouthShape.laugh,
    blush: 1,
    shine: 1,
  ),
  FacetFace.thinking: FaceState(
    browL: BrowState(raise: 1.6),
    gazeX: 1.3,
    gazeY: -1.1,
    mouth: MouthShape.aside,
  ),
  FacetFace.mouthA: _both(brows: BrowState(raise: 1.0), mouth: MouthShape.wide),
  FacetFace.mouthO: _both(
    brows: BrowState(raise: 0.5),
    mouth: MouthShape.round,
  ),
  FacetFace.mouthE: _both(mouth: MouthShape.teeth),
  FacetFace.mouthClosed: _both(mouth: MouthShape.shut),
};

/// The part-by-part face behind [face] (the named faces are presets of
/// the emotion system).
FaceState faceStateOf(FacetFace face) => _faceStates[face]!;

/// Paints the face picture of [s] wearing [face] (the same picture its
/// state paints).
Uint32List paintFace(FacetSpec s, FacetFace face, int scale) =>
    paintFaceState(s, faceStateOf(face).quantised, scale);

/// Paints the face picture of [s] wearing [look] (as it is; round it with
/// [FaceState.quantised] first to share pictures): the head seen from the
/// front, chin at the bottom edge, crown at the top ([scale] device pixels
/// per PS1 texel).
Uint32List paintFaceState(FacetSpec s, FaceState look, int scale) {
  final p = Painter(_page, scale)..region(TexRect(0, 0, 64, 64));
  final c = s.palette, h = s.head;
  double row(double y) => _page - y * _page;
  const cx = _page / 2;
  final white = 0xFFFFFFFF;
  final mouthLine = mixColor(c.skinShade, c.line, 0.6);
  final skinLight = mixColor(c.skin, white, 0.45);
  const dark = 0xFF6E2630, tongue = 0xFFE8747C;

  p.fill(c.skin);
  // Hair above the hairline and its shadow on the forehead (ragged, like
  // the fringe that casts it).
  final hairPart = FacetParts.hairOf(s);
  final hairline = row(hairPart.hairline);
  final shadow = <(double, double)>[(0, 0), (64, 0)];
  final edge = hairPart.fringeShadow;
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
    // (Clipped sides: stubble, thinning out; bare: none.)
    final cut = hairPart.sideCut;
    final under = cut == null
        ? mixColor(c.hair, c.hairShade, 0.6)
        : stubbleColor(c);
    for (final d in [-1.0, 1.0]) {
      if (cut == 'bare' || cut == 'shadow') break;
      double edgeX(double y) =>
          cx + d * headOutline(s, y).$1 / h.height * _page;
      p.poly(
        [
          (edgeX(0.6) - d * 7, 0),
          (edgeX(0.6) - d * 5.5, row(0.62)),
          (edgeX(0.5) - d * 2.2, row(0.47)),
          (edgeX(0.45) + d * 2, row(0.5)),
          (edgeX(0.6) + d * 2, 0),
        ],
        under,
        opacity: cut == null ? 1 : 0.55,
      );
      if (cut != null) continue;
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
    final strong = look.blush >= 0.5 && look.blush < 1.5;
    if (!paintBlush(p, s, look, cx, bx, blushY, d)) {
      p.ellipse(bx, blushY, 4.6, 2.3, c.blush, dither: 0.5);
      p.ellipse(bx, blushY, strong ? 3.6 : 2.4, strong ? 1.7 : 1.0, c.blush);
    }
    if (look.blush >= 1.5) {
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
      if (look.blush >= 2.5 && d > 0) {
        // Right across the nose.
        p.rect(cx - 8, blushY - 1, cx + 8, blushY + 1, c.blush, dither: 0.5);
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

  paintFaceMarks(
    p,
    s,
    cx,
    blushY,
    row(h.eyeY),
    row(h.noseY),
    row(h.mouthY),
    h.eyeGap * _page,
    h.eyeW * _page,
    h.eyeH * _page,
  );

  paintCelShadow(
    p,
    s,
    look,
    cx,
    hairline,
    row(h.eyeY - h.eyeH * 0.66),
    row(0.02),
  );
  if (look.shadow > 0) {
    // Shade over the eyes, deepest under the fringe.
    final from = row(h.eyeY + h.eyeH * 1.5), to = row(h.eyeY - h.eyeH * 0.75);
    p.tint(
      0,
      from,
      64,
      to,
      mixColor(c.skinShade, 0xFF2A2C5C, 0.55),
      (x, y) => 1.1 - (y - from) / (to - from) * 0.9,
      max: look.shadow.clamp(0.0, 1.0) * 0.62,
      levels: 6,
    );
  }

  // Eyes and brows.
  final ey = row(h.eyeY), ew = h.eyeW * _page, eh = h.eyeH * _page;
  for (final d in [-1.0, 1.0]) {
    final ex = cx + d * h.eyeGap * _page;
    final eye = d > 0 ? look.eyeL : look.eyeR;
    final brow = d > 0 ? look.browL : look.browR;
    final mode = eye.open < 0.15
        ? EyeMode.shut
        : (eye.smile >= 0.5 ? EyeMode.cheeks : EyeMode.open);
    // (Tilted eyes: turned about their middle, mirrored side to side.)
    if (h.eyeTilt != 0) p.place(ex, ey, -d * h.eyeTilt * 0.35);
    paintEyeMakeup(p, s, eye, ex, ey, ew, eh, d, under: true);
    if (eye.happy >= 0.5) {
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
      paintLashes(p, s, eye, EyeMode.shut, ex, ey, ew, eh, d, happy: true);
    } else if (eye.swap != EyeSwap.none) {
      paintEyeSwap(p, s, eye.swap, ex, ey, ew, eh, d);
    } else if (eye.spiral >= 0.5) {
      _spiralEye(p, s, ex, ey, ew, eh);
    } else {
      final eo = eh * (eye.open > 1.0 ? eye.open : 1.0);
      final own = FacetParts.eyes(h.eyePart)?.paint;
      if (own != null) {
        own(p, s, mode, look, eye, ex, ey, ew, eo, d);
      } else {
        switch (h.eyes) {
          case EyeStyle.tall:
            _tallEye(p, s, mode, look, eye, ex, ey, ew, eo, d);
          case EyeStyle.sharp:
            _sharpEye(p, s, mode, look, eye, ex, ey, ew, eo, d);
          case EyeStyle.round:
            _roundEye(p, s, mode, look, eye, ex, ey, ew, eo, d);
        }
      }
      if (mode != EyeMode.shut) {
        // (The library's eyes have wider lids and wings: a mood's lid
        // covers a little more round them.)
        _eyeExtras(p, s, eye, ex, ey, ew, eo, d, own == null ? 0 : 1.6);
        if (eye.gloss >= 0.5) paintEyeGloss(p, ex, ey, ew, eo, d);
      }
      paintLashes(p, s, eye, mode, ex, ey, ew, eo, d);
    }
    paintEyeMakeup(p, s, eye, ex, ey, ew, eh, d, under: false);
    paintUnderEye(p, s, h.underEye, ex, ey, ew, eh, d);
    if (h.eyeTilt != 0) p.place();
    if (look.tears >= 2.5) {
      paintWaterfall(p, ex, ey, ew, eh, d, row(0.07));
    } else if (look.tears >= 0.5) {
      _tears(p, s, look, ex, ey, ew, eh, d, row(0.07));
    }
    // Brow: thicker at the nose, lifting (or frowning) to the outside.
    // (Placed brows: lifted, moved apart, longer or shorter.)
    final bx = ex + d * h.browGap * _page, bw = ew * h.browSize;
    final by =
        ey -
        eh * (h.eyes == EyeStyle.sharp ? 0.92 : 0.8) -
        brow.raise -
        h.browY * _page;
    final t = h.browThick;
    final inX = bx - d * bw * 0.48, outX = bx + d * bw * 0.56;
    final lift = (h.browTilt + brow.tilt) * bw * 0.3;
    final arch = brow.arch * 1.4;
    final browInk =
        h.browColor ??
        (h.eyes == EyeStyle.tall
            ? c.hairShade
            : mixColor(c.hairShade, c.line, 0.5));
    if (!paintBrow(p, s, d, bx, by, bw, lift, arch, browInk)) {
      p.poly([
        (inX, by + lift - 0.8 * t),
        (bx + d * bw * 0.1, by - 1.0 * t - lift * 0.2 - arch),
        (outX, by - lift + 0.1),
        (outX, by - lift + 0.9),
        (bx + d * bw * 0.1, by + 0.5 * t - lift * 0.2 - arch),
        (inX, by + lift + 0.9 * t),
      ], browInk);
    }
    paintBrowPiercing(p, s, d, bx, by, bw, lift, arch);
  }

  // Nose: only a hint, where the model's own nose stands out: shade
  // under the tip and down one side, a touch of light on it.
  final ny = row(h.noseY);
  if (!paintNose(p, s, cx, ny, skinLight)) {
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
  }
  paintNosePiercing(p, s, cx, ny);

  // Mouth.
  final my = row(h.mouthY);
  final wide = (h.eyes == EyeStyle.round ? 1.3 : 1.0) * mouthScale(s);
  paintBeard(
    p,
    s,
    cx,
    my,
    wide,
    (y) => headOutline(s, (_page - y) / _page).$1 / h.height * _page,
  );
  if (h.mouthSize != 1) p.place(cx, my, 0, h.mouthSize);
  if (paintGagMouth(p, s, look, cx, my, wide, mouthLine)) {
    // (A gag mouth is the same on every mouth style.)
  } else if (!paintMouthBase(p, s, look, cx, my, wide, mouthLine)) {
    switch (look.mouth) {
      case MouthShape.curve:
        _curveMouth(p, s, look, cx, my, wide, mouthLine, skinLight);
      case MouthShape.rest:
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
      case MouthShape.smile:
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
            (x, y) =>
                _inPoly(m, x, y) && _inEllipse(x, y, cx, my + 3.6, 3.4, 2),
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
      case MouthShape.talk:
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
      case MouthShape.frown:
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
      case MouthShape.smirk:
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
      case MouthShape.pout:
        p.path(
          [(cx - 2, my + 0.9), (cx, my - 0.5), (cx + 2, my + 0.9)],
          mouthLine,
          width: 1.2,
        );
        p.rect(cx - 1.7, my + 2, cx + 1.7, my + 3, c.skinShade);
        p.rect(cx - 0.6, my + 0.9, cx + 0.6, my + 1.7, skinLight);
      case MouthShape.wavy:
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
      case MouthShape.grit:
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
      case MouthShape.round:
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
      case MouthShape.wide:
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
      case MouthShape.teeth:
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
      case MouthShape.shut:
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
      case MouthShape.laugh:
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
      case MouthShape.wail:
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
      case MouthShape.yuck:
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
      case MouthShape.aside:
        p.path(
          [(cx + 0.4, my + 0.5), (cx + 2.4, my + 0.2), (cx + 4.2, my - 0.6)],
          mouthLine,
          width: 1.2,
        );
        p.rect(cx + 0.8, my + 2, cx + 3, my + 2.8, c.skinShade);
      default:
        // (Gag mouths: drawn above.)
        break;
    }
  }
  paintMouthOver(p, s, look, cx, my, wide, mouthLine);
  if (h.mouthSize != 1) p.place();
  _marks(p, s, look, row);
  paintGagOver(
    p,
    s,
    look,
    cx,
    headOutline(s, 0.6).$1 / h.height * _page,
    h.eyeGap * _page,
    ey,
    ew,
    eh,
    blushY,
    my,
  );
  // Under the chin and jaw: shade.
  p.rect(0, row(0.02), 64, 64, c.skinShade);

  // The strip the sides and back of the head are coloured from, by height:
  // hair, then skin, then the shade under the jaw.
  final stripHair = hairPart.sideHair;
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
  paintJawBeard(p, s, row);
  p.rect(0, row(0.03), 4, 64, c.skinShade);
  if (scale == 1) p.to15Bit();
  return p.px;
}

void _tallEye(
  Painter p,
  FacetSpec s,
  EyeMode mode,
  FaceState look,
  EyeState eye,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  if (mode == EyeMode.shut) {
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
  if (s.head.ownLashes) {
    p.poly([
      (ex + d * rx * 0.55, ey - ry * 0.75),
      (ex + d * (rx + 2.6), ey - ry * 0.95),
      (ex + d * (rx + 0.6), ey - ry * 0.05),
    ], s.head.lashOr(c.line));
  }
  p.shape(ex - rx, ey - ry, ex + rx, ey + ry + 1, white, 0xFFFFFFFF);
  p.shape(ex - rx, ey - ry, ex + rx, ey - ry * 0.42, white, 0xFFC4CAE4);
  // Iris: dark rim, deep at the top, bright at the bottom.
  final ix = ex - d * 0.35 + look.gazeX, iy = ey + 0.7 + look.gazeY;
  final irx = ew * 0.34 * eye.pupil, iry = eh * 0.42 * eye.pupil;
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
  if (paintHighlight(p, s, ix, iy, irx, iry)) {
    // (A highlight style of the face's own.)
  } else {
    p.ellipse(
      ix - irx * 0.42,
      iy - iry * 0.5,
      irx * 0.36,
      iry * 0.3,
      0xFFFFFFFF,
    );
    p.ellipse(ix + irx * 0.45, iy + iry * 0.5, 0.75, 0.75, 0xFFFFFFFF);
  }
  // Lower lid: a short line under the outer half; the crease above.
  p.line(
    ex + d * rx * 0.15,
    ey + ry + 0.3,
    ex + d * rx * 0.8,
    ey + ry * 0.75,
    mixColor(c.skinShade, c.line, 0.45),
    width: 0.9,
  );
  if (mode == EyeMode.cheeks) {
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
  EyeMode mode,
  FaceState look,
  EyeState eye,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  final inX = ex - d * rx, outX = ex + d * rx;
  if (mode == EyeMode.shut) {
    p.path(
      [(inX, ey + 0.2), (ex, ey + ry * 0.5), (outX, ey - 0.2)],
      c.line,
      width: 1.5,
    );
    return;
  }
  final squint = mode == EyeMode.cheeks ? 0.7 : 1.0;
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
  final ix = ex - d * 0.4 + look.gazeX, iy = ey - ry * 0.05 + look.gazeY;
  final ir = (rx * 0.6 < ry * 0.95 ? rx * 0.6 : ry * 0.95) * eye.pupil;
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
  if (!paintHighlight(p, s, ix, iy, ir, iry)) {
    final hx = (ix - ir * 0.75).roundToDouble(),
        hy = (iy - iry * 0.7).roundToDouble();
    p.rect(hx, hy, hx + 2, hy + 2, 0xFFFFFFFF);
    p.ellipse(ix + ir * 0.45, iy + iry * 0.5, 0.75, 0.75, 0xFFFFFFFF);
  }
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
  EyeMode mode,
  FaceState look,
  EyeState eye,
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
  if (mode == EyeMode.shut || mode == EyeMode.cheeks) {
    // Shut tight, arching up when grinning.
    final up = mode == EyeMode.cheeks ? -1.0 : 1.0;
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
  final ix = ex - d * 0.5 + look.gazeX, iy = ey + 0.5 + look.gazeY;
  final irx = rx * 0.7 * eye.pupil, iry = ry * 0.78 * eye.pupil;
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
  if (!paintHighlight(p, s, ix, iy, irx, iry)) {
    final hx = (ix - irx * 0.75).roundToDouble(),
        hy = (iy - iry * 0.8).roundToDouble();
    p.rect(hx, hy, hx + 2, hy + 2, 0xFFFFFFFF);
  }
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

/// What goes over an open eye: lowered and raised lids, sparkles.
void _eyeExtras(
  Painter p,
  FacetSpec s,
  EyeState eye,
  double ex,
  double ey,
  double ew,
  double eh,
  double d, [
  double grow = 0,
]) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  // (An eye less than fully open is its upper lid coming down.)
  final shut = eye.open < 1.0 ? (1.0 - eye.open) * 0.9 : 0.0;
  final lidIn = eye.lidIn + shut, lidOut = eye.lidOut + shut;
  if (lidIn > 0 || lidOut > 0) {
    // The upper lid comes down over the eye: skin, with a heavy edge.
    final inX = ex - d * (rx + 1.2 + grow), outX = ex + d * (rx + 2.8 + grow);
    final top = ey - ry - 1.4 - grow;
    final yIn = ey - ry - 0.6 + lidIn * eh, yOut = ey - ry - 0.6 + lidOut * eh;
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
  if (eye.lower > 0) {
    // The lower lid pushed up (a squint, a wince), bowed like a cheek.
    final y = ey + ry + 0.8 - eye.lower * eh * 0.42;
    final inX = ex - d * (rx + 1.2), outX = ex + d * (rx + 1.6);
    p.poly([
      (inX, y + 0.8),
      (ex, y),
      (outX, y + 0.8),
      (outX, ey + ry + 2),
      (inX, ey + ry + 2),
    ], c.skin);
    p.path(
      [(inX + d * 0.8, y + 0.8), (ex, y), (outX - d * 0.8, y + 0.8)],
      mixColor(c.skinShade, c.line, 0.5),
      width: 1.1,
    );
  }
  if (eye.sparkle >= 0.5) {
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

/// A dizzy eye: a whirl where the iris was.
void _spiralEye(
  Painter p,
  FacetSpec s,
  double ex,
  double ey,
  double ew,
  double eh,
) {
  final c = s.palette;
  final rx = ew / 2, ry = eh / 2;
  p.ellipse(ex, ey, rx + 0.8, ry + 0.8, c.line);
  p.ellipse(ex, ey, rx, ry, 0xFFFFFFFF);
  final pts = <(double, double)>[];
  for (var i = 0; i <= 26; i++) {
    final a = i * 0.5, r = i / 26;
    pts.add((
      ex + math.cos(a) * r * (rx - 0.9),
      ey + math.sin(a) * r * (ry - 0.9),
    ));
  }
  p.path(pts, c.line, width: 1.1);
}

/// The mouth made from numbers: a line or an open shape whose corners
/// turn up or down, one side more than the other, with teeth and tongue.
void _curveMouth(
  Painter p,
  FacetSpec s,
  FaceState look,
  double cx,
  double my,
  double wide,
  int line,
  int light,
) {
  final c = s.palette;
  const dark = 0xFF6E2630, pink = 0xFFE8747C;
  final w = 3.6 * wide * look.mouthWidth;
  final curve = look.mouthCurve, skew = look.mouthSkew;
  final open = look.mouthOpen.clamp(0.0, 1.0);
  // Corners: the character's left is the picture's right.
  final yl = my - (curve - skew) * 2.0, yr = my - (curve + skew) * 2.0;
  final mid = my + curve * 1.1;
  if (open < 0.1) {
    p.path(
      [
        (cx - w, yl),
        (cx - w * 0.45, mid - (curve - skew) * 0.2),
        (cx + w * 0.45, mid - (curve + skew) * 0.2),
        (cx + w, yr),
      ],
      line,
      width: 1.15,
    );
    // The lower lip's shadow (lifted cheeks when smiling wide).
    p.rect(cx - 1.4, mid + 1.6, cx + 1.4, mid + 2.4, c.skinShade);
    if (curve > 0.6) {
      for (final (x, y, d) in [(cx - w, yl, -1.0), (cx + w, yr, 1.0)]) {
        p.line(x + d * 0.4, y - 1.4, x + d * 1, y + 0.2, c.skinShade);
      }
    }
    return;
  }
  final top = mid - open * 1.4 - (curve > 0 ? curve * 1.3 : 0);
  final bottom = mid + open * 4.6 + (curve < 0 ? -curve * 0.6 : 0);
  final shape = [
    (cx - w, yl),
    (cx - w * 0.5, top),
    (cx + w * 0.5, top),
    (cx + w, yr),
    (cx + w * 0.62, bottom - (curve < 0 ? 0.0 : open * 0.8)),
    (cx, bottom),
    (cx - w * 0.62, bottom - (curve < 0 ? 0.0 : open * 0.8)),
  ];
  bool inside(double x, double y) => _inPoly(shape, x, y);
  p.poly(shape, dark);
  final x0 = cx - w - 1, x1 = cx + w + 1;
  if (look.teeth >= 0.25) {
    final t = top + math.min(1.9, (bottom - top) * 0.36) * look.teeth;
    p.shape(x0, top - 1, x1, t, inside, 0xFFFFFFFF);
  }
  if (look.tongue >= 0.5 && open > 0.3) {
    p.shape(
      x0,
      bottom - 2.6,
      x1,
      bottom + 1,
      (x, y) => inside(x, y) && _inEllipse(x, y, cx, bottom, w * 0.6, 2.4),
      pink,
    );
  }
  p.rect(cx - 1.2, bottom + 1, cx + 1.2, bottom + 1.7, c.skinShade);
}

const _tear = 0xFF8FD0FF, _tearLight = 0xFFE4F6FF;

/// Tears: a drop welling at the outer corner (1), or streaming down the
/// cheek to [chin] (2).
void _tears(
  Painter p,
  FacetSpec s,
  FaceState look,
  double ex,
  double ey,
  double ew,
  double eh,
  double d,
  double chin,
) {
  if (look.tears < 1.5) {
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
void _marks(
  Painter p,
  FacetSpec s,
  FaceState look,
  double Function(double) row,
) {
  final h = s.head;
  const cx = _page / 2;
  final half = headOutline(s, 0.6).$1 / h.height * _page;
  for (final (at, dx, dy) in [(0.5, 6.0, 0.2), (1.5, -half * 2 + 7, 0.9)]) {
    if (look.sweat < at) continue;
    final x = cx + half - dx, y = row(h.eyeY + h.eyeH * dy);
    p.poly([(x, y - 3.4), (x + 1.9, y + 0.6), (x - 1.9, y + 0.6)], _tear);
    p.ellipse(x, y + 0.7, 1.9, 1.8, _tear);
    p.rect(x - 1, y - 0.2, x, y + 1, _tearLight);
  }
  if (look.anger >= 0.5) {
    // The cross of a throbbing vein, on the brow.
    final x = cx + half - 7.5, y = row(h.eyeY + h.eyeH * 0.95);
    const red = 0xFFE0283C;
    final k = look.anger >= 1.5 ? 1.45 : 1.0;
    for (final (dx, dy) in [
      (-1.0, -1.0),
      (1.0, -1.0),
      (-1.0, 1.0),
      (1.0, 1.0),
    ]) {
      p.path(
        [
          (x + dx * 2.6 * k, y + dy * 0.8 * k),
          (x + dx * 0.9 * k, y + dy * 0.9 * k),
          (x + dx * 0.8 * k, y + dy * 2.6 * k),
        ],
        red,
        width: 1.1,
      );
    }
  }
  if (look.gloom >= 0.5) {
    // A chill down the brow: cold lines falling from the hairline.
    const cold = 0xFF5C6CB0;
    final y0 = row(h.eyeY + h.eyeH * 1.5);
    final lines = look.gloom >= 1.5
        ? [5.5, 7.5, 6.0, 4.5, 8.5, 6.5, 9.0]
        : [5.5, 7.5, 6.0, 4.5];
    for (final (i, len) in lines.indexed) {
      final x = cx + half - 15 + (i < 4 ? i * 2.6 : (3 - i) * 2.6);
      p.rect(x - 0.45, y0, x + 0.45, y0 + len, cold);
    }
  }
  if (look.shine >= 0.5) {
    const gold = 0xFFFFE070;
    for (final (dx, dy, r) in [(-1.0, 0.1, 2.0), (1.0, 0.16, 1.5)]) {
      final x = (cx + dx * (half - 4.5)).roundToDouble() + 0.5,
          y = row(h.eyeY - h.eyeH * (0.9 + dy)).roundToDouble() + 0.5;
      p.rect(x - 0.5, y - r - 0.5, x + 0.5, y + r + 0.5, gold);
      p.rect(x - r - 0.5, y - 0.5, x + r + 0.5, y + 0.5, gold);
    }
  }
}
