import 'face_parts.dart';
import 'hair_paint.dart';
import 'fit.dart';
import 'hair.dart';
import 'paint.dart';
import 'parts.dart';
import 'presets.dart';
import 'spec.dart';
import 'wardrobe/wardrobe.dart';

TopFit _top(FacetSpec s) => (torso: s.torso, arm: s.arm);

ShoeFit _shoe(FacetSpec s) =>
    (len: s.footLen, width: s.footW, sole: s.soleH, height: s.shoeH);

/// The parts the base set is made of. Each was measured on one body type
/// and fits that one; hair and eyes fit every head. To add a part: define
/// it (in a file of its own) and put it in this list.
final List<FacetPart> builtinParts = [
  // Body types.
  BodyPart(id: 'slim', label: 'Slim, long legs', base: juno, form: slimForm),
  BodyPart(id: 'lean', label: 'Tall and lean', base: kei, form: leanForm),
  BodyPart(id: 'kid', label: 'Chunky kid', base: bo, form: kidForm),
  // Eyes.
  const EyePart(id: 'tall', label: 'Tall, bright', style: EyeStyle.tall),
  const EyePart(id: 'sharp', label: 'Sharp', style: EyeStyle.sharp),
  const EyePart(id: 'round', label: 'Round', style: EyeStyle.round),
  ...faceEyeParts,
  // Hair.
  const HairPart(
    id: 'bob',
    label: 'Bob',
    style: HairStyle.bob,
    build: buildBobHair,
    hairline: 0.78,
    fringeShadow: 0.615,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'spikes',
    label: 'Swept spikes',
    style: HairStyle.spikes,
    build: buildSpikesHair,
    hairline: 0.82,
    fringeShadow: 0.66,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'bucketHat',
    label: 'Tufts under a bucket hat',
    style: HairStyle.bucketHat,
    build: buildHatHair,
    hairline: 0.78,
    fringeShadow: 0.6,
    sideHair: 0.4,
    paintExtra: paintBucketHat,
    channels: [ColorChannel.hair, ColorChannel.accent],
  ),
  // The hair library.
  const HairPart(
    id: 'mane80s',
    label: 'Big teased mane',
    build: buildManeHair,
    hairline: 0.8,
    fringeShadow: 0.62,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'bluntBob',
    label: 'Blunt bob, heavy fringe',
    build: buildBluntBobHair,
    hairline: 0.8,
    fringeShadow: 0.56,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'himeCut',
    label: 'Long hime cut',
    build: buildHimeHair,
    hairline: 0.8,
    fringeShadow: 0.56,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'heroSpikes',
    label: 'Spiky hero cut',
    build: buildHeroHair,
    hairline: 0.82,
    fringeShadow: 0.64,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'wavyMane',
    label: 'Long wavy mane',
    build: buildWavyHair,
    hairline: 0.8,
    fringeShadow: 0.6,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'tomboyCrop',
    label: 'Tomboy crop',
    build: buildCropHair,
    hairline: 0.82,
    fringeShadow: 0.7,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'mullet',
    label: 'Mullet',
    build: buildMulletHair,
    hairline: 0.82,
    fringeShadow: 0.64,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'highPonytail',
    label: 'High ponytail',
    build: buildPonytailHair,
    hairline: 0.8,
    fringeShadow: 0.66,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'pompadour',
    label: 'Pompadour',
    build: buildPompadourHair,
    hairline: 0.84,
    fringeShadow: 0.76,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'afro',
    label: 'Round afro',
    build: buildAfroHair,
    paintHair: paintCurlHair,
    hairline: 0.8,
    fringeShadow: 0.68,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'buzzCut',
    label: 'Buzz cut',
    build: buildBuzzHair,
    paintHair: paintStubbleHair,
    // (Nothing of it on the face's own picture: the stubble is the cap.)
    hairline: 1.1,
    fringeShadow: 1.1,
    sideHair: 0.46,
    sideCut: 'fade',
  ),
  const HairPart(
    id: 'slickedBack',
    label: 'Slicked back',
    build: buildSlickHair,
    hairline: 0.86,
    fringeShadow: 0.82,
    sideHair: 0.46,
  ),
  const HairPart(
    id: 'locsLong',
    label: 'Long locs',
    build: buildLongLocsHair,
    paintHair: paintLocHair,
    hairline: 0.8,
    fringeShadow: 0.74,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'locsShort',
    label: 'Short locs',
    build: buildShortLocsHair,
    paintHair: paintLocHair,
    hairline: 0.8,
    fringeShadow: 0.66,
    sideHair: 0.26,
    sidePaint: false,
  ),
  const HairPart(
    id: 'locsGoddess',
    label: 'Goddess locs, curly ends',
    build: buildGoddessLocsHair,
    paintHair: paintGoddessLocHair,
    hairline: 0.8,
    fringeShadow: 0.76,
    sideHair: 0.1,
    sidePaint: false,
  ),
  const HairPart(
    id: 'locsHighTop',
    label: 'Loc high-top on a fade',
    build: buildLocTopHair,
    paintHair: paintLocHair,
    hairline: 0.83,
    fringeShadow: 0.74,
    sideHair: 0.46,
    sideCut: 'fade',
  ),
  // Tops.
  TopPart(
    id: 'cropJacket',
    label: 'Cropped track jacket',
    style: TopStyle.cropJacket,
    shapes: {'slim': _top(juno)},
    fits: const {'slim'},
    channels: const [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  ),
  TopPart(
    id: 'layeredTee',
    label: 'Tee over long sleeves',
    style: TopStyle.layeredTee,
    shapes: {'lean': _top(kei)},
    fits: const {'lean'},
    channels: const [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  ),
  TopPart(
    id: 'pufferVest',
    label: 'Puffer vest',
    style: TopStyle.pufferVest,
    shapes: {'kid': _top(bo)},
    fits: const {'kid'},
    channels: const [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  ),
  // Bottoms.
  BottomPart(
    id: 'shortsAndSlouchSocks',
    label: 'Shorts and slouch socks',
    style: LegStyle.shortsAndSlouchSocks,
    shapes: {'slim': juno.leg},
    fits: const {'slim'},
    channels: const [
      ColorChannel.bottom,
      ColorChannel.sock,
      ColorChannel.accent,
    ],
  ),
  BottomPart(
    id: 'baggyPants',
    label: 'Baggy cargo trousers',
    style: LegStyle.baggyPants,
    shapes: {'lean': kei.leg},
    fits: const {'lean'},
    channels: const [ColorChannel.bottom],
  ),
  BottomPart(
    id: 'longShorts',
    label: 'Long shorts',
    style: LegStyle.longShorts,
    shapes: {'kid': bo.leg},
    fits: const {'kid'},
    channels: const [
      ColorChannel.bottom,
      ColorChannel.accent,
      ColorChannel.sock,
    ],
  ),
  // Shoes.
  ShoePart(
    id: 'platform',
    label: 'Platform trainers',
    style: ShoeStyle.platform,
    shapes: {'slim': _shoe(juno)},
    fits: const {'slim'},
    channels: const [ColorChannel.shoe, ColorChannel.sole, ColorChannel.accent],
  ),
  ShoePart(
    id: 'skate',
    label: 'Skate shoes',
    style: ShoeStyle.skate,
    shapes: {'lean': _shoe(kei)},
    fits: const {'lean'},
    channels: const [ColorChannel.shoe, ColorChannel.sole],
  ),
  ShoePart(
    id: 'highTop',
    label: 'High-tops',
    style: ShoeStyle.highTop,
    shapes: {'kid': _shoe(bo)},
    fits: const {'kid'},
    channels: const [ColorChannel.shoe, ColorChannel.sole, ColorChannel.top],
  ),
  const SockPart(id: 'plain', label: 'As the bottom wears them'),
  ...wardrobeParts,
];

/// The base set's bodies without their clothes (measured where their
/// skin shows, judged where it does not).
const slimForm = BodyForm(
  base: juno,
  hips: (w: 0.112, front: 0.082, back: 0.09),
  waist: (w: 0.081, front: 0.062, back: 0.062),
  chest: (w: 0.108, front: 0.088, back: 0.08),
  shoulders: (w: 0.112, front: 0.07, back: 0.07),
  upperArmR: 0.04,
  elbowR: 0.034,
  foreArmR: 0.035,
  wristR: 0.028,
  thighR: 0.075,
  kneeR: 0.046,
  calfR: 0.051,
  ankleR: 0.036,
);
const leanForm = BodyForm(
  base: kei,
  hips: (w: 0.128, front: 0.095, back: 0.1),
  waist: (w: 0.122, front: 0.092, back: 0.092),
  chest: (w: 0.158, front: 0.108, back: 0.104),
  shoulders: (w: 0.165, front: 0.09, back: 0.095),
  upperArmR: 0.048,
  elbowR: 0.042,
  foreArmR: 0.043,
  wristR: 0.036,
  thighR: 0.082,
  kneeR: 0.06,
  calfR: 0.062,
  ankleR: 0.044,
);
const kidForm = BodyForm(
  base: bo,
  hips: (w: 0.145, front: 0.118, back: 0.118),
  waist: (w: 0.15, front: 0.125, back: 0.12),
  chest: (w: 0.158, front: 0.13, back: 0.122),
  shoulders: (w: 0.15, front: 0.11, back: 0.11),
  upperArmR: 0.05,
  elbowR: 0.046,
  foreArmR: 0.046,
  wristR: 0.04,
  thighR: 0.085,
  kneeR: 0.062,
  calfR: 0.056,
  ankleR: 0.04,
);
