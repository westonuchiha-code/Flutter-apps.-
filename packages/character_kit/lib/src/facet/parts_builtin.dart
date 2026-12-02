import 'hair.dart';
import 'paint.dart';
import 'parts.dart';
import 'presets.dart';
import 'spec.dart';

TopFit _top(FacetSpec s) => (torso: s.torso, arm: s.arm);

ShoeFit _shoe(FacetSpec s) =>
    (len: s.footLen, width: s.footW, sole: s.soleH, height: s.shoeH);

/// The parts the base set is made of. Each was measured on one body type
/// and fits that one; hair and eyes fit every head. To add a part: define
/// it (in a file of its own) and put it in this list.
final List<FacetPart> builtinParts = [
  // Body types.
  BodyPart(id: 'slim', label: 'Slim, long legs', base: juno),
  BodyPart(id: 'lean', label: 'Tall and lean', base: kei),
  BodyPart(id: 'kid', label: 'Chunky kid', base: bo),
  // Eyes.
  const EyePart(id: 'tall', label: 'Tall, bright', style: EyeStyle.tall),
  const EyePart(id: 'sharp', label: 'Sharp', style: EyeStyle.sharp),
  const EyePart(id: 'round', label: 'Round', style: EyeStyle.round),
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
];
