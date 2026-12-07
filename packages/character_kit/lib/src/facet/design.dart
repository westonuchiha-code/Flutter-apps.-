import 'dart:math' as math;

import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;

import 'clear.dart';
import 'jewel.dart';
import 'necklace.dart';
import 'wardrobe/necklaces.dart';
import 'face_parts.dart';
import 'fit.dart';
import 'lashes.dart';
import 'layer.dart';
import 'painter.dart';
import 'parts.dart';
import 'spec.dart';
import 'weapons.dart';
import 'wardrobe/fabric.dart';
import 'wardrobe/print_panel.dart';

/// Sliders on a body type (1: as measured). [height] scales the whole
/// body, [head] the head, [legs] the length of the legs, [shoulders]
/// their width, [build] how thick the body and limbs are.
class Proportions {
  const Proportions({
    this.height = 1,
    this.head = 1,
    this.legs = 1,
    this.shoulders = 1,
    this.build = 1,
  });
  final double height, head, legs, shoulders, build;

  /// How far a slider may go either way.
  static const min = 0.85, max = 1.15;

  bool get isIdentity =>
      height == 1 && head == 1 && legs == 1 && shoulders == 1 && build == 1;

  Map<String, double> get _values => {
    'height': height,
    'head': head,
    'legs': legs,
    'shoulders': shoulders,
    'build': build,
  };

  Map<String, Object?> toJson() => _values;

  factory Proportions.fromJson(Object? j) {
    double v(String k) => j is Map ? (j[k] as num?)?.toDouble() ?? 1 : 1;
    return Proportions(
      height: v('height'),
      head: v('head'),
      legs: v('legs'),
      shoulders: v('shoulders'),
      build: v('build'),
    );
  }
}

/// The body type is a starting shape; these reshape it part by part. Each
/// goes from -1 to 1, 0 being the body type's own shape (all 0: exactly
/// the body as measured). The skeleton keeps its joints, so every move
/// still plays; the clothes are lofted on the reshaped body and follow.
///
/// What a full step (1) does, chosen to read at PS1 size without
/// breaking the clothes:
///  * [torsoWidth]: chest, ribs and shoulders 14% wider (10% deeper),
///    fading out to the hips and to the collar.
///  * [torsoLength]: hips to neck 10% longer (the arms and head ride up).
///  * [hips]: hips and seat 14% wider (8% deeper), the legs set 12%
///    further apart and the top of the thighs 10% fuller.
///  * [armWidth]: arms 22% thicker.  [armLength]: arms 12% longer.
///  * [hands]: hands 22% bigger.
///  * [legWidth]: thighs 20% thicker, easing to 8% at the ankle (the
///    shoes still fit).  Leg length is [Proportions.legs].
///  * [feet]: feet and shoes 18% longer and wider.
///  * [neckLength]: the head 13% of its height higher (8% lower at -1:
///    the chin must clear the collar).  [neckWidth]: neck 22% thicker.
/// Head size is [Proportions.head].
class BodyTweaks {
  const BodyTweaks({
    this.torsoWidth = 0,
    this.torsoLength = 0,
    this.hips = 0,
    this.armWidth = 0,
    this.armLength = 0,
    this.hands = 0,
    this.legWidth = 0,
    this.feet = 0,
    this.neckLength = 0,
    this.neckWidth = 0,
  });
  final double torsoWidth, torsoLength, hips, armWidth, armLength;
  final double hands, legWidth, feet, neckLength, neckWidth;

  /// How far a slider may go either way.
  static const min = -1.0, max = 1.0;

  /// The sliders' ids, in the order to show them (head to feet).
  static const ids = [
    'neckLength',
    'neckWidth',
    'torsoWidth',
    'torsoLength',
    'hips',
    'armWidth',
    'armLength',
    'hands',
    'legWidth',
    'feet',
  ];

  /// A name to show for the slider [id].
  static const labels = {
    'neckLength': 'Neck length',
    'neckWidth': 'Neck width',
    'torsoWidth': 'Torso width',
    'torsoLength': 'Torso length',
    'hips': 'Hips',
    'armWidth': 'Arm thickness',
    'armLength': 'Arm length',
    'hands': 'Hand size',
    'legWidth': 'Leg thickness',
    'feet': 'Foot size',
  };

  bool get isIdentity => values.values.every((v) => v == 0);

  /// Every slider by id.
  Map<String, double> get values => {
    'neckLength': neckLength,
    'neckWidth': neckWidth,
    'torsoWidth': torsoWidth,
    'torsoLength': torsoLength,
    'hips': hips,
    'armWidth': armWidth,
    'armLength': armLength,
    'hands': hands,
    'legWidth': legWidth,
    'feet': feet,
  };

  double operator [](String id) => values[id] ?? 0;

  /// These with the slider [id] at [value] (kept within the limits).
  BodyTweaks withValue(String id, double value) =>
      BodyTweaks.fromJson({...values, if (values.containsKey(id)) id: value});

  /// Only what was moved is saved.
  Map<String, Object?> toJson() => {
    for (final e in values.entries)
      if (e.value != 0) e.key: e.value,
  };

  factory BodyTweaks.fromJson(Object? j) {
    double v(String k) {
      final x = j is Map ? (j[k] as num?)?.toDouble() ?? 0.0 : 0.0;
      return x.isNaN ? 0 : x.clamp(min, max);
    }

    return BodyTweaks(
      torsoWidth: v('torsoWidth'),
      torsoLength: v('torsoLength'),
      hips: v('hips'),
      armWidth: v('armWidth'),
      armLength: v('armLength'),
      hands: v('hands'),
      legWidth: v('legWidth'),
      feet: v('feet'),
      neckLength: v('neckLength'),
      neckWidth: v('neckWidth'),
    );
  }
}

/// The face and head: the eye shape (an [EyePart] id) and where the eyes
/// sit, brows, mouth, nose, and the head's own shape. Make-up so far:
/// [lashes] and the [ColorChannel.blush] colour.
class FaceDesign {
  const FaceDesign({
    this.eyes = 'tall',
    this.eyeY = 0.4,
    this.eyeGap = 0.2,
    this.eyeW = 0.2,
    this.eyeH = 0.22,
    this.browTilt = 0,
    this.browThick = 1,
    this.mouthY = 0.17,
    this.nose = 1,
    this.noseW = 1,
    this.noseY,
    this.freckles = false,
    this.lashes = true,
    this.lashStyle,
    this.lashColor,
    this.ears = false,
    this.earSize = 1,
    this.width = 1,
    this.jaw = 1,
    this.chin = 1,
    this.under = 'none',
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
  });

  /// What is drawn under the eyes, and how their highlights are drawn
  /// (ids of [underEyeStyles] and [highlightStyles]; null: the eye
  /// style's own highlights).
  final String under;
  final String? highlight;

  /// How the nose and brows are drawn (ids of [noseStyles] and
  /// [browStyles]; null: the eye family's own).
  final String? noseStyle, browStyle;

  /// The mouth's shape and the lips' make-up (ids of [mouthStyles] and
  /// [lipStyles]; null: plain), and the lips' colour (null: a rose).
  final String? mouthStyle, lips;

  /// What the piercing of a mouth, nose or brow style that has one is
  /// made of, and its colour (null: surgical steel).
  final Jewel? mouthJewel, noseJewel, browJewel;
  final int? lipColor;

  /// The cheeks' blush at rest (an id of [blushStyles]; null: soft
  /// ovals), the brows' colour (null: from the hair), and the extras
  /// (ids of [faceMarks]) with the colour of the painted ones (null: the
  /// accent).
  final String? blushStyle;
  final int? browColor, markColor;

  /// Hair on the face (an id of [beardStyles]; null: none).
  final String? beard;

  /// The beard's own colour (one of [beardColors], or any; null: the
  /// hair's).
  final int? beardColor;
  final List<String> marks;

  final String eyes;
  final double eyeY, eyeGap, eyeW, eyeH, browTilt, browThick, mouthY;
  final double nose, noseW, earSize, width, jaw, chin;
  final double? noseY;
  final bool freckles, lashes, ears;

  /// The lashes' style (an id of [lashStyles]; null: the eye shape's own;
  /// either drawn only if [lashes]) and their colour (null: the line colour, as the
  /// brows have their own).
  final String? lashStyle;
  final int? lashColor;

  /// Where the parts are placed, beyond the measures above (all at rest
  /// by default; [placementRanges] has what each may be). [eyeTilt]
  /// turns the eyes (above 0 their outer corners go up; 1 is about 20
  /// degrees). [browY] lifts the brows and [browGap] moves them apart
  /// (head heights), [browSize] scales their length. [mouthSize] scales
  /// the mouth.
  final double eyeTilt, browY, browGap, browSize, mouthSize;

  /// The least and most each placement number may be (by JSON key);
  /// [FaceDesign.fromJson] keeps to them.
  static const placementRanges = <String, (double, double)>{
    'eyeTilt': (-1, 1),
    'browY': (-0.04, 0.06),
    'browGap': (-0.03, 0.04),
    'browSize': (0.7, 1.4),
    'mouthSize': (0.6, 1.5),
  };

  /// This face with every placement number back at rest.
  FaceDesign get unplaced => FaceDesign.fromJson({
    for (final e in toJson().entries)
      if (!placementRanges.containsKey(e.key)) e.key: e.value,
  });

  factory FaceDesign.of(FacetHead h) => FaceDesign(
    eyes: h.eyePart ?? h.eyes.name,
    under: h.underEye,
    highlight: h.highlight,
    noseStyle: h.noseStyle,
    browStyle: h.browStyle,
    mouthStyle: h.mouthStyle,
    mouthJewel: h.mouthJewel,
    noseJewel: h.noseJewel,
    browJewel: h.browJewel,
    lips: h.lips,
    lipColor: h.lipColor,
    blushStyle: h.blushStyle,
    beard: h.beard,
    beardColor: h.beardColor,
    browColor: h.browColor,
    marks: h.marks,
    markColor: h.markColor,
    eyeTilt: h.eyeTilt,
    browY: h.browY,
    browGap: h.browGap,
    browSize: h.browSize,
    mouthSize: h.mouthSize,
    eyeY: h.eyeY,
    eyeGap: h.eyeGap,
    eyeW: h.eyeW,
    eyeH: h.eyeH,
    browTilt: h.browTilt,
    browThick: h.browThick,
    mouthY: h.mouthY,
    nose: h.nose,
    noseW: h.noseW,
    noseY: h.noseY == h.eyeY - h.eyeH * 0.72 ? null : h.noseY,
    freckles: h.freckles,
    lashes: h.lashes,
    lashStyle: h.lashStyle,
    lashColor: h.lashColor,
    ears: h.ears,
    earSize: h.earSize,
    width: h.width,
    jaw: h.jaw,
    chin: h.chin,
  );

  Map<String, Object?> toJson() => {
    'eyes': eyes,
    'eyeY': eyeY,
    'eyeGap': eyeGap,
    'eyeW': eyeW,
    'eyeH': eyeH,
    'browTilt': browTilt,
    'browThick': browThick,
    'mouthY': mouthY,
    'nose': nose,
    'noseW': noseW,
    if (noseY != null) 'noseY': noseY,
    'freckles': freckles,
    'lashes': lashes,
    if (lashStyle != null) 'lashStyle': lashStyle,
    if (lashColor != null) 'lashColor': lashColor,
    'ears': ears,
    'earSize': earSize,
    'width': width,
    'jaw': jaw,
    'chin': chin,
    if (under != 'none') 'under': under,
    if (highlight != null) 'highlight': highlight,
    if (noseStyle != null) 'noseStyle': noseStyle,
    if (browStyle != null) 'browStyle': browStyle,
    if (mouthStyle != null) 'mouthStyle': mouthStyle,
    if (mouthJewel != null) 'mouthJewel': mouthJewel!.toJson(),
    if (noseJewel != null) 'noseJewel': noseJewel!.toJson(),
    if (browJewel != null) 'browJewel': browJewel!.toJson(),
    if (lips != null) 'lips': lips,
    if (lipColor != null) 'lipColor': lipColor,
    if (blushStyle != null) 'blushStyle': blushStyle,
    if (beard != null) 'beard': beard,
    if (beardColor != null) 'beardColor': beardColor,
    if (browColor != null) 'browColor': browColor,
    if (marks.isNotEmpty) 'marks': marks,
    if (markColor != null) 'markColor': markColor,
    if (eyeTilt != 0) 'eyeTilt': eyeTilt,
    if (browY != 0) 'browY': browY,
    if (browGap != 0) 'browGap': browGap,
    if (browSize != 1) 'browSize': browSize,
    if (mouthSize != 1) 'mouthSize': mouthSize,
  };

  factory FaceDesign.fromJson(Object? j) {
    const d = FaceDesign();
    if (j is! Map) return d;
    double v(String k, double or) => (j[k] as num?)?.toDouble() ?? or;
    double placed(String k, double or) {
      final (lo, hi) = placementRanges[k]!;
      return v(k, or).clamp(lo, hi).toDouble();
    }

    bool b(String k, bool or) => j[k] is bool ? j[k] as bool : or;
    return FaceDesign(
      eyes: j['eyes'] is String ? j['eyes'] as String : d.eyes,
      eyeY: v('eyeY', d.eyeY),
      eyeGap: v('eyeGap', d.eyeGap),
      eyeW: v('eyeW', d.eyeW),
      eyeH: v('eyeH', d.eyeH),
      browTilt: v('browTilt', d.browTilt),
      browThick: v('browThick', d.browThick),
      mouthY: v('mouthY', d.mouthY),
      nose: v('nose', d.nose),
      noseW: v('noseW', d.noseW),
      noseY: (j['noseY'] as num?)?.toDouble(),
      freckles: b('freckles', d.freckles),
      lashes: b('lashes', d.lashes),
      lashStyle: lashStyleId(j['lashStyle']),
      lashColor: j['lashColor'] is int ? j['lashColor'] as int : null,
      ears: b('ears', d.ears),
      earSize: v('earSize', d.earSize),
      width: v('width', d.width),
      jaw: v('jaw', d.jaw),
      chin: v('chin', d.chin),
      under: j['under'] is String ? j['under'] as String : d.under,
      highlight: j['highlight'] is String ? j['highlight'] as String : null,
      noseStyle: j['noseStyle'] is String ? j['noseStyle'] as String : null,
      browStyle: j['browStyle'] is String ? j['browStyle'] as String : null,
      mouthStyle: j['mouthStyle'] is String ? j['mouthStyle'] as String : null,
      mouthJewel: Jewel.fromJson(j['mouthJewel']),
      noseJewel: Jewel.fromJson(j['noseJewel']),
      browJewel: Jewel.fromJson(j['browJewel']),
      lips: j['lips'] is String ? j['lips'] as String : null,
      lipColor: j['lipColor'] is int ? j['lipColor'] as int : null,
      blushStyle: j['blushStyle'] is String ? j['blushStyle'] as String : null,
      beard: j['beard'] is String ? j['beard'] as String : null,
      beardColor: j['beardColor'] is int ? j['beardColor'] as int : null,
      browColor: j['browColor'] is int ? j['browColor'] as int : null,
      marks: [
        if (j['marks'] is List)
          for (final m in j['marks'] as List)
            if (m is String) m,
      ],
      markColor: j['markColor'] is int ? j['markColor'] as int : null,
      eyeTilt: placed('eyeTilt', d.eyeTilt),
      browY: placed('browY', d.browY),
      browGap: placed('browGap', d.browGap),
      browSize: placed('browSize', d.browSize),
      mouthSize: placed('mouthSize', d.mouthSize),
    );
  }
}

/// A character as a creator makes one: a body type with its sliders, a
/// face, and a part in every slot, by id (see [FacetParts]), with the
/// colours they are painted from. Plain data: saved as JSON (kind
/// `character`, version 2, model `facet`), checked by [validate], turned
/// into the model's measures by [toSpec].
class CharacterDesign {
  const CharacterDesign({
    this.name = 'Character',
    this.body = 'slim',
    this.proportions = const Proportions(),
    this.tweaks = const BodyTweaks(),
    this.face = const FaceDesign(),
    this.hair = 'bob',
    this.top = 'cropJacket',
    this.bottom = 'shortsAndSlouchSocks',
    this.shoes = 'platform',
    this.socks = 'plain',
    this.accessories = const {},
    this.colors = const {},
    this.print,
    this.backPrint,
    this.allOver,
    this.treatment,
    this.sleevePrint,
    this.backName,
    this.number,
    this.outer,
    this.outerOpen = true,
    this.finishes = const {},
    this.clear = const {},
    this.necklaces = const [],
    this.art = const {},
    this.rightHand,
    this.leftArm,
  });

  static const kind = 'character';

  /// 1 was the lofted characters (`CharacterSpec`); this is 2.
  static const version = 2;
  static const model = 'facet';

  final String name;

  /// Ids of registered parts.
  final String body, hair, top, bottom, shoes, socks;
  final Proportions proportions;

  /// The body's shape, part by part (all 0: the body type's own).
  final BodyTweaks tweaks;
  final FaceDesign face;

  /// What is worn in the accessory slots ([PartSlot.accessories]), by id.
  final Map<PartSlot, String> accessories;

  /// Colours by [ColorChannel] (ARGB). Shades left out are worked out from
  /// their base colour.
  final Map<String, int> colors;

  /// The chest print (a `ChestPrint` id) on tops that take one.
  final String? print;

  /// The print on the back (a `PrintArt` id) of tops that take one.
  final String? backPrint;

  /// The print repeated all over the top, sleeves too (a tile's id: see
  /// `allOverIds`), on tops that take one.
  final String? allOver;

  /// What has been done to the top's cloth (a `Treatment`: distressed,
  /// tie-dye), on tops that take one.
  final String? treatment;

  /// The print down the outside of long sleeves (a print of kind
  /// `sleeve`), on tops that take one. The two arms share one picture,
  /// mirrored: it reads the right way round on the wearer's left sleeve.
  final String? sleevePrint;

  /// The name and number across a jersey's back (the back print
  /// `name_number`): the character's own name, and the number the chest
  /// print ends in, if not given.
  final String? backName, number;

  /// Outerwear over the [top]: a top part that can be an outer layer
  /// ([TopPart.isOuter]), by id. Worn open ([outerOpen]) the top shows
  /// under it; zipped up it covers the top.
  final String? outer;
  final bool outerOpen;

  /// The finish chosen for the cloth in a slot, by the slot's name
  /// ('top', 'outer', 'bottom', 'shoes', 'head', 'neck'). A slot left out
  /// takes its part's own ([FacetPart.defaultFinish]).
  final Map<String, FabricFinish> finishes;

  /// What is see-through, by accessory slot ([clearSlots]): glasses'
  /// lenses, or the jewellery worn there, made of a [ClearTint] (its id).
  final Map<String, String> clear;

  /// The slots that take a see-through material.
  static const clearSlots = ['face', 'ears', 'neck', 'wrists', 'hands'];

  /// The see-through material at [slot], if it has one.
  ClearTint? clearAt(String slot) => clearTint(clear[slot]);

  /// This design with [slot] made of [tint] (null: as made).
  CharacterDesign withClear(String slot, ClearTint? tint) => copyWith(
    clear: {
      for (final e in clear.entries)
        if (e.key != slot) e.key: e.value,
      if (tint != null) slot: tint.id,
    },
  );

  /// Its own necklaces, layered in this order (up to [Necklace.most]).
  /// They take the neck slot (as the part `neck_necklaces`).
  final List<Necklace> necklaces;

  /// The owner's own paintings, by where they go: [ownChestArt] (worn
  /// while [print] is [ownPrint]) and [ownBackArt] (while [backPrint]
  /// is). Kept in the design: a character file carries its paintings.
  final Map<String, PaintedArt> art;

  /// What the character carries (optional; old files have neither): a
  /// sword in the right hand (the figure is built with that fist closed)
  /// and a shield on the left fore arm. See weapons.dart.
  final WeaponDesign? rightHand, leftArm;

  /// This design with [w] carried where its type goes (null with
  /// [carry]: that place emptied).
  CharacterDesign withWeapon(WeaponCarry carry, WeaponDesign? w) => _with(
    rightHand: carry == WeaponCarry.rightHand ? w : rightHand,
    leftArm: carry == WeaponCarry.leftForearm ? w : leftArm,
  );

  /// What is carried at [carry].
  WeaponDesign? weaponAt(WeaponCarry carry) =>
      carry == WeaponCarry.rightHand ? rightHand : leftArm;

  CharacterDesign _with({
    required WeaponDesign? rightHand,
    required WeaponDesign? leftArm,
  }) => CharacterDesign(
    name: name,
    body: body,
    proportions: proportions,
    tweaks: tweaks,
    face: face,
    hair: hair,
    top: top,
    bottom: bottom,
    shoes: shoes,
    socks: socks,
    accessories: accessories,
    colors: colors,
    print: print,
    backPrint: backPrint,
    allOver: allOver,
    treatment: treatment,
    sleevePrint: sleevePrint,
    backName: backName,
    number: number,
    outer: outer,
    outerOpen: outerOpen,
    finishes: finishes,
    clear: clear,
    necklaces: necklaces,
    art: art,
    rightHand: rightHand,
    leftArm: leftArm,
  );

  /// This design with every slot's cloth finished as [f].
  CharacterDesign withFinish(FabricFinish f) =>
      copyWith(finishes: {for (final slot in FabricFinish.slots) slot: f});

  /// The part worn in the finish slot [slot], if any.
  FacetPart? _partIn(String slot) => switch (slot) {
    'top' => FacetParts.top(top),
    'outer' => FacetParts.top(outer),
    'bottom' => FacetParts.bottom(bottom),
    'shoes' => FacetParts.shoes(shoes),
    'head' => FacetParts.find(PartSlot.head, accessories[PartSlot.head]),
    'neck' => FacetParts.find(PartSlot.neck, accessories[PartSlot.neck]),
    _ => null,
  };

  /// The finish [slot] ends up with: the one chosen, or its part's own.
  FabricFinish finishIn(String slot) =>
      finishes[slot] ?? _partIn(slot)?.defaultFinish ?? FabricFinish.painted;

  /// This design without its outerwear.
  CharacterDesign get withoutOuter => CharacterDesign(
    name: name,
    body: body,
    proportions: proportions,
    tweaks: tweaks,
    face: face,
    hair: hair,
    top: top,
    bottom: bottom,
    shoes: shoes,
    socks: socks,
    accessories: accessories,
    colors: colors,
    print: print,
    backPrint: backPrint,
    allOver: allOver,
    treatment: treatment,
    sleevePrint: sleevePrint,
    backName: backName,
    number: number,
    finishes: finishes,
    clear: clear,
    necklaces: necklaces,
    art: art,
    rightHand: rightHand,
    leftArm: leftArm,
  );

  CharacterDesign copyWith({
    String? name,
    String? body,
    Proportions? proportions,
    BodyTweaks? tweaks,
    FaceDesign? face,
    String? hair,
    String? top,
    String? bottom,
    String? shoes,
    String? socks,
    Map<PartSlot, String>? accessories,
    Map<String, int>? colors,
    String? print,
    String? backPrint,
    String? allOver,
    String? treatment,
    String? sleevePrint,
    String? backName,
    String? number,
    String? outer,
    bool? outerOpen,
    Map<String, FabricFinish>? finishes,
    Map<String, String>? clear,
    List<Necklace>? necklaces,
    Map<String, PaintedArt>? art,
  }) => CharacterDesign(
    art: art ?? this.art,
    necklaces: necklaces ?? this.necklaces,
    name: name ?? this.name,
    body: body ?? this.body,
    proportions: proportions ?? this.proportions,
    tweaks: tweaks ?? this.tweaks,
    face: face ?? this.face,
    hair: hair ?? this.hair,
    top: top ?? this.top,
    bottom: bottom ?? this.bottom,
    shoes: shoes ?? this.shoes,
    socks: socks ?? this.socks,
    accessories: accessories ?? this.accessories,
    colors: colors ?? this.colors,
    print: print ?? this.print,
    backPrint: backPrint ?? this.backPrint,
    allOver: allOver ?? this.allOver,
    treatment: treatment ?? this.treatment,
    sleevePrint: sleevePrint ?? this.sleevePrint,
    backName: backName ?? this.backName,
    number: number ?? this.number,
    outer: outer ?? this.outer,
    outerOpen: outerOpen ?? this.outerOpen,
    finishes: finishes ?? this.finishes,
    clear: clear ?? this.clear,
    rightHand: rightHand,
    leftArm: leftArm,
  );

  /// This design in a part's [Colorway] (its colours over this one's).
  CharacterDesign withColorway(Colorway c) =>
      copyWith(colors: {...colors, ...c.colors});

  /// The design that gives [spec] back: its parts by their ids ([body] is
  /// the body type it was measured on).
  factory CharacterDesign.of(FacetSpec spec, {required String body}) {
    final c = spec.palette;
    return CharacterDesign(
      name: spec.name,
      body: body,
      face: FaceDesign.of(spec.head),
      hair: spec.hairPart ?? spec.hair.name,
      top: spec.topPart ?? spec.top.name,
      bottom: spec.legPart ?? spec.legs.name,
      shoes: spec.shoePart ?? spec.shoes.name,
      colors: {
        ColorChannel.skin: c.skin,
        ColorChannel.skinShade: c.skinShade,
        ColorChannel.hair: c.hair,
        ColorChannel.hairShade: c.hairShade,
        ColorChannel.hairLight: c.hairLight,
        ColorChannel.eye: c.eye,
        ColorChannel.top: c.top,
        ColorChannel.topShade: c.topShade,
        ColorChannel.accent: c.accent,
        ColorChannel.accentShade: c.accentShade,
        ColorChannel.under: c.under,
        ColorChannel.bottom: c.bottom,
        ColorChannel.bottomShade: c.bottomShade,
        ColorChannel.shoe: c.shoe,
        ColorChannel.shoeShade: c.shoeShade,
        ColorChannel.sole: c.sole,
        ColorChannel.blush: c.blush,
        ColorChannel.line: c.line,
        ColorChannel.sock: c.sock,
        ColorChannel.sockShade: c.sockShade,
      },
    );
  }

  Map<String, Object?> toJson() => {
    'kind': kind,
    'version': version,
    'model': model,
    'name': name,
    'body': body,
    'proportions': proportions.toJson(),
    if (!tweaks.isIdentity) 'tweaks': tweaks.toJson(),
    'face': face.toJson(),
    'hair': hair,
    'top': top,
    'bottom': bottom,
    'shoes': shoes,
    'socks': socks,
    'accessories': {for (final e in accessories.entries) e.key.name: e.value},
    'colors': colors,
    if (print != null) 'print': print,
    if (backPrint != null) 'backPrint': backPrint,
    if (allOver != null) 'allOver': allOver,
    if (treatment != null) 'treatment': treatment,
    if (sleevePrint != null) 'sleevePrint': sleevePrint,
    if (backName != null) 'backName': backName,
    if (number != null) 'number': number,
    if (outer != null) 'outer': outer,
    if (outer != null) 'outerOpen': outerOpen,
    if (finishes.isNotEmpty)
      'finishes': {for (final e in finishes.entries) e.key: e.value.name},
    if (clear.isNotEmpty) 'clear': {...clear},
    if (necklaces.isNotEmpty)
      'necklaces': [for (final n in necklaces) n.toJson()],
    if (art.isNotEmpty)
      'art': {for (final e in art.entries) e.key: e.value.toJson()},
    if (rightHand != null || leftArm != null)
      'weapons': {
        if (rightHand != null) 'right': rightHand!.toJson(),
        if (leftArm != null) 'left': leftArm!.toJson(),
      },
  };

  /// Reads [toJson]'s map (of this version, or a later one: what it does
  /// not know is left out). Missing things take their defaults. Throws a
  /// [FormatException] for something that is not one of these characters
  /// (a version 1 file is a lofted character: `CharacterSpec` reads it).
  factory CharacterDesign.fromJson(Object? j) {
    if (j is! Map || j['kind'] != kind) {
      throw const FormatException('Not a character');
    }
    final v = (j['version'] as num?)?.toInt() ?? 1;
    if (v < 2 || j['model'] != model) {
      throw FormatException(
        'A version $v character is not a base-set (facet) character',
      );
    }
    const d = CharacterDesign();
    String id(String k, String or) => j[k] is String ? j[k] as String : or;
    final acc = <PartSlot, String>{};
    if (j['accessories'] case final Map m) {
      for (final slot in PartSlot.values) {
        if (m[slot.name] case final String s) acc[slot] = s;
      }
    }
    final colors = <String, int>{};
    if (j['colors'] case final Map m) {
      for (final e in m.entries) {
        if (e.key is String && e.value is num) {
          colors[e.key as String] = (e.value as num).toInt();
        }
      }
    }
    return CharacterDesign(
      name: id('name', d.name),
      body: id('body', d.body),
      proportions: Proportions.fromJson(j['proportions']),
      tweaks: BodyTweaks.fromJson(j['tweaks']),
      face: FaceDesign.fromJson(j['face']),
      hair: id('hair', d.hair),
      top: id('top', d.top),
      bottom: id('bottom', d.bottom),
      shoes: id('shoes', d.shoes),
      socks: id('socks', d.socks),
      accessories: acc,
      colors: colors,
      print: j['print'] is String ? j['print'] as String : null,
      backPrint: j['backPrint'] is String ? j['backPrint'] as String : null,
      allOver: j['allOver'] is String ? j['allOver'] as String : null,
      treatment: j['treatment'] is String ? j['treatment'] as String : null,
      sleevePrint: j['sleevePrint'] is String
          ? j['sleevePrint'] as String
          : null,
      backName: j['backName'] is String ? j['backName'] as String : null,
      number: j['number'] is String ? j['number'] as String : null,
      outer: j['outer'] is String ? j['outer'] as String : null,
      outerOpen: j['outerOpen'] is bool ? j['outerOpen'] as bool : true,
      finishes: {
        if (j['finishes'] case final Map m)
          for (final e in m.entries)
            if (e.key is String && FabricFinish.named(e.value) != null)
              e.key as String: FabricFinish.named(e.value)!,
      },
      clear: {
        if (j['clear'] case final Map m)
          for (final e in m.entries)
            if (clearSlots.contains(e.key) && clearTint(e.value) != null)
              e.key as String: e.value as String,
      },
      necklaces: [
        if (j['necklaces'] case final List l)
          for (final n in l) Necklace.fromJson(n),
      ],
      art: {
        if (j['art'] case final Map m)
          for (final e in m.entries)
            if (e.key case final String k) k: ?PaintedArt.fromJson(e.value),
      },
      rightHand: _carried(j['weapons'], 'right', WeaponCarry.rightHand),
      leftArm: _carried(j['weapons'], 'left', WeaponCarry.leftForearm),
    );
  }

  /// The weapon at [key] of a file's weapons, if it is one carried there.
  static WeaponDesign? _carried(Object? j, String key, WeaponCarry carry) {
    if (j is! Map) return null;
    final w = WeaponDesign.fromJson(j[key]);
    return w?.carry == carry ? w : null;
  }

  /// What is wrong with this design, in words (empty: it can be built):
  /// parts that are not registered or do not fit the body, sliders out
  /// of range, colours missing, more triangles than the budget.
  List<String> validate() {
    final out = <String>[];
    final b = FacetParts.body(body);
    if (b == null) out.add('No body type "$body"');
    void part(PartSlot slot, String id, FacetPart? p) {
      if (p == null) {
        out.add('No ${slot.name} part "$id"');
      } else if (b != null && !p.fitsBody(body)) {
        out.add('${p.label} does not fit the body type "$body"');
      }
    }

    final topPart = FacetParts.top(top),
        bottomPart = FacetParts.bottom(bottom),
        shoePart = FacetParts.shoes(shoes);
    part(PartSlot.eyes, face.eyes, FacetParts.eyes(face.eyes));
    part(PartSlot.hair, hair, FacetParts.hair(hair));
    part(PartSlot.top, top, topPart);
    part(PartSlot.bottom, bottom, bottomPart);
    part(PartSlot.shoes, shoes, shoePart);
    part(PartSlot.socks, socks, FacetParts.find(PartSlot.socks, socks));
    final outerPart = FacetParts.top(outer);
    if (outer != null) {
      if (outerPart == null) {
        out.add('No outerwear "$outer"');
      } else if (!outerPart.isOuter) {
        out.add('${outerPart.label} cannot be worn over a top');
      } else if (!outerPart.fitsBody(body)) {
        out.add('${outerPart.label} does not fit the body type "$body"');
      } else if (outerOpen && topPart != null && topPart.fit == null) {
        out.add('${topPart.label} cannot be worn under a jacket');
      }
    }
    if (topPart != null && b != null && topPart.fitsBody(body)) {
      if (!topPart.hasShape(body)) {
        out.add('${topPart.label} has no "$body" shape');
      }
    }
    if (bottomPart != null && b != null && bottomPart.fitsBody(body)) {
      if (!bottomPart.hasShape(body)) {
        out.add('${bottomPart.label} has no "$body" shape');
      }
    }
    if (shoePart != null && b != null && shoePart.fitsBody(body)) {
      if (!shoePart.hasShape(body)) {
        out.add('${shoePart.label} has no "$body" shape');
      }
    }
    for (final e in accessories.entries) {
      if (!PartSlot.accessories.contains(e.key)) {
        out.add('${e.key.name} is not an accessory slot');
      } else {
        part(e.key, e.value, FacetParts.find(e.key, e.value));
      }
    }
    out.addAll(validateNecklaces(necklaces));
    for (final (w, carry) in [
      (rightHand, WeaponCarry.rightHand),
      (leftArm, WeaponCarry.leftForearm),
    ]) {
      if (w == null) continue;
      if (w.carry == null) {
        out.add('No weapon "${w.type}"');
      } else if (w.carry != carry) {
        out.add('${w.label} is not carried there');
      }
    }
    final atNeck = accessories[PartSlot.neck];
    if (necklaces.isNotEmpty && atNeck != null && atNeck != necklacesPartId) {
      out.add('Its own necklaces and "$atNeck" are both for the neck');
    }
    for (final e in clear.entries) {
      if (!clearSlots.contains(e.key) || clearTint(e.value) == null) {
        out.add('No see-through "${e.value}" for "${e.key}"');
      }
    }
    for (final slot in finishes.keys) {
      if (!FabricFinish.slots.contains(slot)) {
        out.add('No finish for "$slot" (finishes go on ${FabricFinish.slots})');
      }
    }
    for (final e in tweaks.values.entries) {
      if (!(e.value >= BodyTweaks.min && e.value <= BodyTweaks.max)) {
        out.add(
          'Body slider ${e.key} is ${e.value} (from ${BodyTweaks.min} to '
          '${BodyTweaks.max})',
        );
      }
    }
    for (final e in proportions._values.entries) {
      if (!(e.value >= Proportions.min && e.value <= Proportions.max)) {
        out.add(
          'Proportion ${e.key} is ${e.value} (from ${Proportions.min} to '
          '${Proportions.max})',
        );
      }
    }
    for (final (name, v, lo, hi) in [
      ('eyeY', face.eyeY, 0.3, 0.5),
      ('eyeGap', face.eyeGap, 0.15, 0.26),
      ('eyeW', face.eyeW, 0.12, 0.26),
      ('eyeH', face.eyeH, 0.12, 0.28),
      ('mouthY', face.mouthY, 0.1, 0.24),
      ('nose', face.nose, 0.4, 1.6),
      ('noseW', face.noseW, 0.5, 2.0),
      ('browThick', face.browThick, 0.5, 2.0),
      ('browTilt', face.browTilt, -1.0, 1.0),
      ('width', face.width, 0.85, 1.15),
      ('jaw', face.jaw, 0.8, 1.3),
      ('chin', face.chin, 0.6, 2.2),
      ('earSize', face.earSize, 0.6, 1.5),
    ]) {
      if (!(v >= lo && v <= hi)) out.add('Face $name is $v (from $lo to $hi)');
    }
    if (underEyeStyle(face.under) == null) {
      out.add('No under-eye style "${face.under}"');
    }
    if (face.highlight != null && highlightStyle(face.highlight) == null) {
      out.add('No highlight style "${face.highlight}"');
    }
    if (face.noseStyle != null && noseStyle(face.noseStyle) == null) {
      out.add('No nose style "${face.noseStyle}"');
    }
    if (face.browStyle != null && browStyle(face.browStyle) == null) {
      out.add('No brow style "${face.browStyle}"');
    }
    if (face.mouthStyle != null && mouthStyle(face.mouthStyle) == null) {
      out.add('No mouth style "${face.mouthStyle}"');
    }
    if (face.lips != null && lipStyle(face.lips) == null) {
      out.add('No lip style "${face.lips}"');
    }
    if (face.blushStyle != null && blushStyle(face.blushStyle) == null) {
      out.add('No blush style "${face.blushStyle}"');
    }
    if (face.beard != null && beardStyle(face.beard) == null) {
      out.add('No facial hair "${face.beard}"');
    }
    for (final m in face.marks) {
      if (faceMark(m) == null) out.add('No face mark "$m"');
    }
    if (face.marks.length > maxFaceMarks) {
      out.add('${face.marks.length} face marks (at most $maxFaceMarks)');
    }
    if (face.marks.toSet().length != face.marks.length) {
      out.add('A face mark is listed twice');
    }
    for (final ch in _needed) {
      if (!colors.containsKey(ch)) out.add('No colour for $ch');
    }
    for (final e in colors.entries) {
      final scoped = ColorScope.split(e.key);
      if (scoped != null) {
        if (!ColorScope.all.contains(scoped.$1) ||
            !ColorChannel.all.contains(scoped.$2)) {
          out.add('No colour channel "${e.key}"');
        }
        if (e.value != 0 && e.value >> 24 != 0xFF) {
          out.add('Colour ${e.key} is not opaque');
        }
        if (e.value == 0 && _needed.contains(scoped.$2)) {
          out.add('No colour for ${e.key}');
        }
        continue;
      }
      if (!ColorChannel.all.contains(e.key)) {
        out.add('No colour channel "${e.key}"');
      }
      if (e.value >> 24 != 0xFF) out.add('Colour ${e.key} is not opaque');
    }
    if (out.isEmpty) {
      final spec = toSpec();
      final n = FacetParts.triangleCount(spec);
      if (n < FacetBudget.min || n > FacetBudget.full) {
        out.add(
          '$n triangles (the budget is ${FacetBudget.min} to '
          '${FacetBudget.full})',
        );
      }
      final spent = FacetParts.spent(spec);
      for (final a in FacetParts.accessoriesOf(spec)) {
        final most = a.budget;
        if (most != null && (spent[a.slot] ?? 0) > most) {
          out.add('${a.label}: ${spent[a.slot]} triangles (its budget: $most)');
        }
      }
      for (final p in [
        FacetParts.hair(hair)!,
        topPart!,
        bottomPart!,
        shoePart!,
      ]) {
        var most = p.budget;
        if (p == topPart && outerPart != null) {
          // Open: the top and the jacket's shell; zipped: the jacket.
          most = outerOpen ? (most ?? 0) + FacetBudget.shell : outerPart.budget;
        }
        if (p == topPart && most != null && printPanels(spec)) {
          if (frontArtOf(spec) != null) most += FacetBudget.print;
          if (backArtOf(spec) != null) most += FacetBudget.backPrint;
        }
        if (most != null && spent[p.slot]! > most) {
          out.add('${p.label}: ${spent[p.slot]} triangles (its budget: $most)');
        }
      }
    }
    return out;
  }

  /// Base colours a design must give (their shades can be worked out).
  static const _needed = [
    ColorChannel.skin,
    ColorChannel.hair,
    ColorChannel.eye,
    ColorChannel.top,
    ColorChannel.accent,
    ColorChannel.under,
    ColorChannel.bottom,
    ColorChannel.shoe,
    ColorChannel.sole,
  ];

  /// The colours [scope]'s parts are painted in: the design's, with the
  /// ones changed on that slot's page in their place (see [ColorScope]).
  Map<String, int> colorsIn(String scope) {
    final out = <String, int>{
      for (final e in colors.entries)
        if (ColorScope.split(e.key) == null) e.key: e.value,
    };
    for (final e in colors.entries) {
      final k = ColorScope.split(e.key);
      if (k == null || k.$1 != scope) continue;
      if (e.value == 0) {
        out.remove(k.$2);
      } else {
        out[k.$2] = e.value;
      }
    }
    return out;
  }

  /// Whether [scope] has colours of its own.
  bool hasScope(String scope) =>
      colors.keys.any((k) => k.startsWith('$scope:'));

  FacetPalette _palette([Map<String, int>? own]) {
    final colors = own ?? this.colors;
    const d = FacetPalette(
      skin: 0,
      skinShade: 0,
      hair: 0,
      hairShade: 0,
      hairLight: 0,
      eye: 0,
      top: 0,
      topShade: 0,
      accent: 0,
      accentShade: 0,
      under: 0,
      bottom: 0,
      bottomShade: 0,
      shoe: 0,
      shoeShade: 0,
      sole: 0,
    );
    int c(String ch) => colors[ch]!;
    // A shade leans toward a cool dark; a light toward white.
    int shade(String ch, String base, [double k = 0.3]) =>
        colors[ch] ?? mixColor(shadeColor(c(base), 0.78), 0xFF40285A, k * 0.5);
    // (Skin that is not of the natural range blushes its own way.)
    final odd = unnaturalSkinColors(c(ColorChannel.skin));
    return FacetPalette(
      skin: c(ColorChannel.skin),
      skinShade: shade(ColorChannel.skinShade, ColorChannel.skin, 0.2),
      hair: c(ColorChannel.hair),
      hairShade: shade(ColorChannel.hairShade, ColorChannel.hair, 0.5),
      hairLight:
          colors[ColorChannel.hairLight] ??
          mixColor(c(ColorChannel.hair), 0xFFFFFFFF, 0.5),
      eye: c(ColorChannel.eye),
      top: c(ColorChannel.top),
      topShade: shade(ColorChannel.topShade, ColorChannel.top),
      accent: c(ColorChannel.accent),
      accentShade: shade(ColorChannel.accentShade, ColorChannel.accent),
      under: c(ColorChannel.under),
      bottom: c(ColorChannel.bottom),
      bottomShade: shade(ColorChannel.bottomShade, ColorChannel.bottom),
      shoe: c(ColorChannel.shoe),
      shoeShade: shade(ColorChannel.shoeShade, ColorChannel.shoe),
      sole: c(ColorChannel.sole),
      blush: colors[ColorChannel.blush] ?? odd?.$1 ?? d.blush,
      lip: odd?.$2,
      line: colors[ColorChannel.line] ?? d.line,
      sock: colors[ColorChannel.sock] ?? d.sock,
      sockShade: colors[ColorChannel.sockShade] ?? d.sockShade,
      outer: colors[ColorChannel.outer] ?? d.outer,
      outerShade: colors.containsKey(ColorChannel.outer)
          ? shade(ColorChannel.outerShade, ColorChannel.outer)
          : colors[ColorChannel.outerShade] ?? d.outerShade,
      hat: colors[ColorChannel.hat] ?? d.hat,
      hatShade: colors.containsKey(ColorChannel.hat)
          ? shade(ColorChannel.hatShade, ColorChannel.hat)
          : colors[ColorChannel.hatShade] ?? d.hatShade,
      metal: colors[ColorChannel.metal] ?? d.metal,
      metalShade: colors.containsKey(ColorChannel.metal)
          ? shade(ColorChannel.metalShade, ColorChannel.metal, 0.1)
          : colors[ColorChannel.metalShade] ?? d.metalShade,
      hatAccentColor: colors[ColorChannel.hatAccent],
      hatAccentShadeColor: colors.containsKey(ColorChannel.hatAccent)
          ? shade(ColorChannel.hatAccentShade, ColorChannel.hatAccent)
          : null,
      hatTrimColor: colors[ColorChannel.hatTrim],
      hairRoots: colors[ColorChannel.hairRoots],
      jewelColor: colors[ColorChannel.jewel],
      jewel2Color: colors[ColorChannel.jewel2],
      jewel3Color: colors[ColorChannel.jewel3],
      gear: {
        for (final ch in [
          ...ColorChannel.gear,
          ...ColorChannel.shoeTrim,
          ...ColorChannel.bottomGear,
        ])
          if (colors.containsKey(ch)) ch: colors[ch]!,
      },
      trim: colors[ColorChannel.trim] ?? d.trim,
      trimShade: colors.containsKey(ColorChannel.trim)
          ? shade(ColorChannel.trimShade, ColorChannel.trim)
          : colors[ColorChannel.trimShade] ?? d.trimShade,
    );
  }

  /// The measures the model is built from. Call only on a design that
  /// [validate]s (it throws a [StateError] for a part that is missing).
  FacetSpec toSpec() {
    T need<T>(T? p, String what) =>
        p ?? (throw StateError('No $what in "$name"'));
    final bodyPart = need(FacetParts.body(body), 'body "$body"');
    final b = bodyPart.base;
    final eyes = need(FacetParts.eyes(face.eyes), 'eyes "${face.eyes}"');
    final hairP = need(FacetParts.hair(hair), 'hair "$hair"');
    final outerP = outer == null
        ? null
        : need(FacetParts.top(outer), 'outerwear "$outer"');
    // Zipped up, a jacket is all there is to see of the top.
    final topP = outerP != null && !outerOpen
        ? outerP
        : need(FacetParts.top(top), 'top "$top"');
    final topId = topP.id;
    final bottomP = need(FacetParts.bottom(bottom), 'bottom "$bottom"');
    final shoeP = need(FacetParts.shoes(shoes), 'shoes "$shoes"');
    final sockP = FacetParts.find(PartSlot.socks, socks);
    // A measured shape if the part has one for this body; if not, cut
    // from the body's form (the seat under the hem from the bottom).
    final form = bodyPart.form;
    var topFit = topP.shapes[body];
    if (topFit == null) {
      final cut = need(topP.fit, '$topId for "$body"')(form);
      final hem = cut.torso.first;
      topFit = (
        torso: [
          ...seatRings(
            form,
            hem.y + 0.005,
            hem,
            within: 0.92,
            ease: bottomP.seatEase,
          ),
          ...cut.torso,
        ],
        arm: cut.arm,
      );
    }
    // Open, the jacket's body is a shell over the top, clear of it; its
    // sleeves are the arms.
    var shell = const <TorsoRing>[];
    double? topHemY;
    var ownTop = const <TorsoRing>[];
    if (outerP != null && outerOpen) {
      final cut = need(outerP.fit, '$outer for "$body"')(form);
      ownTop = topFit.torso;
      topHemY = foldedHemY(topFit.torso);
      final gap = 0.03 * form.unit;
      final inner = tuckCollar(
        underShell(topFit.torso, cut.torso),
        cut.torso,
        b.neckR,
        gap,
      );
      shell = clearShell(cut.torso, inner, gap);
      topFit = (torso: inner, arm: cut.arm);
    }
    final leg =
        bottomP.shapes[body] ?? need(bottomP.fit, '$bottom for "$body"')(form);
    final shoe =
        shoeP.shapes[body] ?? need(shoeP.fit, '$shoes for "$body"')(form);
    final spec = FacetSpec(
      name: name,
      height: b.height,
      head: FacetHead(
        height: b.head.height,
        width: face.width,
        jaw: face.jaw,
        chin: face.chin,
        eyes: eyes.style,
        eyeY: face.eyeY,
        eyeGap: face.eyeGap,
        eyeW: face.eyeW,
        eyeH: face.eyeH,
        browTilt: face.browTilt,
        browThick: face.browThick,
        mouthY: face.mouthY,
        freckles: face.freckles,
        lashes: face.lashes,
        lashStyle: face.lashStyle,
        lashColor: face.lashColor,
        ears: face.ears,
        earSize: face.earSize,
        sidePaint: hairP.sidePaint,
        nose: face.nose,
        noseW: face.noseW,
        noseY: face.noseY,
        eyePart: eyes.paint == null ? null : eyes.id,
        underEye: face.under,
        highlight: face.highlight,
        noseStyle: face.noseStyle,
        browStyle: face.browStyle,
        mouthStyle: face.mouthStyle,
        mouthJewel: face.mouthJewel,
        noseJewel: face.noseJewel,
        browJewel: face.browJewel,
        lips: face.lips,
        lipColor: face.lipColor,
        blushStyle: face.blushStyle,
        beard: face.beard,
        beardColor: face.beardColor,
        browColor: face.browColor,
        marks: face.marks,
        markColor: face.markColor,
        eyeTilt: face.eyeTilt,
        browY: face.browY,
        browGap: face.browGap,
        browSize: face.browSize,
        mouthSize: face.mouthSize,
      ),
      palette: _palette(),
      scopes: {
        for (final scope in ColorScope.all)
          if (hasScope(scope)) scope: _palette(colorsIn(scope)),
      },
      // A part that is one of the built-in styles is worn as that style;
      // any other by its id (its own build and paint).
      hair: hairP.style ?? HairStyle.bob,
      hairPart: hairP.style == null ? hairP.id : null,
      top: topP.style,
      topPart: topP.paintTorso == null && topP.paintArm == null ? null : topId,
      legs: bottomP.style,
      legPart: bottomP.paintLeg == null ? null : bottom,
      shoes: shoeP.style,
      shoePart: shoeP.paintShoe == null && shoeP.build == null ? null : shoes,
      print: print,
      backPrint: backPrint ?? topP.prints?.defaultBack,
      allOver: allOver,
      treatment: treatment,
      sleevePrint: sleevePrint,
      backName: backName,
      number: number,
      art: art,
      sockPart: sockP is SockPart && sockP.build != null ? socks : null,
      finishes: {
        for (final slot in FabricFinish.slots)
          if (finishIn(slot) != FabricFinish.painted) slot: finishIn(slot).name,
      },
      clear: clear,
      outerPart: shell.isEmpty ? null : outer,
      topHemY: shell.isEmpty ? null : topHemY,
      topRings: shell.isEmpty ? const [] : ownTop,
      outer: shell,
      accessories: {
        for (final e in accessories.entries) e.key.name: e.value,
        if (necklaces.isNotEmpty) PartSlot.neck.name: necklacesPartId,
      },
      necklaces: necklaces,
      neckY: b.neckY,
      neckR: b.neckR,
      shoulderY: b.shoulderY,
      shoulderX: b.shoulderX,
      chestY: b.chestY,
      spineY: b.spineY,
      hipsY: b.hipsY,
      legTopY: b.legTopY,
      legX: b.legX,
      kneeY: b.kneeY,
      ankleY: b.ankleY,
      upperArm: b.upperArm,
      foreArm: b.foreArm,
      handLen: b.handLen,
      handW: b.handW,
      torso: topFit.torso,
      arm: topFit.arm,
      leg: leg,
      footLen: shoe.len,
      footW: shoe.width,
      soleH: shoe.sole,
      shoeH: shoe.height,
      headZ: b.headZ,
      stance: b.stance,
    );
    return proportions.isIdentity && tweaks.isIdentity
        ? spec
        : _proportioned(spec, proportions, tweaks);
  }

  /// How often each body comes up at random, against 1 for the others:
  /// the kid a fifth as often (the owner mostly makes adults; the kid
  /// stays a choice).
  static const randomBodyWeights = {'kid': 0.2};

  static BodyPart _pickBody(math.Random r) {
    final bodies = [
      for (final b in FacetParts.inSlot(PartSlot.body)) b as BodyPart,
    ];
    double w(BodyPart b) => randomBodyWeights[b.id] ?? 1;
    var x = r.nextDouble() * bodies.fold(0.0, (t, b) => t + w(b));
    for (final b in bodies) {
      x -= w(b);
      if (x < 0) return b;
    }
    return bodies.last;
  }

  /// A character put together at random from parts that fit each other
  /// (the same every time for the same [seed]); it always [validate]s.
  factory CharacterDesign.random(int seed) {
    final r = math.Random(seed);
    T pick<T>(List<T> l) => l[r.nextInt(l.length)];
    double around(double v, double by) =>
        v * (1 + (r.nextDouble() * 2 - 1) * by);
    final body = _pickBody(r);
    String part(PartSlot slot) => pick(FacetParts.fitting(slot, body.id)).id;
    final hair = FacetParts.hair(part(PartSlot.hair))!;
    final f = FaceDesign.of(body.base.head);
    int hsv(double h, double s, double v) {
      final c = v * s, x = c * (1 - ((h / 60) % 2 - 1).abs()), m = v - c;
      final (r1, g1, b1) = switch ((h ~/ 60) % 6) {
        0 => (c, x, 0.0),
        1 => (x, c, 0.0),
        2 => (0.0, c, x),
        3 => (0.0, x, c),
        4 => (x, 0.0, c),
        _ => (c, 0.0, x),
      };
      int ch(double q) => ((q + m) * 255).round().clamp(0, 255);
      return 0xFF000000 | (ch(r1) << 16) | (ch(g1) << 8) | ch(b1);
    }

    int bright() => hsv(r.nextDouble() * 360, 0.6 + r.nextDouble() * 0.3, 0.9);
    int deep() => hsv(r.nextDouble() * 360, 0.3 + r.nextDouble() * 0.3, 0.42);
    final skins = [
      for (final t in skinTones)
        if (t.human) t.color,
    ];
    // (A zombie, an alien, a monster: about one in fifteen, by dice of
    // their own.)
    final sr = math.Random(seed * 104729 + 7);
    final odd = sr.nextInt(15) == 0
        ? [
            for (final t in skinTones)
              if (!t.human) t.color,
          ][sr.nextInt(8)]
        : null;
    final skin = pick(skins);
    const pale = [0xFFF6EEDC, 0xFFF0EEE6, 0xFFF4F2EC, 0xFFE8ECF4];
    // (The face's small parts have dice of their own: what a seed gave
    // before there were any stays as it was.)
    final fr = math.Random(seed * 7919 + 13);
    final quietMarks = [
      for (final m in faceMarks)
        if (m.id != 'shadow') m,
    ];
    String? maybe(List<FaceFeature> l, int outOf) =>
        fr.nextInt(outOf) == 0 ? l[fr.nextInt(l.length)].id : null;
    return CharacterDesign(
      name: 'Random $seed',
      body: body.id,
      proportions: Proportions(
        height: around(1, 0.05),
        head: around(1, 0.05),
        legs: around(1, 0.06),
        shoulders: around(1, 0.05),
        build: around(1, 0.06),
      ),
      face: FaceDesign(
        eyes: part(PartSlot.eyes),
        under: maybe(underEyeStyles, 2) ?? 'none',
        highlight: maybe(highlightStyles, 3),
        noseStyle: maybe(plainNoseStyles, 2),
        browStyle: maybe(plainBrowStyles, 2),
        mouthStyle: maybe(plainMouthStyles, 3),
        lips: maybe(lipStyles, 4),
        blushStyle: maybe(blushStyles, 3),
        // (Eye shadow is the loudest of them: it comes up rarely.)
        marks: [
          for (final m in [
            maybe(quietMarks, 3),
            maybe(quietMarks, 5),
            if (fr.nextInt(12) == 0) 'shadow',
          ].nonNulls.toSet())
            m,
        ],
        eyeY: f.eyeY,
        eyeGap: f.eyeGap,
        eyeW: around(f.eyeW, 0.05),
        eyeH: around(f.eyeH, 0.05),
        browTilt: f.browTilt,
        browThick: around(f.browThick, 0.15),
        mouthY: f.mouthY,
        nose: around(f.nose, 0.1),
        noseW: f.noseW,
        freckles: r.nextInt(4) == 0,
        lashes: r.nextBool(),
        ears: hair.sidePaint,
        earSize: f.earSize,
        width: f.width,
        jaw: f.jaw,
        chin: f.chin,
      ),
      hair: hair.id,
      top: part(PartSlot.top),
      bottom: part(PartSlot.bottom),
      shoes: part(PartSlot.shoes),
      socks: part(PartSlot.socks),
      colors: {
        ColorChannel.skin: odd ?? skin,
        ColorChannel.hair: r.nextBool() ? bright() : deep(),
        ColorChannel.eye: bright(),
        ColorChannel.top: r.nextBool() ? pick(pale) : bright(),
        ColorChannel.accent: bright(),
        ColorChannel.under: r.nextBool() ? pick(pale) : deep(),
        ColorChannel.bottom: deep(),
        ColorChannel.shoe: r.nextBool() ? pick(pale) : bright(),
        ColorChannel.sole: r.nextBool() ? pick(pale) : bright(),
      },
    );
  }
}

/// [s] with the sliders [p] and the part by part shape [t] applied.
FacetSpec _proportioned(FacetSpec s, Proportions p, BodyTweaks t) {
  final k = p.height, w = p.build * p.height;
  // Longer legs lift everything above them.
  final legLen = (s.legTopY - s.ankleY) * k;
  final lift = legLen * (p.legs - 1);
  double y0(double v) =>
      v * k +
      (v >= s.legTopY
          ? lift
          : (v > s.ankleY
                ? (v - s.ankleY) / (s.legTopY - s.ankleY) * lift
                : 0));
  // A longer torso stretches the hips-to-neck span and carries what is
  // above the neck up with it.
  final torsoLen = 1 + 0.10 * t.torsoLength;
  final seatY = y0(s.legTopY), neckY0 = y0(s.neckY);
  double y(double v) {
    final at = y0(v);
    if (v <= s.legTopY || torsoLen == 1) return at;
    return seatY +
        (math.min(at, neckY0) - seatY) * torsoLen +
        math.max(0.0, at - neckY0);
  }

  final headH = s.head.height * k * p.head;
  // The neck's length moves the head alone (less down than up: the chin
  // has to clear the collar).
  final chin =
      y(s.chinY) +
      s.head.height * k * t.neckLength * (t.neckLength > 0 ? 0.13 : 0.08);
  // Across the torso: the chest's share of a ring (0 at the hips, 1 from
  // the chest up) and how much of it is collar (1 at the neck).
  final neckW = 1 + 0.22 * t.neckWidth;
  TorsoRing ring(TorsoRing r) {
    final u = ((r.y - s.hipsY) / (s.chestY - s.hipsY)).clamp(0.0, 1.0);
    final c = 1 - ((s.neckY - r.y) / (s.neckY - s.chestY) * 2).clamp(0.0, 1.0);
    final chest = u * (1 - c), hip = 1 - u;
    final wide =
        1 + 0.14 * t.torsoWidth * chest + 0.14 * t.hips * hip + (neckW - 1) * c;
    final deep =
        1 + 0.10 * t.torsoWidth * chest + 0.08 * t.hips * hip + (neckW - 1) * c;
    return TorsoRing(
      y(r.y),
      r.w * w * (r.y >= s.chestY ? p.shoulders : 1) * wide,
      r.front * w * deep,
      r.back * w * deep,
      square: r.square,
      z: r.z * k,
      v: r.v,
    );
  }

  final armW = w * (1 + 0.22 * t.armWidth);
  final armLen = k * (1 + 0.12 * t.armLength);
  final hand = 1 + 0.22 * t.hands, foot = 1 + 0.18 * t.feet;
  // Along the leg (0 hip, 1 knee, 2 ankle): its thickness eases off to
  // the ankle, the hips fill only the top of the thigh.
  double legW(double at) =>
      w *
      (1 + 0.20 * t.legWidth * (1 - 0.3 * at.clamp(0.0, 2.0))) *
      (1 + 0.10 * t.hips * (1 - at).clamp(0.0, 1.0));
  final h = s.head;
  return FacetSpec(
    name: s.name,
    height: chin + headH,
    head: FacetHead(
      height: headH,
      width: h.width,
      jaw: h.jaw,
      chin: h.chin,
      eyes: h.eyes,
      eyeY: h.eyeY,
      eyeGap: h.eyeGap,
      eyeW: h.eyeW,
      eyeH: h.eyeH,
      browTilt: h.browTilt,
      browThick: h.browThick,
      mouthY: h.mouthY,
      freckles: h.freckles,
      lashes: h.lashes,
      lashStyle: h.lashStyle,
      lashColor: h.lashColor,
      ears: h.ears,
      earSize: h.earSize,
      sidePaint: h.sidePaint,
      nose: h.nose,
      noseW: h.noseW,
      noseY: h.noseY,
      eyePart: h.eyePart,
      underEye: h.underEye,
      highlight: h.highlight,
      noseStyle: h.noseStyle,
      browStyle: h.browStyle,
      mouthStyle: h.mouthStyle,
      mouthJewel: h.mouthJewel,
      noseJewel: h.noseJewel,
      browJewel: h.browJewel,
      lips: h.lips,
      lipColor: h.lipColor,
      blushStyle: h.blushStyle,
      beard: h.beard,
      beardColor: h.beardColor,
      browColor: h.browColor,
      marks: h.marks,
      markColor: h.markColor,
      eyeTilt: h.eyeTilt,
      browY: h.browY,
      browGap: h.browGap,
      browSize: h.browSize,
      mouthSize: h.mouthSize,
    ),
    palette: s.palette,
    hair: s.hair,
    top: s.top,
    legs: s.legs,
    shoes: s.shoes,
    hairPart: s.hairPart,
    topPart: s.topPart,
    legPart: s.legPart,
    shoePart: s.shoePart,
    print: s.print,
    backPrint: s.backPrint,
    allOver: s.allOver,
    treatment: s.treatment,
    sleevePrint: s.sleevePrint,
    backName: s.backName,
    number: s.number,
    art: s.art,
    accessories: s.accessories,
    sockPart: s.sockPart,
    finishes: s.finishes,
    clear: s.clear,
    // (Everything the spec carries goes through: the slots' own colours
    // and the necklaces were once left behind here, so a character
    // with its proportions changed lost them.)
    scopes: s.scopes,
    necklaces: s.necklaces,
    outerPart: s.outerPart,
    topHemY: s.topHemY == null ? null : y(s.topHemY!),
    topRings: [for (final r in s.topRings) ring(r)],
    outer: [for (final r in s.outer) ring(r)],
    neckY: y(s.neckY),
    neckR: s.neckR * w * neckW,
    shoulderY: y(s.shoulderY),
    shoulderX: s.shoulderX * k * p.shoulders * (1 + 0.14 * t.torsoWidth),
    chestY: y(s.chestY),
    spineY: y(s.spineY),
    hipsY: y(s.hipsY),
    legTopY: y(s.legTopY),
    legX: s.legX * w * (1 + 0.12 * t.hips),
    kneeY: y(s.kneeY),
    ankleY: y(s.ankleY),
    upperArm: s.upperArm * armLen,
    foreArm: s.foreArm * armLen,
    handLen: s.handLen * k * hand,
    handW: s.handW * w * hand,
    torso: [for (final r in s.torso) ring(r)],
    arm: [
      for (final r in s.arm)
        LimbRing(
          r.t,
          r.rx * armW,
          rz: r.rz * armW,
          v: r.v,
          z: r.z * k,
          x: r.x * k,
        ),
    ],
    leg: [
      for (final r in s.leg)
        LimbRing(
          r.t,
          r.rx * legW(r.t),
          rz: r.rz * legW(r.t),
          v: r.v,
          z: r.z * k,
          x: r.x * k,
        ),
    ],
    footLen: s.footLen * k * foot,
    footW: s.footW * w * foot,
    soleH: s.soleH * k,
    shoeH: s.shoeH * k,
    headZ: s.headZ * k,
    stance: s.stance * k,
  );
}

/// The base set as designs (what a creator starts from): they give the
/// preset characters back exactly.
final junoDesign = CharacterDesign.of(_base('slim'), body: 'slim');
final keiDesign = CharacterDesign.of(_base('lean'), body: 'lean');
final boDesign = CharacterDesign.of(_base('kid'), body: 'kid');
List<CharacterDesign> get facetBaseDesigns => [junoDesign, keiDesign, boDesign];

FacetSpec _base(String body) => FacetParts.body(body)!.base;
