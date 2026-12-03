import '../parts.dart';
import 'outfits.dart';

/// Owner Art: prints redrawn by us with the pen (pixel_kit, in
/// `tool/prints/lib/src/designs/tees_owner_art.dart`) after seven of the
/// owner's own pictures: whole pictures, crops and remixes, all-over
/// tiles and sleeve hits, each with one colourway near its original and
/// the rest new. A group of its own (ids `owner_*`), with looks that
/// wear them on tees, hoodies and jackets, a bucket hat
/// (`hat_bucket_x_eyes`) and a face mask (`mask_face_grin`).

/// Whether the print [id] is one of Owner Art.
bool isOwnerArtPrint(String? id) => id != null && id.startsWith('owner_');

const _black = 0xFF23232C, _white = 0xFFF4F2EA, _cream = 0xFFF1E6CF;

const _kicks = {ColorChannel.shoe: 0xFFF4F4F0, ColorChannel.sole: 0xFFE9E5DA};

Outfit _look(
  String id,
  String label,
  String top,
  int cloth, {
  String? print,
  String? back,
  String? allOver,
  String? sleeve,
  String? outer,
  int bottom = 0xFF7C9CC2,
  Map<String, int> colors = const {},
  Map<PartSlot, String> accessories = const {},
}) => Outfit(
  id: 'owner_art_$id',
  label: '$label (Owner Art)',
  top: top,
  bottom: outer == null ? 'jeans_baggy_wide' : 'pants_track_sidestripe',
  shoes: 'shoe_sneaker_white_chunky',
  print: print,
  backPrint: back,
  allOver: allOver,
  sleevePrint: sleeve,
  outer: outer,
  accessories: accessories,
  colors: {
    ColorChannel.top: cloth,
    ColorChannel.bottom: bottom,
    ..._kicks,
    ...colors,
  },
);

const _tee = 'tee_boxy_oversized', _long = 'tee_long_pocket';
const _hoodie = 'hoodie_two_tone', _pullover = 'hoodie_pullover_kangaroo';
const _track = 'jacket_track_stripe';
const _wind = 'jacket_windbreaker_colourblock';

/// Looks that wear Owner Art: tees, long sleeves, hoodies, jackets.
final List<Outfit> ownerArtOutfits = [
  // Tees: a picture each.
  _look(
    'tee_crown_head',
    'Crown head tee, black',
    _tee,
    _black,
    print: 'owner_crown_head',
  ),
  _look(
    'tee_crown_head_riso',
    'Crown head tee, cobalt on lemon',
    _tee,
    0xFFF6EC7A,
    print: 'owner_crown_head_riso',
    bottom: 0xFF2A2A34,
  ),
  _look(
    'tee_stitch_skull',
    'Stitched skull tee, black, twins on the back',
    _tee,
    _black,
    print: 'owner_stitch_skull',
    back: 'owner_stitch_skull_twins',
  ),
  _look(
    'tee_stitch_skull_dots',
    'Stitched skull in dots tee, white',
    _tee,
    _white,
    print: 'owner_stitch_skull_dots',
  ),
  _look(
    'tee_marble_face',
    'Marbled face tee, cream',
    _tee,
    _cream,
    print: 'owner_marble_face',
    back: 'owner_marble_stare',
  ),
  _look(
    'tee_marble_toxic',
    'Marbled face tee, toxic on violet',
    _tee,
    0xFF4A1EB0,
    print: 'owner_marble_face_toxic',
    bottom: 0xFF1E1E26,
  ),
  _look(
    'tee_cone_hat',
    'Cone hat tee, cream',
    _tee,
    _cream,
    print: 'owner_cone_hat',
  ),
  _look(
    'tee_cone_hat_pop',
    'Cone hat tee, party pop on hot pink',
    _tee,
    0xFFFF5AA8,
    print: 'owner_cone_hat_pop',
    bottom: 0xFF2440D0,
  ),
  _look(
    'tee_spray_frown',
    'Sprayed frown tee, white, X eyes on the back',
    _tee,
    _white,
    print: 'owner_spray_frown',
    back: 'owner_x_eyes_wide',
  ),
  _look(
    'tee_spring_head',
    'Spring head tee, white, its pet on the back',
    _tee,
    _white,
    print: 'owner_spring_head',
    back: 'owner_spring_head_pet',
  ),
  _look(
    'tee_x_eyes_ember',
    'X eyes tee, ember on black',
    _tee,
    _black,
    print: 'owner_x_eyes_ember',
  ),
  _look(
    'tee_bar_teeth_candy',
    'Barred grin tee, candy on mint',
    _tee,
    0xFFA8F0D0,
    print: 'owner_bar_teeth_candy',
    bottom: 0xFF3A2A8A,
  ),
  _look(
    'tee_scribble_neon',
    'Scribble cloud tee, neon on black',
    _tee,
    _black,
    print: 'owner_scribble_cloud_neon',
  ),
  _look(
    'tee_step_eyes_glitch',
    'Step eyes tee, bad signal on tangerine',
    _tee,
    0xFFFF9A3A,
    print: 'owner_step_eyes_glitch',
    bottom: 0xFF1E1E26,
  ),
  // All-overs.
  _look(
    'tee_confetti',
    'Confetti all-over tee, cream',
    _tee,
    _cream,
    allOver: 'owner_confetti',
  ),
  _look(
    'tee_confetti_rave',
    'Confetti all-over tee, rave on black',
    _tee,
    _black,
    allOver: 'owner_confetti_rave',
    bottom: 0xFFC8F03A,
  ),
  _look(
    'tee_splatter',
    'Paint splatter all-over tee, white',
    _tee,
    _white,
    allOver: 'owner_splatter',
  ),
  _look(
    'long_x_eyes',
    'X eyes all-over long sleeve, black',
    _long,
    _black,
    allOver: 'owner_x_eyes_tile',
    colors: {ColorChannel.accent: 0xFFFF3E9A},
  ),
  _look(
    'long_bar_teeth',
    'Barred teeth all-over long sleeve, bone',
    _long,
    0xFFEDE8D8,
    allOver: 'owner_bar_teeth_tile',
    colors: {ColorChannel.accent: 0xFFE0B43A, ColorChannel.under: _black},
  ),
  _look(
    'long_scribble',
    'Scribble loops long sleeve, cobalt',
    _long,
    0xFF2440D0,
    allOver: 'owner_scribble_tile',
    colors: {ColorChannel.accent: 0xFFF2E03A},
  ),
  // Hoodies: chest, back and sleeves.
  _look(
    'hoodie_skull_acid',
    'Stitched skull hoodie, black with acid lime hood and sleeves',
    _hoodie,
    0xFF1C1C22,
    print: 'owner_stitch_skull_acid',
    back: 'owner_stitch_skull_twins_acid',
    sleeve: 'owner_sleeve_drips_pink',
    colors: {ColorChannel.under: 0xFFC8F03A, ColorChannel.accent: 0xFFFF3E9A},
    accessories: {PartSlot.face: 'mask_face_grin'},
  ),
  _look(
    'hoodie_spring_teal',
    'Spring head hoodie, plum, ladybug sleeves',
    _pullover,
    0xFF4A1E6E,
    print: 'owner_spring_head_teal',
    back: 'owner_spring_head_pet_teal',
    sleeve: 'owner_sleeve_ladybug_teal',
    colors: {ColorChannel.accent: 0xFFF2E86A},
  ),
  _look(
    'hoodie_spray_gum',
    'Sprayed frown hoodie, cream with bubblegum hood and sleeves',
    _hoodie,
    _cream,
    print: 'owner_spray_frown_gum',
    back: 'owner_x_eyes_wide_duo',
    sleeve: 'owner_sleeve_tag',
    colors: {
      ColorChannel.under: 0xFFFF7AC0,
      ColorChannel.accent: 0xFF1C2FB0,
      ColorChannel.hat: 0xFFFF7AC0,
      ColorChannel.hatAccent: 0xFF1C2FB0,
    },
    accessories: {PartSlot.head: 'hat_bucket_x_eyes'},
  ),
  _look(
    'hoodie_marble_sherbet',
    'Marbled stare hoodie, tangerine',
    _pullover,
    0xFFFF8A2A,
    print: 'owner_marble_face_sherbet',
    back: 'owner_marble_stare_sherbet',
    sleeve: 'owner_sleeve_marks',
    colors: {ColorChannel.accent: 0xFF3A1448},
  ),
  // Jackets: a tee's picture under them, a mirrored one on their backs.
  _look(
    'track_skull_twins',
    'Black and gold track suit, skull twins on its back',
    _tee,
    _white,
    print: 'owner_stitch_skull',
    back: 'owner_stitch_skull_twins',
    outer: _track,
    bottom: 0xFF1C1C22,
    colors: {ColorChannel.outer: 0xFF1C1C22, ColorChannel.trim: 0xFFE0B43A},
  ),
  _look(
    'track_marble_stare',
    'Cream and cobalt track suit, the marbled stare on its back',
    _tee,
    0xFF1E3FC0,
    print: 'owner_marble_face',
    back: 'owner_marble_stare',
    outer: _track,
    bottom: 0xFFF1E6CF,
    colors: {ColorChannel.outer: 0xFFF1E6CF, ColorChannel.trim: 0xFF1FA79A},
  ),
  _look(
    'wind_x_eyes',
    'Yellow and black windbreaker, X eyes on its back',
    _tee,
    _black,
    print: 'owner_x_eyes',
    back: 'owner_x_eyes_wide',
    outer: _wind,
    bottom: 0xFF23232C,
    colors: {
      ColorChannel.outer: 0xFFF2DC3A,
      ColorChannel.trim: 0xFF23232C,
      ColorChannel.accent: 0xFFF4F2EA,
    },
  ),
  _look(
    'wind_confetti',
    'Mint and violet windbreaker over the confetti tee',
    _tee,
    _cream,
    allOver: 'owner_confetti',
    back: 'owner_marble_stare_sherbet',
    outer: _wind,
    bottom: 0xFF5A2AC8,
    colors: {
      ColorChannel.outer: 0xFFA8F0D0,
      ColorChannel.trim: 0xFF5A2AC8,
      ColorChannel.accent: 0xFFFF3E9A,
    },
  ),
];
