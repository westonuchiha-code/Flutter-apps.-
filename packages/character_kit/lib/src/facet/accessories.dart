import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'clear.dart';
import 'layer.dart';
import 'mesh.dart';
import 'parts.dart';
import 'spec.dart';

/// Accessories: what a character wears in its accessory slots
/// ([PartSlot.accessories]), each an [AccessoryPart] built on the joints
/// it follows.
///
/// A hat (the head slot, with a [HatLine]) goes over every hair style:
/// the hair is built as always, then everything of it above the hat's
/// edge is pressed down inside the hat ([pressHairUnder]), so what shows
/// is what would: the fringe, the locks by the ears, the hair at the
/// nape. A hair style that comes with a hat of its own leaves it off.

/// Builds the hair of [s] into [hair], its hat (the hair style's own, or
/// the one worn in the head slot) into [hat], and its other accessories
/// into [acc] (those of the gear page into [gear], if given).
/// [accessories] false: the hair alone.
void buildHairAndAccessories(
  FacetBuilder hair,
  FacetBuilder hat,
  FacetBuilder acc,
  FacetSpec s, {
  bool accessories = true,
  FacetBuilder? gear,
  Map<String, FacetBuilder>? clear,
}) {
  final worn = FacetParts.accessoryOf(s, PartSlot.head);
  final line = worn?.hatLine;
  if (worn == null) {
    FacetParts.hairOf(s).build(hair, hat, s);
  } else if (line == null) {
    // Something on the head that is not a hat to press hair under (a
    // band, a halo): the hair as it is, without a hat of its own; only
    // what would come through the thing itself is tucked under it.
    final press = worn.pressHair;
    final own = press == null || !(identical(hair, hat) || identical(hair, acc))
        ? hair
        : FacetBuilder(hair.pageSize);
    FacetParts.hairOf(s).build(own, FacetBuilder(hat.pageSize), s);
    if (press != null) own.reshape((p) => press(s, p));
    if (!identical(own, hair)) hair.addAll(own);
  } else {
    // (Hair may share a builder with other things: press only its own.)
    final own = identical(hair, hat) || identical(hair, acc)
        ? FacetBuilder(hair.pageSize)
        : hair;
    FacetParts.hairOf(s).build(own, FacetBuilder(hat.pageSize), s);
    pressHairUnder(own, s, line);
    if (!identical(own, hair)) hair.addAll(own);
  }
  if (!accessories) return;
  for (final a in FacetParts.accessoriesOf(s)) {
    final into = a.gear ? gear ?? acc : (a.slot == PartSlot.head ? hat : acc);
    final slot = a.slot.name;
    if (clear == null || clearTint(s.clear[slot]) == null) {
      a.build?.call(into, s);
      continue;
    }
    // See-through: glasses' lenses, or the whole of what is worn there,
    // into a builder of the slot's own ([clear], made as needed).
    final own = clear.putIfAbsent(slot, () => FacetBuilder(into.pageSize));
    if (a.slot == PartSlot.face) {
      into.clearInto = own;
      try {
        a.build?.call(into, s);
      } finally {
        into.clearInto = null;
      }
    } else {
      a.build?.call(own, s);
    }
  }
}

/// Whether [a] has anything to make see-through on [s] (glasses with
/// lenses; any jewellery).
bool takesClear(AccessoryPart a, FacetSpec s) {
  if (a.slot != PartSlot.face) return a.build != null;
  final b = FacetBuilder(Tex.gearPage.toDouble());
  final own = FacetBuilder(b.pageSize);
  b.clearInto = own;
  a.build?.call(b, _withClear(s, PartSlot.face.name, clearTints.first.id));
  return own.triangleCount > 0;
}

FacetSpec _withClear(FacetSpec s, String slot, String id) => FacetSpec(
  name: s.name,
  height: s.height,
  head: s.head,
  palette: s.palette,
  hair: s.hair,
  top: s.top,
  legs: s.legs,
  shoes: s.shoes,
  neckY: s.neckY,
  neckR: s.neckR,
  shoulderY: s.shoulderY,
  shoulderX: s.shoulderX,
  chestY: s.chestY,
  spineY: s.spineY,
  hipsY: s.hipsY,
  legTopY: s.legTopY,
  legX: s.legX,
  kneeY: s.kneeY,
  ankleY: s.ankleY,
  upperArm: s.upperArm,
  foreArm: s.foreArm,
  handLen: s.handLen,
  handW: s.handW,
  torso: s.torso,
  arm: s.arm,
  leg: s.leg,
  footLen: s.footLen,
  footW: s.footW,
  soleH: s.soleH,
  shoeH: s.shoeH,
  headZ: s.headZ,
  stance: s.stance,
  accessories: s.accessories,
  clear: {...s.clear, slot: id},
);

/// Presses the hair in [hair] down under a hat at [line]: every point
/// above the hat's edge comes down to just under it, and in under the
/// hat's own outline.
void pressHairUnder(FacetBuilder hair, FacetSpec s, HatLine line) {
  final hh = s.head.height;
  final (w, f, bk) = headOutline(s, math.max(line.y, 0.5));
  final rx = w + line.pad * hh * 0.5;
  double edge(double z) => s.chinY + line.y * hh + line.tilt * z;
  hair.reshape((p) {
    if (p.y <= edge(p.z) - 0.012 * hh) return p;
    var x = p.x, z = p.z;
    final rz = (z > 0 ? f : bk) + line.pad * hh * 0.5;
    final d = math.sqrt(x * x / (rx * rx) + z * z / (rz * rz));
    if (d > 1) {
      x /= d;
      z /= d;
    }
    return Vector3(x, edge(z) - 0.012 * hh, z);
  });
}

/// Where the front of the torso of [s] is at height [y], [x] from its
/// middle (the clothes' own surface: what a chain or a badge lies on).
double chestSurface(FacetSpec s, double x, double y) {
  final r = torsoOutlineAt(s.torso, y) ?? s.torso.last;
  final pts = ringPoints(
    Vector3(0, y, r.z),
    Tex.torsoSides,
    r.w,
    r.front,
    r.back,
    square: r.square,
  );
  // The front is a flat plane between two corners; beyond them the
  // surface turns back toward the sides.
  final corner = pts[3], side = pts[2];
  final ax = x.abs();
  if (ax <= corner.x || side.x - corner.x < 1e-9) return corner.z;
  final t = ((ax - corner.x) / (side.x - corner.x)).clamp(0.0, 1.0);
  return corner.z + (side.z - corner.z) * t;
}
