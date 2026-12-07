import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'ankle.dart';
import 'mesh.dart';
import 'parts.dart';
import 'spec.dart';
import 'wardrobe/print_panel.dart';

/// Where each part's picture sits on the body page (PS1 texels).
abstract final class Tex {
  static const page = 128, facePage = 64;
  static const torso = TexRect(0, 0, 64, 48);
  static const hair = TexRect(64, 0, 64, 40);
  static const arm = TexRect(0, 48, 32, 40);
  static const leg = TexRect(32, 48, 32, 56);
  static const shoe = TexRect(64, 40, 40, 20);
  static const hand = TexRect(104, 40, 16, 16);

  /// The inside of the hand (the palm, and a fist's curled fingers).
  static const palm = TexRect(112, 56, 8, 8);
  static const neck = TexRect(104, 56, 8, 8);
  static const extra = TexRect(64, 64, 64, 40);

  /// An outer layer's shell (a jacket worn open over a top): one half of
  /// it, the middle of the back at the left edge, the front edge and its
  /// facing at the right; the other half is its mirror image.
  static const outer = TexRect(0, 88, 32, 40);

  /// What is worn round the neck (a chain and its pendant). Hats take
  /// [extra].
  static const neckwear = TexRect(104, 104, 24, 24);

  /// The gear page: a small page of its own for the small accessories
  /// (`AccessoryPart.gear`), made only for a character that wears one.
  static const gearPage = 64;

  /// Glasses, on the gear page: a lens and its frame (the other is its
  /// mirror image, or the second picture), then the arms and the bridge.
  static const eyewear = TexRect(0, 0, 48, 16);

  /// Necklaces, on the gear page: three pendants' pictures over three
  /// chains' (see `wardrobe/necklaces.dart`).
  static const necklaces = TexRect(0, 16, 48, 24);

  /// Earrings, on the gear page: a charm's picture over strips of metal
  /// and bamboo (see `wardrobe/earrings.dart`).
  static const earrings = TexRect(48, 0, 16, 32);

  /// Bracelets, cuffs and watches, on the gear page: two bands that go
  /// once round the wrist, a watch's face and case, spikes (see
  /// `wardrobe/wrists.dart`).
  static const wrists = TexRect(0, 40, 32, 24);

  /// Rings, on the gear page: two faces.
  static const rings = TexRect(48, 32, 16, 8);

  /// Bags, on the gear page: a bag's face, its side, its strap (see
  /// `wardrobe/bags.dart`).
  static const bags = TexRect(32, 40, 32, 12);

  /// Belts, wallet chains and leg straps, on the gear page: a band that
  /// goes once round, a buckle, chain links, a charm.
  static const waist = TexRect(32, 52, 32, 12);

  /// Socks worn as a part of their own (a tube round the ankle).
  static const sock = TexRect(32, 104, 16, 12);

  /// The head seen from its side: the face's edge at the left, the back
  /// of the head at the right, crown at the top.
  static const side = TexRect(64, 104, 40, 24);

  /// Where the side picture's left and right edges are, in head heights
  /// in front of the head's middle.
  static const sideFront = 0.08, sideBack = -0.54;

  /// Sides of the torso, arm and leg rings.
  static const torsoSides = 8, armSides = 5, legSides = 6;
  static const armTurn = 0.25;

  /// Where the middle of the front is across each picture (0..1).
  static const torsoFront = 0.5 - 0.5 / torsoSides;
  static const legFront = 0.5 - 0.5 / legSides;
  static const armFront = 0.5 - armTurn / armSides;
}

/// Bind positions of the joints (character space, metres).
Map<String, Vector3> facetBindJoints(FacetSpec s) {
  final out = <String, Vector3>{
    'hips': Vector3(0, s.hipsY, 0),
    'spine': Vector3(0, s.spineY, 0),
    'chest': Vector3(0, s.chestY, 0),
    'neck': Vector3(0, s.neckY, 0),
    'head': Vector3(0, s.chinY + s.head.height * 0.08, 0),
  };
  for (final (n, side) in [('L', 1.0), ('R', -1.0)]) {
    final x = side * s.shoulderX;
    out['upperArm$n'] = Vector3(x, s.shoulderY, 0);
    out['lowerArm$n'] = Vector3(x, s.shoulderY - s.upperArm, 0);
    out['hand$n'] = Vector3(x, s.shoulderY - s.upperArm - s.foreArm, 0);
    out['upperLeg$n'] = Vector3(side * s.legX, s.legTopY, 0);
    out['lowerLeg$n'] = Vector3(side * (s.legX + s.stance / 2), s.kneeY, 0);
    out['foot$n'] = Vector3(side * s.footX, s.ankleY, 0);
  }
  return out;
}

/// The joints a point of the torso at height [y] follows.
Wt torsoWeight(FacetSpec s, double y) => _torsoWeight(s, y);

Wt _torsoWeight(FacetSpec s, double y) {
  final ys = [s.hipsY, s.spineY, s.chestY, s.neckY];
  if (y <= ys[0]) return const Wt(FJ.hips);
  for (var i = 0; i + 1 < ys.length; i++) {
    if (y <= ys[i + 1]) {
      // The collar stays with the chest (the neck turns inside it).
      if (i == 2) return const Wt(FJ.chest);
      return Wt(i, i + 1, (y - ys[i]) / (ys[i + 1] - ys[i]));
    }
  }
  return const Wt(FJ.chest);
}

/// Gives the under side of every hem (two rings at the same place, [at])
/// texture rows of its own: the narrower ring moves [step] down the
/// picture, where the dark under-hem band is painted.
void _hemRows(
  List<double> vs,
  List<double> at,
  List<double> size,
  double tol,
  double step,
) {
  for (var i = 1; i < vs.length; i++) {
    if ((at[i] - at[i - 1]).abs() > tol) continue;
    final outer = size[i] > size[i - 1] ? i : i - 1;
    final inner = outer == i ? i - 1 : i;
    vs[inner] = vs[outer] + step;
  }
}

List<int> _ring(
  FacetBuilder b,
  List<Vector3> pts,
  Wt w, {
  double side = 1,
  double shade = 1,
}) => [
  for (final p in pts)
    b.vert(
      Vector3(p.x * side, p.y, p.z),
      side < 0 ? w.mirrored : w,
      shade: shade,
    ),
];

/// A limb ring whose points follow the joints on their own: at an elbow
/// or knee the outside of the bend (the kneecap, the point of the elbow)
/// stays with the upper bone until just past the joint, while the inside
/// folds half way. One ring then bends deep without pinching thin.
/// [t] is the ring's place (1: the joint), [band] how far either side of
/// the joint the bones share the skin, [outsideFront] true for knees.
List<int> _limbRing(
  FacetBuilder b,
  List<Vector3> pts,
  double t,
  double side, {
  required int upper,
  required int lower,
  required int parent,
  required double parentShare,
  required double band,
  required bool outsideFront,
  int? next,
  List<double>? nextShare,
}) {
  var z0 = double.infinity, z1 = -double.infinity;
  for (final p in pts) {
    z0 = math.min(z0, p.z);
    z1 = math.max(z1, p.z);
  }
  final out = <int>[];
  for (final (i, p) in pts.indexed) {
    Wt w;
    final on = nextShare?[i] ?? 0;
    if (next != null && on > 0 && t >= drapeFrom) {
      // (Past the joint's band: the lower bone alone, and what it wears
      // the next joint.)
      w = Wt(lower, next, on);
    } else if (t < 0.2) {
      w = Wt(
        upper,
        parent,
        (parentShare * (1 - t / 0.2)).clamp(0.0, parentShare + 0.2).toDouble(),
      );
    } else {
      // 0 at the back of the ring .. 1 at the front.
      final f = z1 - z0 < 1e-9 ? 0.5 : (p.z - z0) / (z1 - z0);
      final outside = outsideFront ? f : 1 - f;
      final te = t - band * 0.7 * outside;
      final k = ((te - (1 - band)) / (2 * band)).clamp(0.0, 1.0);
      final smooth = k * k * (3 - 2 * k);
      w = smooth <= 0
          ? Wt(upper)
          : (smooth >= 1 ? Wt(lower) : Wt(upper, lower, smooth));
    }
    out.add(b.vert(Vector3(p.x * side, p.y, p.z), side < 0 ? w.mirrored : w));
  }
  return out;
}

/// The texture row (0..1 down the torso picture) of each ring of the
/// torso of [s].
List<double> torsoRows(FacetSpec s) {
  final top = s.torso.last.y, bottom = s.torso.first.y;
  final vs = [for (final r in s.torso) r.v ?? (top - r.y) / (top - bottom)];
  _hemRows(
    vs,
    [for (final r in s.torso) r.y],
    [for (final r in s.torso) r.w],
    0.012,
    1.6 / Tex.torso.h,
  );
  return vs;
}

/// [torso] and its rows [vs] with a ring more at each of the heights
/// [ys] (on its own outline: the shape stays as it is).
(List<TorsoRing>, List<double>) _withRings(
  List<TorsoRing> torso,
  List<double> vs,
  List<double> ys,
) {
  final rings = [...torso], rows = [...vs];
  for (final y in ys) {
    if (rings.any((r) => (r.y - y).abs() < 1e-4)) continue;
    // (Where a hem doubles back over the seat, the outer cloth: the
    // widest there.)
    var at = -1, widest = 0.0;
    for (var i = 0; i + 1 < rings.length; i++) {
      final lo = rings[i], hi = rings[i + 1];
      if (hi.y - lo.y < 1e-9 || y < lo.y || y > hi.y) continue;
      final wide = lo.w + (hi.w - lo.w) * (y - lo.y) / (hi.y - lo.y);
      if (wide > widest) {
        widest = wide;
        at = i;
      }
    }
    if (at >= 0) {
      final i = at;
      final lo = rings[i], hi = rings[i + 1];
      final t = (y - lo.y) / (hi.y - lo.y);
      double l(double a, double c) => a + (c - a) * t;
      rings.insert(
        i + 1,
        TorsoRing(
          y,
          l(lo.w, hi.w),
          l(lo.front, hi.front),
          l(lo.back, hi.back),
          square: l(lo.square, hi.square),
          z: l(lo.z, hi.z),
        ),
      );
      rows.insert(i + 1, l(rows[i], rows[i + 1]));
    }
  }
  return (rings, rows);
}

/// Where [torso] (bottom to top; [s]'s own, or with rings added on its
/// outline) has a hem that stands off the body over a waist: the index of
/// the inner ring of each pair of rings at one height whose outer (wider)
/// one comes after it, so the torso steps out and down, above the hips.
/// (Lower down a hem lies over the seat, close to it.) Each gets a shade
/// under it (`buildHemShade`).
List<int> hemFolds(List<TorsoRing> torso, FacetSpec s) => [
  for (var i = 0; i + 1 < torso.length; i++)
    if ((torso[i + 1].y - torso[i].y).abs() <= 0.012 &&
        torso[i + 1].y <= torso[i].y + 1e-6 &&
        torso[i + 1].w >= torso[i].w + 0.004 &&
        torso[i + 1].y > s.hipsY)
      i,
];

/// The torso and neck. Under an open jacket ([FacetSpec.outer]) only the
/// front of the top shows, and what hangs out below the jacket's hem: the
/// rest is left out, and what is left above the hem goes into [under] if
/// given (a piece of its own, drawn before the body: see `layer.dart`).
void buildTorso(FacetBuilder b, FacetSpec s, [FacetBuilder? under]) {
  final shellHem = s.outer.isEmpty ? null : s.outer.first.y;
  // Print panels are cut into the torso: rings at their edges.
  final cuts = printCuts(s);
  var torso = s.torso;
  var vs = torsoRows(s);
  if (cuts.isNotEmpty) {
    (torso, vs) = _withRings(torso, vs, [for (final c in cuts) ...c.ys]);
  }
  // The first ring under the shell (all of them above it are).
  var split = torso.length;
  if (shellHem != null) {
    split = torso.indexWhere((r) => r.y >= shellHem - 1e-6);
    if (split < 0) split = torso.length;
  }
  final inner = split < torso.length ? under ?? b : b;
  // The flat step in from a hem to the waist under it faces up, into the
  // top: never seen. Where the hem's shade stands in for it, a part's top
  // leaves it out (the base set's own tops keep their rings as approved).
  final dead = s.topPart == null && s.outerPart == null
      ? const <int>{}
      : hemFolds(torso, s).toSet();
  // A shell that ends at the top's own hem splits the torso in that hem's
  // fold: the bare waist under it would stay with the body while the hem
  // went to the piece drawn before it, and the waist's skin, tucked up
  // behind the hem, would be drawn over the hem's edge. The band of waist
  // that meets the hem goes with the hem, so the two sort as they do with
  // no jacket on.
  final waistBand =
      under != null &&
      split > 0 &&
      split < torso.length &&
      dead.contains(split);
  if (waistBand) split--;
  final rings = <List<int>>[], innerRings = <List<int>>[];
  for (final (i, r) in torso.indexed) {
    final pts = ringPoints(
      Vector3(0, r.y, r.z),
      Tex.torsoSides,
      r.w,
      r.front,
      r.back,
      square: r.square,
    );
    final w = _torsoWeight(s, r.y);
    if (i <= split) rings.add(_ring(b, pts, w));
    if (i >= split) {
      innerRings.add(
        identical(inner, b) && i == split ? rings.last : _ring(inner, pts, w),
      );
    }
  }
  if (innerRings.isEmpty) {
    b.tube(
      rings,
      Tex.torso,
      vs,
      capStart: true,
      capEnd: true,
      skip: cuts.isEmpty && dead.isEmpty
          ? null
          : (band, side) =>
                dead.contains(band) ||
                cuts.any(
                  (c) => c.side(side) && c.band(torso[band], torso[band + 1]),
                ),
    );
    for (final c in cuts) {
      for (var j = 0; j + 1 < torso.length; j++) {
        if (c.band(torso[j], torso[j + 1])) {
          c.build(b, torso[j], torso[j + 1], vs[j], vs[j + 1]);
        }
      }
    }
  } else {
    b.tube(
      rings,
      Tex.torso,
      vs.sublist(0, rings.length),
      capStart: true,
      skip: dead.isEmpty ? null : (band, side) => dead.contains(band),
    );
    inner.tube(
      innerRings,
      Tex.torso,
      vs.sublist(split),
      capEnd: true,
      skip: (band, side) =>
          dead.contains(split + band) ||
          ((side < 2 || side > 4) && !(waistBand && band == 0)),
    );
  }
  // Neck: from inside the collar up into the head.
  final hh = s.head.height;
  final n0 = _ring(
    b,
    ringPoints(
      Vector3(0, s.neckY - 0.04, s.headZ * 0.3),
      6,
      s.neckR * 1.08,
      s.neckR * 1.08,
      s.neckR * 1.08,
    ),
    const Wt(FJ.chest, FJ.neck, 0.4),
  );
  final n1 = _ring(
    b,
    ringPoints(
      Vector3(0, s.chinY + hh * 0.1, s.headZ * 0.6),
      6,
      s.neckR,
      s.neckR,
      s.neckR,
    ),
    const Wt(FJ.head),
  );
  b.tube([n0, n1], Tex.neck, [1, 0], uShift: 0);
}

void buildArm(FacetBuilder b, FacetSpec s, double side) {
  final rings = <List<int>>[];
  final vs = <double>[];
  for (final r in s.arm) {
    final t = r.t;
    final len = t <= 1 ? t * s.upperArm : s.upperArm + (t - 1) * s.foreArm;
    rings.add(
      _limbRing(
        b,
        ringPoints(
          Vector3(s.shoulderX + r.x, s.shoulderY - len, r.z),
          Tex.armSides,
          r.rx,
          r.rz,
          r.rz,
          turn: Tex.armTurn,
        ),
        t,
        side,
        upper: FJ.upperArmL,
        lower: FJ.lowerArmL,
        parent: FJ.chest,
        parentShare: 0.45,
        band: 0.25,
        outsideFront: false,
      ),
    );
    vs.add(r.v ?? (t / 2).clamp(0.0, 1.0));
  }
  _hemRows(
    vs,
    [for (final r in s.arm) r.t],
    [for (final r in s.arm) r.rx],
    0.03,
    1.6 / Tex.arm.h,
  );
  b.tube(rings, Tex.arm, vs, capStart: true, capEnd: true);
}

/// A leg. What of it lies on the shoe (trousers that come down over it)
/// goes into [hem] if given, to be drawn over the shoe.
void buildLeg(FacetBuilder b, FacetSpec s, double side, {FacetBuilder? hem}) {
  final vs = <double>[];
  final pts = <List<Vector3>>[];
  final ts = [for (final r in s.leg) r.t];
  for (final r in s.leg) {
    final t = r.t;
    final y = t <= 1
        ? s.legTopY - t * (s.legTopY - s.kneeY)
        : s.kneeY - (t - 1) * (s.kneeY - s.ankleY);
    pts.add(
      ringPoints(
        Vector3(s.legX + s.stance * (t / 2).clamp(0.0, 1.0) + r.x, y, r.z),
        Tex.legSides,
        r.rx,
        r.rz,
        r.rz,
      ),
    );
    vs.add(r.v ?? (t / 2).clamp(0.0, 1.0));
  }
  // Round the shoe and on top of it, not through it (`ankle.dart`).
  final onFoot = drapeOverShoe(s, ts, pts);
  List<int> ring(FacetBuilder to, int i) => _limbRing(
    to,
    pts[i],
    ts[i],
    side,
    upper: FJ.upperLegL,
    lower: FJ.lowerLegL,
    parent: FJ.hips,
    parentShare: 0.5,
    band: 0.22,
    outsideFront: true,
    next: FJ.footL,
    nextShare: onFoot[i],
  );
  _hemRows(vs, ts, [for (final r in s.leg) r.rx], 0.03, 1.6 / Tex.leg.h);
  // The first ring that lies on the shoe: from the one above it down.
  var from = hem == null
      ? -1
      : [
              for (final (i, f) in onFoot.indexed)
                if (f.any((e) => e > hemOnShoe)) i,
            ].firstOrNull ??
            -1;
  if (from < 2) from = ts.length;
  b.tube(
    [for (var i = 0; i < from; i++) ring(b, i)],
    Tex.leg,
    vs.sublist(0, from),
    capStart: true,
    capEnd: from == ts.length,
  );
  if (from < ts.length) {
    hem!.tube(
      [for (var i = from - 1; i < ts.length; i++) ring(hem, i)],
      Tex.leg,
      vs.sublist(from - 1),
      capEnd: true,
    );
  }
}

/// The middle of what a fist on [side] is closed round (bind pose): the
/// grip runs front to back through here.
Vector3 fistGrip(FacetSpec s, double side) {
  final th = s.handW * 0.24;
  return Vector3(
    side * (s.shoulderX - th),
    s.shoulderY - s.upperArm - s.foreArm - s.handLen * 0.56,
    0.003,
  );
}

/// A mitt: palm and fingers in one tapered block, with no thumb (one
/// that turned the wrong way in a move made the arm look broken). A
/// [fist] is the same block closed round [fistGrip]: shorter and deeper,
/// the fingers curled to the palm side.
void buildHand(FacetBuilder b, FacetSpec s, double side, {bool fist = false}) {
  final wrist = Vector3(s.shoulderX, s.shoulderY - s.upperArm - s.foreArm, 0);
  final len = s.handLen, hw = s.handW / 2, th = s.handW * 0.24;
  const w = Wt(FJ.handL);
  // Levels down the hand: (drop, half width, half thickness, curl inward).
  final levels = fist
      ? [
          (0.0, hw * 0.62, th * 0.9, 0.0),
          (0.28, hw * 1.05, th * 1.25, -th * 0.3),
          (0.76, hw * 1.08, th * 2.0, -th),
          (0.86, hw * 0.9, th * 1.6, -th),
        ]
      : [
          (0.0, hw * 0.62, th * 0.9, 0.0),
          (0.5, hw * 1.08, th * 1.05, 0.004),
          (0.82, hw * 1.0, th * 0.9, -0.004),
          (1.0, hw * 0.72, th * 0.6, -0.016),
        ];
  final rings = <List<int>>[];
  for (final (drop, half, thick, curl) in levels) {
    final c = wrist + Vector3(curl, -drop * len, 0.006 * drop);
    rings.add(
      _ring(
        b,
        [
          Vector3(c.x - thick, c.y, c.z - half),
          Vector3(c.x + thick, c.y, c.z - half),
          Vector3(c.x + thick, c.y, c.z + half),
          Vector3(c.x - thick, c.y, c.z + half),
        ],
        w,
        side: side,
      ),
    );
  }
  // Seen from the back of the hand: across is front to back. The side
  // to the body (each ring's last edge) is the palm, with its own
  // picture.
  (double, double) tx(int i, {bool palm = false}) {
    final p = b.pos(i);
    return (palm ? Tex.palm : Tex.hand).at(
      ((p.z + hw * 1.3) / (hw * 2.6)).clamp(0.0, 1.0).toDouble(),
      ((wrist.y - p.y) / len).clamp(0.0, 1.0).toDouble(),
    );
  }

  final centre = Vector3(wrist.x * side, wrist.y - len / 2, 0);
  for (var j = 0; j + 1 < rings.length; j++) {
    for (var k = 0; k < 4; k++) {
      final q = [
        rings[j][k],
        rings[j][(k + 1) % 4],
        rings[j + 1][(k + 1) % 4],
        rings[j + 1][k],
      ];
      b.polyFacing(q, [for (final i in q) tx(i, palm: k == 3)], centre);
    }
  }
  b.polyFacing(rings.last, [for (final i in rings.last) tx(i)], centre);
}

/// A chunky shoe: a thick sole, a blunt toe box and a collar round the
/// ankle.
void buildShoe(FacetBuilder b, FacetSpec s, double side) {
  final from = b.vertCount;
  _buildShoe(b, s, side);
  // The collar gives with the shin (a foot bent at the ankle does not
  // drive its stiff rim through the leg or the trousers): round the
  // ankle, from the joint's height up, it goes half way with the leg.
  final reach = s.footW * 0.75;
  for (var i = from; i < b.vertCount; i++) {
    final p = b.pos(i);
    final up = ((p.y - s.ankleY) / math.max(0.02, s.shoeH - s.ankleY)).clamp(
      0.0,
      1.0,
    );
    final dx = p.x * side - s.footX;
    final off = math.sqrt(dx * dx + p.z * p.z);
    final near = (1.6 - off / reach).clamp(0.0, 1.0);
    final share = collarGive * up * near;
    if (share < 0.02) continue;
    final w = Wt(FJ.footL, FJ.lowerLegL, share);
    b.setWeight(i, side < 0 ? w.mirrored : w);
  }
}

void _buildShoe(FacetBuilder b, FacetSpec s, double side) {
  final own = FacetParts.shoeOf(s)?.build;
  if (own != null) return own(b, s, side);
  final len = s.footLen, hw = s.footW / 2;
  final heelZ = -len * 0.3, toeZ = len * 0.7;
  final blunt = s.shoes == ShoeStyle.platform ? 0.62 : 0.72;
  // Outline from above: heel, round by the outside to the toe and back.
  List<Vector3> outline(double k, List<double> ys, {double toeBack = 0}) {
    final tz = toeZ - toeBack;
    final pts = [
      (0.0, heelZ * (0.92 + 0.08 * k)),
      (hw * 0.82 * k, heelZ * 0.8),
      (hw * 1.0 * k, len * 0.22),
      (hw * blunt * k, tz * 0.94),
      (0.0, tz),
      (-hw * blunt * k, tz * 0.94),
      (-hw * 0.92 * k, len * 0.22),
      (-hw * 0.78 * k, heelZ * 0.8),
    ];
    return [
      for (var i = 0; i < 8; i++)
        Vector3(s.footX + pts[i].$1, ys[i], pts[i].$2),
    ];
  }

  final sole = s.soleH, top = s.shoeH;
  final toeH =
      sole + (top - sole) * (s.shoes == ShoeStyle.highTop ? 0.4 : 0.46);
  final midH = sole + (top - sole) * 0.62;
  final heelH = sole + (top - sole) * 0.7;
  const w = Wt(FJ.footL);
  final r0 = _ring(b, outline(0.94, List.filled(8, 0.0)), w, side: side);
  final r1 = _ring(b, outline(1, List.filled(8, sole)), w, side: side);
  final r2 = _ring(
    b,
    outline(0.86, [
      heelH,
      heelH,
      midH,
      toeH,
      toeH * 0.96,
      toeH,
      midH,
      heelH,
    ], toeBack: len * 0.05),
    w,
    side: side,
  );
  // The collar: round the ankle, the tongue a little higher at the front.
  final cr = hw * (s.shoes == ShoeStyle.skate ? 0.86 : 0.74);
  final collar = <Vector3>[
    for (var i = 0; i < 8; i++)
      () {
        final a = 2 * math.pi * i / 8;
        final front = -math.cos(a);
        return Vector3(
          s.footX + math.sin(a) * cr,
          top + (front > 0 ? front * (top - sole) * 0.16 : 0),
          -0.005 - math.cos(a) * cr * (front > 0 ? 1.25 : 1.05),
        );
      }(),
  ];
  final r3 = _ring(b, collar, w, side: side);
  (double, double) tx(int i) {
    final p = b.pos(i);
    return Tex.shoe.at(
      ((p.z - heelZ) / len).clamp(0.0, 1.0).toDouble(),
      (1 - p.y / (top * 1.18)).clamp(0.0, 1.0).toDouble(),
    );
  }

  final centre = Vector3(s.footX * side, sole + 0.01, len * 0.2);
  final rings = [r0, r1, r2, r3];
  for (var j = 0; j + 1 < rings.length; j++) {
    for (var k = 0; k < 8; k++) {
      final q = [
        rings[j][k],
        rings[j][(k + 1) % 8],
        rings[j + 1][(k + 1) % 8],
        rings[j + 1][k],
      ];
      b.polyFacing(q, [for (final i in q) tx(i)], centre);
    }
  }
  b.polyFacing(r0, [for (final i in r0) tx(i)], centre);
  // Inside the collar: dark.
  b.polyFacing(r3, [for (final _ in r3) Tex.shoe.at(0.02, 0.02)], centre);
}

/// The base head's rings, in head heights: (y, side x, side z, front z,
/// cheek x, cheek z, back-side x, back-side z, back z).
const _headRings = [
  (0.0, 0.07, 0.2, 0.3, 0.065, 0.28, 0.05, 0.15, 0.13),
  (0.14, 0.345, 0.02, 0.4, 0.27, 0.325, 0.26, -0.22, -0.26),
  (0.3, 0.445, 0.0, 0.432, 0.33, 0.34, 0.33, -0.33, -0.43),
  (0.5, 0.455, -0.02, 0.378, 0.33, 0.31, 0.34, -0.37, -0.5),
  (0.72, 0.44, -0.03, 0.4, 0.31, 0.3, 0.32, -0.37, -0.49),
  (0.92, 0.28, -0.03, 0.22, 0.2, 0.15, 0.2, -0.25, -0.32),
];

/// Where the ear picture is on the face page (a corner the face never
/// reaches).
const earTex = TexRect(5, 0, 6, 7);

/// The head's outline at height [y] (head heights): half width, front and
/// back depth, in metres.
(double w, double front, double back) headOutline(FacetSpec s, double y) {
  final h = s.head;
  var i = 0;
  while (i + 2 < _headRings.length && y > _headRings[i + 1].$1) {
    i++;
  }
  final a = _headRings[i], c = _headRings[i + 1];
  final t = ((y - a.$1) / (c.$1 - a.$1)).clamp(0.0, 1.0);
  double l(double p, double q) => p + (q - p) * t;
  return (
    l(a.$2, c.$2) * h.width * h.height,
    l(a.$4, c.$4) * h.height + s.headZ,
    -l(a.$9, c.$9) * h.height - s.headZ,
  );
}

/// Where the front of the face of [s] is, [x] metres from its middle at
/// height [y] (head heights above the chin): the head's own facets (its
/// jaw and chin widths too; not the nose), in metres. Beyond the side of
/// the head: the side's depth.
double faceSurface(FacetSpec s, double x, double y) {
  final h = s.head, hh = h.height;
  var i = 0;
  while (i + 2 < _headRings.length && y > _headRings[i + 1].$1) {
    i++;
  }
  final a = _headRings[i], c = _headRings[i + 1];
  final t = ((y - a.$1) / (c.$1 - a.$1)).clamp(0.0, 1.0);
  double kx(int ring) =>
      h.width * (ring == 0 ? h.chin : (ring == 1 ? h.jaw : 1));
  double l(double p, double q) => p + (q - p) * t;
  final front = l(a.$4, c.$4) * hh;
  final cheekX = l(a.$5 * kx(i), c.$5 * kx(i + 1)) * hh;
  final cheekZ = l(a.$6, c.$6) * hh;
  final sideX = l(a.$2 * kx(i), c.$2 * kx(i + 1)) * hh;
  final sideZ = l(a.$3, c.$3) * hh;
  final ax = x.abs();
  final double z;
  if (ax <= cheekX) {
    z = front + (cheekZ - front) * (cheekX < 1e-9 ? 0 : ax / cheekX);
  } else if (ax < sideX) {
    z = cheekZ + (sideZ - cheekZ) * (ax - cheekX) / (sideX - cheekX);
  } else {
    z = sideZ;
  }
  return z + s.headZ;
}

/// The head's own section at height [y] (head heights above the chin):
/// the eight corners of its facets there, (x, z) in metres. Above the
/// top ring it closes in to the crown's point.
List<(double, double)> headSection(FacetSpec s, double y) {
  final h = s.head, hh = h.height;
  double kx(int ring) =>
      h.width * (ring == 0 ? h.chin : (ring == 1 ? h.jaw : 1));
  List<(double, double)> ring(int i) {
    final r = _headRings[i], k = kx(i) * hh;
    return [
      (0, r.$9 * hh),
      (r.$7 * k, r.$8 * hh),
      (r.$2 * k, r.$3 * hh),
      (r.$5 * k, r.$6 * hh),
      (0, r.$4 * hh),
      (-r.$5 * k, r.$6 * hh),
      (-r.$2 * k, r.$3 * hh),
      (-r.$7 * k, r.$8 * hh),
    ];
  }

  List<(double, double)> mix(
    List<(double, double)> a,
    List<(double, double)> c,
    double t,
  ) => [
    for (var k = 0; k < 8; k++)
      (
        a[k].$1 + (c[k].$1 - a[k].$1) * t,
        a[k].$2 + (c[k].$2 - a[k].$2) * t + s.headZ,
      ),
  ];

  final last = _headRings.length - 1;
  if (y >= _headRings[last].$1) {
    // (The crown: the top ring closing in to the point over it.)
    final t = ((y - _headRings[last].$1) / (1 - _headRings[last].$1)).clamp(
      0.0,
      1.0,
    );
    return mix(ring(last), [for (var k = 0; k < 8; k++) (0, -0.04 * hh)], t);
  }
  var i = 0;
  while (i + 2 < _headRings.length && y > _headRings[i + 1].$1) {
    i++;
  }
  final a = _headRings[i], c = _headRings[i + 1];
  final t = ((y - a.$1) / (c.$1 - a.$1)).clamp(0.0, 1.0);
  return mix(ring(i), ring(i + 1), t);
}

/// Where the head's own facets are at height [y] (head heights), going
/// out from the middle of its section there toward the point ([px],
/// [pz]) (metres): the middle and the point on the surface, (x, z).
((double, double), (double, double)) headSurfaceToward(
  FacetSpec s,
  double y,
  double px,
  double pz,
) {
  final pts = headSection(s, y);
  var cx = 0.0, cz = 0.0;
  for (final (x, z) in pts) {
    cx += x / pts.length;
    cz += z / pts.length;
  }
  final dx = px - cx, dz = pz - cz;
  final len = math.sqrt(dx * dx + dz * dz);
  if (len < 1e-9) return ((cx, cz), (cx, cz));
  final ux = dx / len, uz = dz / len;
  var best = 0.0;
  for (var k = 0; k < pts.length; k++) {
    final (ax, az) = pts[k];
    final (bx, bz) = pts[(k + 1) % pts.length];
    // c + u t = a + (b - a) w
    final ex = bx - ax, ez = bz - az;
    final det = ux * -ez - uz * -ex;
    if (det.abs() < 1e-12) continue;
    final rx = ax - cx, rz = az - cz;
    final t = (rx * -ez - rz * -ex) / det;
    final w = (ux * rz - uz * rx) / det;
    if (w >= -1e-9 && w <= 1 + 1e-9 && t > best) best = t;
  }
  return ((cx, cz), (cx + ux * best, cz + uz * best));
}

/// The face's corners at height [y] (head heights): how far from the
/// middle its cheek facet ends, and where the side of the head is.
(double cheek, double side) faceCorners(FacetSpec s, double y) {
  final h = s.head, hh = h.height;
  var i = 0;
  while (i + 2 < _headRings.length && y > _headRings[i + 1].$1) {
    i++;
  }
  final a = _headRings[i], c = _headRings[i + 1];
  final t = ((y - a.$1) / (c.$1 - a.$1)).clamp(0.0, 1.0);
  double kx(int ring) =>
      h.width * (ring == 0 ? h.chin : (ring == 1 ? h.jaw : 1));
  return (
    (a.$5 * kx(i) + (c.$5 * kx(i + 1) - a.$5 * kx(i)) * t) * hh,
    (a.$2 * kx(i) + (c.$2 * kx(i + 1) - a.$2 * kx(i)) * t) * hh,
  );
}

/// The head: a faceted mask with a pointed chin, wide cheeks and a hint of
/// a nose; its front takes the face picture flat on (like PS1 faces), the
/// rest a strip of skin and hair colours by height.
/// With [skull] (and [FacetHead.sidePaint]) the sides and back go into it,
/// textured from the body page's side picture ([Tex.side]).
void buildHead(FacetBuilder b, FacetSpec s, [FacetBuilder? skull]) {
  final sides = s.head.sidePaint ? skull : null;
  final h = s.head, hh = h.height;
  final o = Vector3(0, s.chinY, s.headZ);
  const w = Wt(FJ.head);
  final rings = <List<int>>[];
  for (final (i, r) in _headRings.indexed) {
    final kx = h.width * (i == 0 ? h.chin : (i == 1 ? h.jaw : 1));
    Vector3 p(double x, double z) =>
        o + Vector3(x * kx * hh, r.$1 * hh, z * hh);
    final pts = [
      p(0, r.$9),
      p(r.$7, r.$8),
      p(r.$2, r.$3),
      p(r.$5, r.$6),
      p(0, r.$4),
      p(-r.$5, r.$6),
      p(-r.$2, r.$3),
      p(-r.$7, r.$8),
    ];
    // (The same points, numbered the same, in both pieces.)
    rings.add([
      for (final q in pts)
        () {
          sides?.vert(q, w);
          return b.vert(q, w);
        }(),
    ]);
  }
  final top = o + Vector3(0, hh, -0.04 * hh);
  sides?.vert(top, w);
  final topPoint = b.vert(top, w);
  final centre = o + Vector3(0, hh * 0.5, -0.03 * hh);
  const page = Tex.facePage;
  (double, double) front(int i) {
    final p = b.pos(i) - o;
    return (
      (page / 2 + p.x / hh * page).clamp(4.5, page - 0.5).toDouble(),
      (page - p.y / hh * page).clamp(0.5, page - 0.5).toDouble(),
    );
  }

  // Two thin strips at the picture's left edge colour everything that is
  // not the face: hair-and-nape by height, and plain skin (the jaw).
  (double, double) strip(int i, double column) {
    final p = b.pos(i) - o;
    return (column, (page - p.y / hh * page).clamp(0.5, page - 0.5).toDouble());
  }

  (double, double) sideTex(int i) {
    final p = b.pos(i) - o;
    return Tex.side.at(
      ((Tex.sideFront - p.z / hh) / (Tex.sideFront - Tex.sideBack))
          .clamp(0.0, 1.0)
          .toDouble(),
      (1 - p.y / hh).clamp(0.0, 1.0).toDouble(),
    );
  }

  Vector3 soft(int i) {
    final n = (b.pos(i) - centre).normalized() * 0.55 + Vector3(0, 0.25, 0.9);
    return n.normalized();
  }

  void face(List<int> q) {
    // Which way the polygon looks decides its picture.
    final c = Vector3.zero();
    for (final i in q) {
      c.add(b.pos(i));
    }
    c.scale(1 / q.length);
    final a = b.pos(q[0]), d = b.pos(q[1]), e = b.pos(q[2]);
    var n = (d - a).cross(e - a);
    if (n.dot(c - centre) < 0) n = -n;
    n.normalize();
    final low = (c.y - o.y) < 0.3 * hh;
    if (n.z > 0.25) {
      b.polyFacing(
        q,
        [for (final i in q) front(i)],
        centre,
        n: [for (final i in q) soft(i)],
      );
    } else {
      // The jaw is skin, lit as softly as the face; the rest is hair.
      final jaw = low && n.z > -0.1;
      if (!jaw && sides != null) {
        sides.polyFacing(q, [for (final i in q) sideTex(i)], centre);
        return;
      }
      b.polyFacing(
        q,
        [for (final i in q) strip(i, jaw ? 2.3 : 0.7)],
        centre,
        n: jaw ? [for (final i in q) soft(i)] : null,
      );
    }
  }

  for (var j = 0; j + 1 < rings.length; j++) {
    for (var k = 0; k < 8; k++) {
      face([
        rings[j][k],
        rings[j][(k + 1) % 8],
        rings[j + 1][(k + 1) % 8],
        rings[j + 1][k],
      ]);
    }
  }
  for (var k = 0; k < 8; k++) {
    face([rings.last[k], rings.last[(k + 1) % 8], topPoint]);
  }
  // The nose: a small wedge standing off the face where it is painted,
  // so the profile has one (its sides take the face picture too).
  {
    final tipY = h.noseY, k = h.nose;
    // (A small nose stays as softly lit as the face round it.)
    final sharp = ((k - 0.7) * 1.2).clamp(0.0, 0.6);
    double surf(double y) => headOutline(s, y).$2 - s.headZ;
    Vector3 p(double x, double y, double z) => o + Vector3(x * hh, y * hh, z);
    final tip = b.vert(p(0, tipY, surf(tipY) + 0.052 * k * hh), w),
        bridge = b.vert(
          p(0, tipY + 0.13 * k, surf(tipY + 0.13 * k) - 0.004 * hh),
          w,
        ),
        base = b.vert(
          p(0, tipY - 0.045 * k, surf(tipY - 0.045 * k) - 0.002 * hh),
          w,
        );
    final wing = [
      for (final side in [1.0, -1.0])
        b.vert(
          p(
            side * 0.05 * k * h.noseW,
            tipY - 0.022 * k,
            surf(tipY) - 0.012 * hh,
          ),
          w,
        ),
    ];
    for (final q in [
      [bridge, wing[0], tip],
      [bridge, tip, wing[1]],
      [wing[0], base, tip],
      [base, wing[1], tip],
    ]) {
      final flat = (b.pos(q[1]) - b.pos(q[0])).cross(b.pos(q[2]) - b.pos(q[0]))
        ..normalize();
      final out = flat.z < 0 ? -flat : flat;
      b.polyFacing(
        q,
        [for (final i in q) front(i)],
        centre,
        n: [for (final i in q) (soft(i) + out * sharp).normalized()],
      );
    }
  }
  if (h.ears) {
    // Ears: a flap each side at eye height, swept back; its front takes
    // the ear picture, its back plain skin.
    for (final side in [1.0, -1.0]) {
      final x = headOutline(s, 0.46).$1 / hh;
      Vector3 p(double dx, double y, double z) =>
          o + Vector3(side * (x + dx) * hh, y * hh, z * hh);
      final k = h.earSize;
      const y = 0.44;
      final ft = b.vert(p(-0.03, y + 0.1 * k, 0.03), w),
          fb = b.vert(p(-0.04, y - 0.1 * k, 0.04), w),
          bb = b.vert(p(0.025 * k, y - 0.08 * k, -0.08 * k), w),
          bt = b.vert(p(0.05 * k, y + 0.11 * k, -0.11 * k), w);
      final q = [ft, fb, bb, bt];
      final behind = o + Vector3(0, 0.47 * hh, -0.6 * hh);
      b.polyFacing(q, [
        earTex.at(0, 0),
        earTex.at(0, 1),
        earTex.at(1, 1),
        earTex.at(1, 0),
      ], behind);
      b.polyFacing(q, [
        for (final i in q) strip(i, 3.2),
      ], o + Vector3(side * hh, 0.47 * hh, 0.6 * hh));
    }
  }
  b.polyFacing(rings.first, [
    for (final i in rings.first) strip(i, 2.3),
  ], centre);
}
