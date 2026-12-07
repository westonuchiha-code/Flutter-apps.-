import 'package:engine3d/engine3d.dart' show Vector3;

import 'body.dart';
import 'emotion.dart';
import 'accessories.dart';
import 'fit.dart';
import 'lashes.dart';
import 'layer.dart';
import 'mesh.dart';
import 'painter.dart';
import 'parts_builtin.dart';
import 'spec.dart';
import 'wardrobe/fabric.dart';
import 'wardrobe/print_panel.dart' show PrintPlacement;

/// Where a part goes on a character. The last six are the accessory
/// slots.
enum PartSlot {
  body,
  eyes,
  hair,
  top,
  bottom,
  shoes,
  socks,
  head,
  face,
  neck,
  wrists,
  back,
  held,

  /// Worn in the hair itself: cuffs, rings, beads and shells on locs,
  /// braids and twists (painted on their ropes; under a hat they are
  /// still there).
  locks,
  ears,

  /// Rings (on the gear page).
  hands,

  /// Belts, wallet chains and leg straps (on the gear page).
  waist;

  static const accessories = [
    head,
    face,
    ears,
    neck,
    wrists,
    hands,
    back,
    waist,
    held,
    locks,
  ];
}

/// The colours a character is painted from, by name (the fields of
/// [FacetPalette]); parts say which of them they use.
abstract final class ColorChannel {
  static const skin = 'skin', skinShade = 'skinShade';
  static const hair = 'hair', hairShade = 'hairShade', hairLight = 'hairLight';

  /// The hair's own colour where it is clipped short (a fade under a
  /// dyed top); not given: the hair's.
  static const hairRoots = 'hairRoots';

  /// Hair jewellery's colours: beads come in all three; cuffs and rings
  /// in the first (not given: gold, then the accent and white).
  static const jewel = 'jewel', jewel2 = 'jewel2', jewel3 = 'jewel3';
  static const eye = 'eye', blush = 'blush', line = 'line';
  static const top = 'top', topShade = 'topShade';
  static const accent = 'accent', accentShade = 'accentShade', under = 'under';
  static const bottom = 'bottom', bottomShade = 'bottomShade';
  static const shoe = 'shoe', shoeShade = 'shoeShade', sole = 'sole';

  /// A shoe's own second colours (kept in `FacetPalette.gear`): a panel
  /// of its upper, its heel and tongue, its laces. A shoe paints its own
  /// default for one that is not set.
  static const shoePanel = 'shoePanel', shoeHeel = 'shoeHeel', lace = 'lace';
  static const shoeTrim = [shoePanel, shoeHeel, lace];

  /// A bottom's own second colours (kept in `FacetPalette.gear`, so they
  /// never recolour anything else worn): its trim (pockets, stripes,
  /// cuffs, piping) and its hardware (buttons, buckles, zips, toggles).
  /// A bottom paints its own default for one that is not set.
  static const bottomTrim = 'bottomTrim', bottomMetal = 'bottomMetal';
  static const bottomGear = [bottomTrim, bottomMetal];
  static const sock = 'sock', sockShade = 'sockShade';
  static const outer = 'outer', outerShade = 'outerShade';
  static const trim = 'trim', trimShade = 'trimShade';
  static const hat = 'hat', hatShade = 'hatShade';
  static const metal = 'metal', metalShade = 'metalShade';
  static const hatAccent = 'hatAccent', hatAccentShade = 'hatAccentShade';
  static const hatTrim = 'hatTrim';

  /// Glasses: the frame, its second colour (the arms' wood, the foot of
  /// a gradient, a print), the lenses (the second one where the two
  /// differ), and its metal (bridge, hinges, arms).
  static const frame = 'frame', frame2 = 'frame2';
  static const lens = 'lens', lens2 = 'lens2', frameMetal = 'frameMetal';

  /// A necklace's own colour (a strap, beads, enamel, plastic).
  static const necklace = 'necklace';

  /// A necklace set's second metal (a pendant's, another layer's).
  static const pendant = 'pendant';

  /// Earrings: their colour, a second one, and their metal.
  static const earring = 'earring', earring2 = 'earring2';
  static const earMetal = 'earMetal';

  /// Bracelets and watches: two colours and a third (their metal, or a
  /// third colour of beads).
  static const wrist = 'wrist', wrist2 = 'wrist2';
  static const wristMetal = 'wristMetal';

  /// Rings: two colours and their metal.
  static const ring = 'ring', ring2 = 'ring2', ringMetal = 'ringMetal';

  /// Bags: two colours and their metal (zips, studs, clasps).
  static const bag = 'bag', bag2 = 'bag2', bagMetal = 'bagMetal';

  /// Belts and straps: two colours and their metal.
  static const belt = 'belt', belt2 = 'belt2', beltMetal = 'beltMetal';

  /// The small accessories' own channels (kept in `FacetPalette.gear`).
  static const gear = [
    frame, frame2, lens, lens2, frameMetal, necklace, pendant, //
    earring, earring2, earMetal, wrist, wrist2, wristMetal, //
    ring, ring2, ringMetal, bag, bag2, bagMetal, belt, belt2, beltMetal,
  ];

  static const all = [
    skin, skinShade, hair, hairShade, hairLight, eye, top, topShade, //
    accent, accentShade, under, bottom, bottomShade, shoe, shoeShade, sole,
    blush, line, sock, sockShade, outer, outerShade, trim, trimShade, //
    hat, hatShade, metal, metalShade, hatAccent, hatAccentShade, hatTrim,
    hairRoots, jewel, jewel2, jewel3,
    ...gear,
    ...shoeTrim,
    ...bottomGear,
  ];
}

/// Whose colours a colour belongs to. Each clothes slot keeps its own
/// copy of a colour changed on its page, under `<scope>:<channel>` in
/// `CharacterDesign.colors`, so that change paints that slot alone (the
/// shorts' accent band never recolours the shoes). A channel a scope has
/// not changed is the design's own. A scoped 0 is "not set" there: the
/// part's own default.
abstract final class ColorScope {
  /// The top (and the jacket over it, its prints, the arms).
  static const top = 'top';
  static const bottom = 'bottom', shoes = 'shoes', socks = 'socks';
  static const all = [top, bottom, shoes, socks];

  /// The key of [channel] in [scope].
  static String key(String scope, String channel) => '$scope:$channel';

  /// (scope, channel) of a scoped key, or null for a plain channel.
  static (String, String)? split(String key) {
    final i = key.indexOf(':');
    return i < 0 ? null : (key.substring(0, i), key.substring(i + 1));
  }
}

/// The most triangles a model may have (the PS1 budget; the clean look
/// is the same mesh), the fewest that still look the part, and what each
/// kind of part may spend of it. [max] is what a body in one layer of
/// clothes aims for (the base set keeps to it); [full] is the limit for a
/// whole outfit, with outerwear and accessories.
abstract final class FacetBudget {
  static const min = 500, max = 900, full = 1200;

  /// What a jacket's shell may add to the top's share when it is worn
  /// open over another top.
  static const shell = 120;

  /// What a print panel may add to the top's share (the torso is cut
  /// along its edges): one on the chest, one on the back (which is in up
  /// to five pieces on the page).
  static const print = 52, backPrint = 115;
  static const perSlot = {
    PartSlot.hair: 200,
    PartSlot.top: 290,
    PartSlot.bottom: 260,
    PartSlot.shoes: 150,
    PartSlot.socks: 96,
    PartSlot.head: 150,
    PartSlot.face: 60,
    PartSlot.neck: 80,
    PartSlot.wrists: 40,
    PartSlot.back: 120,
    PartSlot.held: 200,
    PartSlot.locks: 0,
    PartSlot.ears: 48,
    PartSlot.hands: 48,
    PartSlot.waist: 68,
  };
}

typedef PartPaint = void Function(Painter p, FacetSpec s);

/// A named set of colours for a part: [colors] by [ColorChannel].
class Colorway {
  const Colorway(this.name, this.colors);
  final String name;
  final Map<String, int> colors;
}

typedef HairBuild = void Function(
  FacetBuilder hair,
  FacetBuilder hat,
  FacetSpec s,
);

/// Something a character can be put together from. Parts are registered
/// with [FacetParts] under their [slot] and [id]; a design names them by
/// id.
abstract class FacetPart {
  const FacetPart({
    required this.id,
    required this.slot,
    required this.label,
    this.fits = const {},
    this.channels = const [],
    this.triangles,
    this.colorways = const [],
    this.defaultFinish = FabricFinish.painted,
  });

  final String id;
  final PartSlot slot;

  /// What a creator shows for it.
  final String label;

  /// The body types (ids of [BodyPart]s) it can be worn on; empty: all.
  final Set<String> fits;

  /// The colour channels ([ColorChannel]) it is painted from: what a creator
  /// offers to recolour when this part is chosen.
  final List<String> channels;

  /// The most triangles it may spend (both looks share the mesh); the
  /// slot's budget ([FacetBudget.perSlot]) if not given.
  final int? triangles;

  /// How its cloth (or metal) is finished unless the design says
  /// otherwise: what a creator shows pre-selected. See
  /// `wardrobe/fabric.dart`.
  final FabricFinish defaultFinish;

  /// Ready-made colourings of it, for a creator to offer.
  final List<Colorway> colorways;

  int? get budget => triangles ?? FacetBudget.perSlot[slot];

  bool fitsBody(String body) => fits.isEmpty || fits.contains(body);
}

/// A body type: the skeleton's measures, the head's size and the hands
/// ([base] is read for its joints; what it wears there is not used).
class BodyPart extends FacetPart {
  const BodyPart({
    required super.id,
    required super.label,
    required this.base,
    BodyForm? form,
  }) : measured = form,
       super(slot: PartSlot.body, channels: const [ColorChannel.skin]);
  final FacetSpec base;

  /// The bare body as measured, if it was.
  final BodyForm? measured;

  /// The bare body clothes are cut from (estimated from the joints if
  /// the body type gives none).
  BodyForm get form => measured ?? BodyForm.estimate(base);
}

/// An eye shape.
class EyePart extends FacetPart {
  const EyePart({
    required super.id,
    required super.label,
    required this.style,
    this.paint,
    this.lids,
  }) : super(slot: PartSlot.eyes, channels: const [ColorChannel.eye]);

  /// The family it belongs to (what the brows, nose and mouth go by);
  /// with no [paint], the style it is.
  final EyeStyle style;

  /// Paints one eye in place of the family's own (see `face_parts.dart`).
  final EyePaint? paint;

  /// Where [paint]'s lids are, for the lash styles (null: the family's).
  final EyeLids Function(double ew, double eh)? lids;
}

/// How an eye is, for its painter: open, shut, or open with the cheeks
/// pushed up under it (a smile).
enum EyeMode { open, shut, cheeks }

/// Paints one eye of [s] on the face picture: its box is [ew] by [eh]
/// texels round ([ex], [ey]); [d] is 1 for the eye on the picture's
/// right (its outer corner is toward +[d]). [look] and [eye] are the
/// emotion's (gaze, pupil size); lids, squints and tears are drawn over
/// it afterwards, the same for every style.
typedef EyePaint = void Function(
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
);

/// A hair style (or hair under a hat): how it is built, and what the
/// head's own pictures need to know about it.
class HairPart extends FacetPart {
  const HairPart({
    required super.id,
    required super.label,
    required this.build,
    this.style,
    this.hairline = 0.78,
    this.fringeShadow = 0.6,
    this.sideHair = 0.4,
    this.sidePaint = true,
    this.paintExtra,
    this.paintHair,
    this.sideCut,
    this.movers,
    super.fits,
    super.channels = const [ColorChannel.hair],
    super.colorways,
    super.triangles,
  }) : super(slot: PartSlot.hair);

  /// The built-in style it stands for, if it is one.
  final HairStyle? style;
  final HairBuild build;

  /// On the face picture, in head heights above the chin: where the hair
  /// begins on the forehead, where the fringe's shadow ends, and (for
  /// heads without a side picture) down to where the sides are hair.
  final double hairline, fringeShadow, sideHair;

  /// Whether the head's sides show (and so get their painted picture).
  final bool sidePaint;

  /// Paints what else it needs on the body page (a hat: [Tex.extra]).
  final PartPaint? paintExtra;

  /// Paints the hair picture ([Tex.hair], already the painter's region)
  /// in place of the locks every style shares: curls, stubble.
  final PartPaint? paintHair;

  /// How the hair on the head's side picture is cut (with [sidePaint]):
  /// null: short, with ragged ends; 'fade': clipped to stubble that
  /// fades out to the skin; 'bare': none; 'shadow': shaved, only the
  /// shadow of the hair.
  final String? sideCut;

  /// Its loose parts, that hang and sway of themselves (long locs).
  final List<FacetMover> Function(FacetSpec s)? movers;
}

/// Rings a top gives one body type: the torso (bottom to top) and an arm.
typedef TopFit = ({List<TorsoRing> torso, List<LimbRing> arm});

/// A top. Its shape is measured per body type ([shapes]) or cut from any
/// body's form ([fit]: the torso from the hem up, and an arm; the seat
/// under the hem comes from the bottom worn with it); it is painted by
/// its built-in [style], or by [paintTorso] / [paintArm] if given.
class TopPart extends FacetPart {
  const TopPart({
    required super.id,
    required super.label,
    this.style = TopStyle.layeredTee,
    this.shapes = const {},
    this.fit,
    this.paintTorso,
    this.paintArm,
    this.paintShell,
    this.buildExtra,
    this.prints,
    super.fits,
    super.channels,
    super.triangles,
    super.colorways,
    super.defaultFinish,
  }) : super(slot: PartSlot.top);
  final TopStyle style;
  final Map<String, TopFit> shapes;
  final TopFit Function(BodyForm f)? fit;
  final PartPaint? paintTorso, paintArm;

  /// Outerwear: paints its shell ([Tex.outer]) when it is worn open over
  /// another top (its [fit] then gives the shell and the sleeves).
  final PartPaint? paintShell;

  /// Adds what its rings cannot give it (a hood): into the body when it
  /// is the top, into its shell when it is worn open.
  final void Function(FacetBuilder b, FacetSpec s)? buildExtra;

  /// Where it takes big prints (`PrintArt`: a chest print, a back
  /// print), if it does.
  final PrintPlacement? prints;

  /// Whether it can be worn over another top.
  bool get isOuter => paintShell != null && fit != null;

  /// Whether there is a shape of it for the body type [body].
  bool hasShape(String body) => shapes.containsKey(body) || fit != null;
}

/// Legs and what covers them (socks included, for now).
class BottomPart extends FacetPart {
  const BottomPart({
    required super.id,
    required super.label,
    this.style = LegStyle.baggyPants,
    this.shapes = const {},
    this.fit,
    this.seatEase = 1.12,
    this.paintLeg,
    this.paintSeat,
    this.paintOver,
    this.buildExtra,
    super.fits,
    super.channels,
    super.triangles,
    super.colorways,
    super.defaultFinish,
  }) : super(slot: PartSlot.bottom);
  final LegStyle style;
  final Map<String, List<LimbRing>> shapes;

  /// A leg cut from any body's form (in place of [shapes]).
  final List<LimbRing> Function(BodyForm f)? fit;

  /// How loose it sits on the hips (the seat under a fitted top's hem).
  final double seatEase;
  final PartPaint? paintLeg;

  /// Paints its seat on the torso picture, from the row [from] (just
  /// under the top's hem) down; tops cut by [TopPart.fit] call it.
  final void Function(Painter p, FacetSpec s, double from)? paintSeat;

  /// Paints over the torso picture once the top has painted it (and its
  /// prints): what a bottom wears over the top, an overall's bib and
  /// straps.
  final PartPaint? paintOver;

  /// Builds what its legs cannot give it (a skirt) into [skirt], a piece
  /// sorted with the body ('skirt'), and the dark plate under its hem
  /// into [shade] (see `buildHemShade`).
  final void Function(FacetBuilder skirt, FacetBuilder shade, FacetSpec s)?
  buildExtra;

  bool hasShape(String body) => shapes.containsKey(body) || fit != null;
}

/// Sizes of a shoe on one body type.
typedef ShoeFit = ({double len, double width, double sole, double height});

class ShoePart extends FacetPart {
  const ShoePart({
    required super.id,
    required super.label,
    this.style = ShoeStyle.skate,
    this.shapes = const {},
    this.fit,
    this.build,
    this.paintShoe,
    super.fits,
    super.channels,
    super.triangles,
    super.colorways,
    super.defaultFinish,
  }) : super(slot: PartSlot.shoes);
  final ShoeStyle style;
  final Map<String, ShoeFit> shapes;

  /// Sizes for any body's form (in place of [shapes]).
  final ShoeFit Function(BodyForm f)? fit;

  /// Builds one shoe ([side] 1: the left) in place of the built-in shape.
  final void Function(FacetBuilder b, FacetSpec s, double side)? build;
  final PartPaint? paintShoe;

  bool hasShape(String body) => shapes.containsKey(body) || fit != null;
}

/// Socks as their own choice. The plain pair is whatever the bottom
/// paints on its legs; one with a [build] is a tube of its own round the
/// ankle and shin (one leg, [side] 1: the left), over what is there,
/// painted in [Tex.sock]. Under long trousers it builds nothing.
class SockPart extends FacetPart {
  const SockPart({
    required super.id,
    required super.label,
    this.build,
    this.paint,
    super.channels = const [ColorChannel.sock],
    super.triangles = 96,
    super.colorways,
    super.defaultFinish,
  }) : super(slot: PartSlot.socks);
  final void Function(FacetBuilder b, FacetSpec s, double side)? build;
  final PartPaint? paint;
}

/// Where a hat sits on the head, for the hair under it: its edge is [y]
/// head heights above the chin at the middle of the head, rising [tilt]
/// metres per metre toward the front; its inside stands [pad] head
/// heights off the skull. Hair above the edge is pressed down inside the
/// hat (see `accessories.dart`), so a hat goes over every hair style.
class HatLine {
  const HatLine(this.y, {this.tilt = 0, this.pad = 0.03});
  final double y, tilt, pad;
}

/// How a [FacetMover] moves.
enum MoverKind {
  /// Turns steadily about its axis (a propeller).
  spin,

  /// Stands along its axis on a spring: it lags behind the joint's
  /// movement and wobbles back (an antenna, a tentacle), and sways a
  /// little even when all is still.
  spring,

  /// Floats, bobbing gently along its axis (a halo).
  bob,

  /// Hangs along its axis from its pivot (a loose loc, a braid): the
  /// pivot goes with the joint, but it hangs as the body stands, not as
  /// the joint turns; it lags, swings and settles like a spring.
  hang,
}

/// A part of an accessory that moves on its own: a rigid piece on a
/// joint, turning about [pivot]. It is a node of its own (not skinned),
/// animated by `FacetCharacter.animate`.
class FacetMover {
  FacetMover({
    required this.name,
    required this.pivot,
    required this.build,
    this.joint = FJ.head,
    this.kind = MoverKind.spin,
    Vector3? axis,
    this.rate = 1.5,
    this.length = 0.1,
    this.phase = 0,
    this.gear = false,
  }) : axis = (axis ?? Vector3(0, 1, 0)).normalized();
  final String name;

  /// The joint it rides on (an [FJ] number).
  final int joint;

  /// Where it turns, in the character's bind pose (metres).
  final Vector3 pivot;

  /// The axis it spins about, or the way it stands at rest.
  final Vector3 axis;
  final MoverKind kind;

  /// Turns a second (spin), wobbles a second (spring) or bobs a second.
  final double rate;

  /// A spring's reach from its pivot to its heavy end; how far a bob
  /// travels (metres).
  final double length;

  /// Sets two of a kind out of step with each other (0..1).
  final double phase;

  /// Whether it is built on the gear page (an earring) and not the body
  /// page; it is then drawn with the small accessories, under the hair.
  final bool gear;

  /// Adds its facets, in the bind pose (where it is at rest).
  final void Function(FacetBuilder b) build;
}

/// Something worn in an accessory slot ([PartSlot.accessories]): built on
/// the joints it follows, painted in its slot's own corner of the body
/// page (a hat: [Tex.extra]; neckwear: [Tex.neckwear]).
class AccessoryPart extends FacetPart {
  const AccessoryPart({
    required super.id,
    required super.slot,
    required super.label,
    this.build,
    this.paint,
    this.hatLine,
    this.pressHair,
    this.movers,
    this.gear = false,
    super.fits,
    super.channels,
    super.triangles,
    super.colorways,
    super.defaultFinish,
  });

  /// Adds its facets. A hat goes into the hat piece (one-sided, drawn
  /// over the hair); everything else into the accessories piece
  /// (two-sided, drawn just over the body).
  final void Function(FacetBuilder b, FacetSpec s)? build;
  final PartPaint? paint;

  /// A hat: where it sits (the hair is pressed down under it). Whatever
  /// is worn on the head, a hair style's own hat is left off.
  final HatLine? hatLine;

  /// Something on the head that is not a hat (a band): moves each point
  /// of the hair that would come through it to under it.
  final Vector3 Function(FacetSpec s, Vector3 p)? pressHair;

  /// Whether it is built and painted on the gear page ([Tex.gearPage]: a
  /// small page of its own for glasses and other small things, since
  /// the body page is full) and not on the body page.
  final bool gear;

  /// Its moving parts (a propeller, bobbles on springs), if it has any.
  final List<FacetMover> Function(FacetSpec s)? movers;
}

/// Every part a character can be made from. The built-in ones are in
/// `parts_builtin.dart`; a new hair, outfit or accessory is one file that
/// defines its part, and one line adding it to that list (or a
/// [register] call from an app, for parts of its own).
abstract final class FacetParts {
  static final _parts = <PartSlot, Map<String, FacetPart>>{};
  static bool _ready = false;

  static void _ensure() {
    if (_ready) return;
    _ready = true;
    for (final p in builtinParts) {
      register(p);
    }
  }

  /// Adds [part] (replacing one with the same slot and id).
  static void register(FacetPart part) {
    _ensure();
    if (part.slot != PartSlot.body && part is BodyPart) {
      throw ArgumentError('A body part goes in the body slot');
    }
    (_parts[part.slot] ??= {})[part.id] = part;
  }

  /// The parts of [slot], in the order they were registered.
  static List<FacetPart> inSlot(PartSlot slot) {
    _ensure();
    return [...?_parts[slot]?.values];
  }

  /// The parts of [slot] that can be worn on the body type [body].
  static List<FacetPart> fitting(PartSlot slot, String body) => [
    for (final p in inSlot(slot))
      if (p.fitsBody(body)) p,
  ];

  static FacetPart? find(PartSlot slot, String? id) {
    _ensure();
    return _parts[slot]?[id];
  }

  static T? _as<T extends FacetPart>(PartSlot slot, String? id) {
    final p = find(slot, id);
    return p is T ? p : null;
  }

  static BodyPart? body(String? id) => _as(PartSlot.body, id);
  static EyePart? eyes(String? id) => _as(PartSlot.eyes, id);
  static HairPart? hair(String? id) => _as(PartSlot.hair, id);
  static TopPart? top(String? id) => _as(PartSlot.top, id);
  static BottomPart? bottom(String? id) => _as(PartSlot.bottom, id);
  static ShoePart? shoes(String? id) => _as(PartSlot.shoes, id);

  /// The hair part [s] wears: its [FacetSpec.hairPart], or its style's own.
  static HairPart hairOf(FacetSpec s) => hair(s.hairPart) ?? hair(s.hair.name)!;

  /// The parts [s] names in place of its built-in styles (null: none).
  static TopPart? topOf(FacetSpec s) => top(s.topPart);
  static TopPart? outerOf(FacetSpec s) => top(s.outerPart);
  static SockPart? sockOf(FacetSpec s) => _as(PartSlot.socks, s.sockPart);

  /// What [s] wears in the accessory slot [slot], if anything.
  static AccessoryPart? accessoryOf(FacetSpec s, PartSlot slot) =>
      _as(slot, s.accessories[slot.name]);

  /// The moving parts of everything [s] wears.
  static List<FacetMover> moversOf(FacetSpec s) => [
    ...?hairOf(s).movers?.call(s),
    for (final a in accessoriesOf(s)) ...?a.movers?.call(s),
  ];

  /// [moversOf] with the accessory slot each comes from (null: the
  /// hair's).
  static List<(FacetMover, String?)> moverSlotsOf(FacetSpec s) => [
    for (final m in hairOf(s).movers?.call(s) ?? const <FacetMover>[])
      (m, null),
    for (final a in accessoriesOf(s))
      for (final m in a.movers?.call(s) ?? const <FacetMover>[])
        (m, a.slot.name),
  ];

  /// Everything [s] wears in its accessory slots.
  static List<AccessoryPart> accessoriesOf(FacetSpec s) => [
    for (final slot in PartSlot.accessories) ?accessoryOf(s, slot),
  ];
  static BottomPart? bottomOf(FacetSpec s) => bottom(s.legPart);
  static ShoePart? shoeOf(FacetSpec s) => shoes(s.shoePart);

  /// How many triangles [s] comes to (its meshes, without painting).
  static int triangleCount(FacetSpec s) {
    final b = FacetBuilder(Tex.page.toDouble());
    final hat = FacetBuilder(Tex.page.toDouble());
    buildTorso(b, s);
    buildOuterShell(b, s);
    buildHemShade(b, s);
    buildTopExtras(b, b, s);
    for (final side in [1.0, -1.0]) {
      buildArm(b, s, side);
      buildLeg(b, s, side);
      buildHand(b, s, side);
      buildShoe(b, s, side);
      sockOf(s)?.build?.call(b, s, side);
    }
    bottomOf(s)?.buildExtra?.call(b, b, s);
    final head = FacetBuilder(Tex.facePage.toDouble());
    final skull = FacetBuilder(Tex.page.toDouble());
    buildHead(head, s, skull);
    buildHairAndAccessories(b, hat, b, s);
    for (final m in moversOf(s)) {
      m.build(b);
    }
    return b.triangleCount +
        hat.triangleCount +
        head.triangleCount +
        skull.triangleCount;
  }

  /// What each budgeted slot spends on [s] (triangles).
  static Map<PartSlot, int> spent(FacetSpec s) {
    int count(void Function(FacetBuilder b, FacetBuilder hat) build) {
      final b = FacetBuilder(Tex.page.toDouble());
      final hat = FacetBuilder(Tex.page.toDouble());
      build(b, hat);
      return b.triangleCount + hat.triangleCount;
    }

    return {
      PartSlot.hair: count(
        (b, hat) => buildHairAndAccessories(b, hat, b, s, accessories: false),
      ),
      for (final a in accessoriesOf(s))
        a.slot: count((b, _) {
          a.build?.call(b, s);
          for (final m in a.movers?.call(s) ?? const <FacetMover>[]) {
            m.build(b);
          }
        }),
      PartSlot.top: count((b, _) {
        buildTorso(b, s);
        buildOuterShell(b, s);
        buildHemShade(b, s);
        buildTopExtras(b, b, s);
        buildArm(b, s, 1);
        buildArm(b, s, -1);
      }),
      PartSlot.bottom: count((b, _) {
        buildLeg(b, s, 1);
        buildLeg(b, s, -1);
        bottomOf(s)?.buildExtra?.call(b, b, s);
      }),
      PartSlot.shoes: count((b, _) {
        buildShoe(b, s, 1);
        buildShoe(b, s, -1);
      }),
      PartSlot.socks: count((b, _) {
        sockOf(s)?.build?.call(b, s, 1);
        sockOf(s)?.build?.call(b, s, -1);
      }),
    };
  }
}
