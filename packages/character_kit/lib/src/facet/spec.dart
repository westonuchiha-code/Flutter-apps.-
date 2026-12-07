import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;

import 'jewel.dart';
import 'necklace.dart';

/// One level of the torso: half width, depth to the front and to the back
/// of the body's centre line, at height [y] (metres).
class TorsoRing {
  const TorsoRing(
    this.y,
    this.w,
    this.front,
    this.back, {
    this.square = 0.35,
    this.z = 0,
    this.v,
  });
  final double y, w, front, back, square, z;

  /// Texture row (0 top of the torso picture .. 1 bottom); from [y] if not
  /// given. A hem gives its under side a row of its own.
  final double? v;
}

/// One ring of an arm or leg: [t] runs 0 at the shoulder / hip, 1 at the
/// elbow / knee and 2 at the wrist / ankle. Two rings at the same [t] make
/// a hem (a sleeve end, a shorts leg).
class LimbRing {
  const LimbRing(this.t, this.rx, {double? rz, this.v, this.z = 0, this.x = 0})
    : rz = rz ?? rx;
  final double t, rx, rz, z, x;
  final double? v;
}

enum EyeStyle { tall, sharp, round }

enum HairStyle { bob, spikes, bucketHat }

enum TopStyle { cropJacket, layeredTee, pufferVest }

enum LegStyle { shortsAndSlouchSocks, baggyPants, longShorts }

enum ShoeStyle { platform, skate, highTop }

/// The faces a character can wear (each is its own face picture). The
/// first four are the base set every timeline uses ([FacetCharacter.faceAt]);
/// then the emotions, then mouth shapes for lip sync ([visemes]). New
/// faces are only ever added at the end.
enum FacetFace {
  neutral,
  smile,
  blink,
  talk,
  angry,
  sad,
  crying,
  surprised,
  scared,
  worried,
  determined,
  smirk,

  /// A wink of the character's own left / right eye.
  winkLeft,
  winkRight,
  laughing,
  pout,
  sleepy,
  embarrassed,
  disgusted,
  excited,
  thinking,

  /// Mouth shapes with the eyes at rest: wide open ("ah"), round ("oh"),
  /// teeth showing ("ee"), and lips shut ("m", "b", "p").
  mouthA,
  mouthO,
  mouthE,
  mouthClosed;

  /// The emotions (everything that is not a blink or a mouth shape).
  static const expressions = [
    neutral,
    smile,
    angry,
    sad,
    crying,
    surprised,
    scared,
    worried,
    determined,
    smirk,
    winkLeft,
    winkRight,
    laughing,
    pout,
    sleepy,
    embarrassed,
    disgusted,
    excited,
    thinking,
  ];

  /// Mouth shapes for lip sync, from shut to wide open.
  static const visemes = [mouthClosed, mouthE, mouthO, talk, mouthA];

  /// The face called [name] (as [Enum.name]), or null.
  static FacetFace? named(String name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// Colours of a character (ARGB).
class FacetPalette {
  const FacetPalette({
    required this.skin,
    required this.skinShade,
    required this.hair,
    required this.hairShade,
    required this.hairLight,
    required this.eye,
    required this.top,
    required this.topShade,
    required this.accent,
    required this.accentShade,
    required this.under,
    required this.bottom,
    required this.bottomShade,
    required this.shoe,
    required this.shoeShade,
    required this.sole,
    this.blush = 0xFFF08A8A,
    this.line = 0xFF2A2030,
    this.sock = 0xFFF2F0E8,
    this.sockShade = 0xFFC4C6D2,
    this.outer = 0xFF1F8F8F,
    this.outerShade = 0xFF14606E,
    this.trim = 0xFFF1E6CF,
    this.trimShade = 0xFFC2B49C,
    this.hat = 0xFF4A6FA5,
    this.hatShade = 0xFF2F4A78,
    this.metal = 0xFFD8A83A,
    this.metalShade = 0xFF9A6A1E,
    this.hatAccentColor,
    this.hatAccentShadeColor,
    this.hatTrimColor,
    this.hairRoots,
    this.lip,
    this.jewelColor,
    this.jewel2Color,
    this.jewel3Color,
    this.gear = const {},
  });
  final int skin, skinShade, hair, hairShade, hairLight, eye;
  final int top, topShade, accent, accentShade, under;
  final int bottom, bottomShade, shoe, shoeShade, sole;
  final int blush, line, sock, sockShade;

  /// Outerwear (jackets, coats) and its stripes, piping and ribs.
  final int outer, outerShade, trim, trimShade;

  /// Headwear, and jewellery (chains, buckles).
  final int hat, hatShade, metal, metalShade;

  /// A hat's own second and third colours (its ribbon, badge, peak; a
  /// third panel), if they are set apart from the clothes'.
  final int? hatAccentColor, hatAccentShadeColor, hatTrimColor;

  /// The hair's natural colour, where it differs from [hair] (a dyed
  /// top over clipped sides): what a fade and stubble are painted in.
  final int? hairRoots;

  /// What lips are made up in when the face gives no colour of its own,
  /// for skin no rose suits (teal, grey, gold); null: a rose from
  /// [blush].
  final int? lip;

  /// Hair jewellery's colours, if they are set apart: see [jewel].
  final int? jewelColor, jewel2Color, jewel3Color;

  /// What hair jewellery is made of: gold; beads also come in the
  /// accent and in white.
  int get jewel => jewelColor ?? 0xFFE8B83C;
  int get jewel2 => jewel2Color ?? accent;
  int get jewel3 => jewel3Color ?? 0xFFF4EEE0;

  /// A hat's second colour: its own, or the clothes' accent.
  int get hatAccent => hatAccentColor ?? accent;
  int get hatAccentShade =>
      hatAccentShadeColor ?? (hatAccentColor == null ? accentShade : accent);

  /// The colours of the small accessories (glasses, earrings...), by
  /// their own channels (`ColorChannel.gear`); a part paints its own
  /// default for one that is not set.
  final Map<String, int> gear;

  /// The accessory colour [channel], or [orElse] if it is not set.
  int gearColor(String channel, int orElse) => gear[channel] ?? orElse;

  /// A hat's third colour: its own, or the outerwear's trim.
  int get hatTrim => hatTrimColor ?? trim;
}

/// The head: sizes are in head heights.
class FacetHead {
  const FacetHead({
    required this.height,
    this.width = 1,
    this.jaw = 1,
    this.chin = 1,
    this.eyes = EyeStyle.tall,
    this.eyeY = 0.4,
    this.eyeGap = 0.2,
    this.eyeW = 0.2,
    this.eyeH = 0.22,
    this.browTilt = 0,
    this.browThick = 1,
    this.mouthY = 0.17,
    this.freckles = false,
    this.lashes = true,
    this.lashStyle,
    this.lashColor,
    this.ears = false,
    this.earSize = 1,
    this.sidePaint = false,
    this.nose = 1,
    this.noseW = 1,
    this.eyePart,
    this.underEye = 'none',
    this.highlight,
    this.noseStyle,
    this.browStyle,
    this.mouthStyle,
    this.mouthJewel,
    this.noseJewel,
    this.browJewel,
    this.lips,
    this.lipColor,
    this.blushStyle,
    this.beard,
    this.beardColor,
    this.browColor,
    this.marks = const [],
    this.markColor,
    this.eyeTilt = 0,
    this.browY = 0,
    this.browGap = 0,
    this.browSize = 1,
    this.mouthSize = 1,
    double? noseY,
  }) : noseY = noseY ?? eyeY - eyeH * 0.72;

  /// Chin to crown in metres.
  final double height;

  /// Multipliers on the base head: overall width, jaw width, chin width.
  final double width, jaw, chin;
  final EyeStyle eyes;
  final double eyeY, eyeGap, eyeW, eyeH, browTilt, browThick, mouthY;
  final bool freckles, lashes, ears;

  /// The lashes' style (an id of `lashStyles`; null: the eye shape's own,
  /// drawn if [lashes]) and colour (null: the line colour).
  final String? lashStyle;
  final int? lashColor;

  /// Whether the eye shape draws its own lashes (no style chosen).
  bool get ownLashes => lashes && lashStyle == null;

  /// The lashes' colour: the picked one, or [line] (the face's lines).
  int lashOr(int line) => lashColor ?? line;

  /// Placement of the painted parts (see `FaceDesign`): the eyes turned,
  /// the brows lifted, moved apart and scaled, the mouth scaled.
  final double eyeTilt, browY, browGap, browSize, mouthSize;

  /// The sides and back of the head take a painted picture of their own
  /// (hairline round the ear, sideburns, nape) instead of plain colour.
  final bool sidePaint;

  /// The nose: how far it stands out and how wide it is (1: the base
  /// head's), and the height of its tip (under the eyes if not given).
  final double nose, noseW, noseY, earSize;

  /// The eye style worn in place of [eyes]' own painting (an `EyePart`
  /// id with a painter of its own; [eyes] is then the family it belongs
  /// to, which the brows, nose and mouth go by).
  final String? eyePart;

  /// What is drawn under the eyes (an under-eye style's id; see
  /// `face_parts.dart`), and how the eyes' highlights are drawn (a
  /// highlight style's id; null: the eye style's own).
  final String underEye;
  final String? highlight;

  /// How the nose and the brows are drawn (ids of `noseStyles` and
  /// `browStyles`; null: as the eye family draws them).
  final String? noseStyle, browStyle;

  /// The mouth's own shape and how the lips are made up (ids of
  /// `mouthStyles` and `lipStyles`; null: plain), and the lips' colour
  /// (null: a rose mixed from the blush).
  final String? mouthStyle, lips;

  /// What the piercings of the mouth, nose and brow styles that have
  /// one are made of (null: surgical steel).
  final Jewel? mouthJewel, noseJewel, browJewel;
  final int? lipColor;

  /// How the cheeks blush at rest (an id of `blushStyles`; null: the
  /// soft ovals), the brows' colour (null: from the hair), and the
  /// extras on the face (ids of `faceMarks`: freckles, moles, face
  /// paint, eye make-up) with the colour of the painted ones (null: the
  /// accent).
  final String? blushStyle;

  /// Hair on the face (an id of `beardStyles`; null: none), painted in
  /// the hair's own colour.
  final String? beard;

  /// The beard's own colour (null: the hair's): grey in dark hair, or
  /// dyed.
  final int? beardColor;
  final int? browColor, markColor;
  final List<String> marks;
}

/// A character of the base set: one body plan, measured by hand.
class FacetSpec {
  const FacetSpec({
    required this.name,
    required this.height,
    required this.head,
    required this.palette,
    required this.hair,
    required this.top,
    required this.legs,
    required this.shoes,
    required this.neckY,
    required this.neckR,
    required this.shoulderY,
    required this.shoulderX,
    required this.chestY,
    required this.spineY,
    required this.hipsY,
    required this.legTopY,
    required this.legX,
    required this.kneeY,
    required this.ankleY,
    required this.upperArm,
    required this.foreArm,
    required this.handLen,
    required this.handW,
    required this.torso,
    required this.arm,
    required this.leg,
    required this.footLen,
    required this.footW,
    required this.soleH,
    required this.shoeH,
    this.headZ = 0.01,
    this.stance = 0,
    this.hairPart,
    this.topPart,
    this.legPart,
    this.shoePart,
    this.print,
    this.backPrint,
    this.allOver,
    this.treatment,
    this.sleevePrint,
    this.backName,
    this.number,
    this.outerPart,
    this.outer = const [],
    this.topHemY,
    this.topRings = const [],
    this.accessories = const {},
    this.sockPart,
    this.finishes = const {},
    this.clear = const {},
    this.necklaces = const [],
    this.art = const {},
    this.scopes = const {},
  });

  final String name;

  /// Top of the skull above the ground (hair and hats go higher).
  final double height;
  final FacetHead head;
  final FacetPalette palette;

  /// Each clothes slot's own palette (`ColorScope`), where it differs
  /// from [palette]: a colour changed on one slot's page is kept for that
  /// slot alone. Missing: [palette].
  final Map<String, FacetPalette> scopes;

  /// This spec as the painters of [scope] see it: its palette.
  FacetSpec inScope(String scope) {
    final pal = scopes[scope];
    if (pal == null) return this;
    return FacetSpec(
      name: name,
      height: height,
      head: head,
      palette: pal,
      hair: hair,
      top: top,
      legs: legs,
      shoes: shoes,
      neckY: neckY,
      neckR: neckR,
      shoulderY: shoulderY,
      shoulderX: shoulderX,
      chestY: chestY,
      spineY: spineY,
      hipsY: hipsY,
      legTopY: legTopY,
      legX: legX,
      kneeY: kneeY,
      ankleY: ankleY,
      upperArm: upperArm,
      foreArm: foreArm,
      handLen: handLen,
      handW: handW,
      torso: torso,
      arm: arm,
      leg: leg,
      footLen: footLen,
      footW: footW,
      soleH: soleH,
      shoeH: shoeH,
      headZ: headZ,
      stance: stance,
      hairPart: hairPart,
      topPart: topPart,
      legPart: legPart,
      shoePart: shoePart,
      print: print,
      backPrint: backPrint,
      allOver: allOver,
      treatment: treatment,
      sleevePrint: sleevePrint,
      backName: backName,
      number: number,
      outerPart: outerPart,
      topHemY: topHemY,
      topRings: topRings,
      outer: outer,
      accessories: accessories,
      sockPart: sockPart,
      finishes: finishes,
      clear: clear,
      necklaces: necklaces,
      art: art,
      scopes: scopes,
    );
  }

  final HairStyle hair;
  final TopStyle top;
  final LegStyle legs;
  final ShoeStyle shoes;

  /// Registered parts (see [FacetParts]) worn in place of the built-in
  /// styles above, by id: a hair, a top, legs, shoes. Null: the style's
  /// own part.
  final String? hairPart, topPart, legPart, shoePart;

  /// The picture printed on the chest of tops that take one (a
  /// `ChestPrint` id), if any.
  final String? print;

  /// The picture printed on the back (a `PrintArt` id), if any.
  final String? backPrint;

  /// The print repeated all over the top (a tile's id), if any.
  final String? allOver;

  /// What has been done to the top's cloth (a `Treatment`), if anything.
  final String? treatment;

  /// The print down the outside of the long sleeves, if any.
  final String? sleevePrint;

  /// The owner's own paintings by where they go ('chest', 'back'): worn
  /// while [print] (or [backPrint]) is `ownPrint`.
  final Map<String, PaintedArt> art;

  /// The name and number on a jersey's back (`jerseyBack`): its own
  /// name, and the number its chest print ends in, if not given.
  final String? backName, number;

  /// A jacket worn open over the top (a `TopPart` id) and its shell's
  /// rings, hem to collar (the arms are then the jacket's sleeves).
  final String? outerPart;
  final List<TorsoRing> outer;

  /// Where the top's own hem is when an open jacket is worn over it (the
  /// top's rings under the shell are moved to the shell's heights, so the
  /// hem can't be found from [torso] there); null: find it in [torso].
  final double? topHemY;

  /// The top's own rings, bottom to top, as cut, when an open jacket is
  /// worn over it ([torso] has them moved to the shell's heights there,
  /// and its collar may be tucked under the jacket's); empty otherwise.
  /// A top's painter that places things by its own rings reads these.
  final List<TorsoRing> topRings;

  /// What is worn in the accessory slots: `AccessoryPart` ids by the
  /// slot's name ('head', 'neck' ...).
  final Map<String, String> accessories;

  /// Socks worn as a part of their own (a `SockPart` id that builds
  /// some), over whatever the legs show there.
  final String? sockPart;

  /// How the cloth of each slot is finished, where it is not just
  /// painted: 'photo' or 'redraw' by the slot's name ('top', 'outer',
  /// 'bottom', 'shoes', 'head', 'neck'). See `wardrobe/fabric.dart`.
  final Map<String, String> finishes;

  /// What is see-through, by the accessory slot's name: the lenses of
  /// glasses ('face'), or the whole of what is worn at 'ears', 'neck',
  /// 'wrists' or 'hands'; each a `ClearTint` id (clear plastic, glass).
  final Map<String, String> clear;

  /// Its own necklaces (worn by the part `neck_necklaces`), layered in
  /// this order.
  final List<Necklace> necklaces;

  // Joints (metres above the ground / from the centre line).
  final double neckY, neckR, shoulderY, shoulderX, chestY, spineY, hipsY;
  final double legTopY, legX, kneeY, ankleY;
  final double upperArm, foreArm, handLen, handW;
  final double headZ;

  /// How far the ankles stand out from under the hips.
  final double stance;

  /// Bottom to top.
  final List<TorsoRing> torso;

  /// Shoulder to wrist, hip to ankle.
  final List<LimbRing> arm, leg;
  final double footLen, footW, soleH, shoeH;

  /// Where the chin is.
  double get chinY => height - head.height;
  double get footX => legX + stance;
}
