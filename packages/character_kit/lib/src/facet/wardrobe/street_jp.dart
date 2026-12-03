import '../parts.dart';
import 'outfits.dart';

/// Street JP: tee prints of our own (drawn with the pen in
/// `tool/prints/lib/src/designs/tees_street_jp.dart`) after ideas in the
/// owner's street photos from Japan: a sign gag (NO NAP) with a mascot
/// of ours, a marker doodle over a faded notice in made-up signs, a
/// sticker heap, a round tag sticker (YOMO), a one-eyed calico on a
/// wall, a sprayed oni with drips, a loud night poster (MOON SNAX).
/// Nothing in them is a real character, person, brand or word. A group
/// of its own (ids `street_*`); the strongest are also skateboard deck
/// graphics in ride_kit.

/// Whether the print [id] is one of Street JP.
bool isStreetJpPrint(String? id) => id != null && id.startsWith('street_');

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
}) => Outfit(
  id: 'street_jp_$id',
  label: '$label (Street JP)',
  top: top,
  bottom: outer == null ? 'jeans_baggy_wide' : 'pants_track_sidestripe',
  shoes: 'shoe_sneaker_white_chunky',
  print: print,
  backPrint: back,
  allOver: allOver,
  sleevePrint: sleeve,
  outer: outer,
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

/// Looks that wear Street JP: tees, long sleeves, hoodies, jackets.
final List<Outfit> streetJpOutfits = [
  // Tees: a picture each.
  _look(
    'tee_no_nap',
    'NO NAP tee, white',
    _tee,
    _white,
    print: 'street_no_nap',
  ),
  _look(
    'tee_no_nap_pop',
    'NO NAP tee, bubblegum on cobalt',
    _tee,
    0xFF2440D0,
    print: 'street_no_nap_pop',
    bottom: 0xFF23232C,
  ),
  _look(
    'tee_no_nap_night',
    'NO NAP tee, night shift on black',
    _tee,
    _black,
    print: 'street_no_nap_night',
    sleeve: 'street_sleeve_signs',
  ),
  _look(
    'tee_scrawl',
    'Scrawl tee, cream',
    _tee,
    _cream,
    print: 'street_scrawl',
  ),
  _look(
    'tee_scrawl_blue',
    'Scrawl tee, blueprint on tangerine',
    _tee,
    0xFFFF8A2A,
    print: 'street_scrawl_blue',
    bottom: 0xFF1E2A6E,
  ),
  _look(
    'tee_scrawl_lime',
    'Scrawl tee, lime on violet',
    _tee,
    0xFF5A2AC8,
    print: 'street_scrawl_lime',
    bottom: 0xFF1E1E26,
  ),
  _look(
    'tee_sticker_bomb',
    'Sticker bomb tee, black, a row on the back',
    _tee,
    _black,
    print: 'street_sticker_bomb',
    back: 'street_sticker_row',
  ),
  _look(
    'tee_sticker_candy',
    'Sticker bomb tee, candy on mint',
    _tee,
    0xFFA8F0D0,
    print: 'street_sticker_bomb_candy',
    back: 'street_sticker_row_candy',
    bottom: 0xFFFF7AC0,
  ),
  _look(
    'tee_tag_badge',
    'YOMO tag tee, white',
    _tee,
    _white,
    print: 'street_tag_badge',
  ),
  _look(
    'tee_tag_grape',
    'YOMO tag tee, grape on lemon',
    _tee,
    0xFFF6EC7A,
    print: 'street_tag_badge_grape',
    bottom: 0xFF3A1458,
  ),
  _look(
    'tee_tag_fire',
    'YOMO tag tee, fire on black',
    _tee,
    _black,
    print: 'street_tag_badge_fire',
    sleeve: 'street_sleeve_signs',
  ),
  _look(
    'tee_wall_cat',
    'Wall cat tee, white, the long wall on the back',
    _tee,
    _white,
    print: 'street_wall_cat',
    back: 'street_wall_cat_long',
  ),
  _look(
    'tee_wall_cat_dusk',
    'Wall cat tee, dusk on peach',
    _tee,
    0xFFFFC2A0,
    print: 'street_wall_cat_dusk',
    back: 'street_wall_cat_long_dusk',
    bottom: 0xFF2A1E6E,
  ),
  _look(
    'tee_wall_cat_mint',
    'Wall cat tee, mint on black',
    _tee,
    _black,
    print: 'street_wall_cat_mint',
  ),
  _look(
    'tee_oni',
    'Sprayed oni tee, black',
    _tee,
    _black,
    print: 'street_oni_spray',
  ),
  _look(
    'tee_oni_ember',
    'Sprayed oni tee, ember on white',
    _tee,
    _white,
    print: 'street_oni_spray_ember',
    bottom: 0xFF23232C,
  ),
  _look(
    'tee_oni_mint',
    'Sprayed oni tee, mint and violet on hot pink',
    _tee,
    0xFFFF5AA8,
    print: 'street_oni_spray_mint',
    bottom: 0xFF2A1E6E,
  ),
  _look(
    'tee_moon_snax',
    'MOON SNAX tee, white',
    _tee,
    _white,
    print: 'street_moon_snax',
  ),
  _look(
    'tee_moon_snax_pink',
    'MOON SNAX tee, sunset on black',
    _tee,
    _black,
    print: 'street_moon_snax_pink',
    sleeve: 'street_sleeve_signs_pink',
  ),
  _look(
    'tee_moon_snax_mono',
    'MOON SNAX tee, late show on teal',
    _tee,
    0xFF1FA79A,
    print: 'street_moon_snax_mono',
    bottom: 0xFF23232C,
  ),
  // All over.
  _look(
    'tee_sticker_tile',
    'Stickers all over tee, white',
    _tee,
    _white,
    allOver: 'street_sticker_tile',
    bottom: 0xFF23232C,
  ),
  _look(
    'long_sticker_tile',
    'Stickers all over long sleeve, candy on lilac',
    _long,
    0xFFC8B4FF,
    allOver: 'street_sticker_tile_candy',
    colors: {ColorChannel.accent: 0xFFFF3E9A},
  ),
  // Hoodies: chest, back and sleeves.
  _look(
    'hoodie_oni',
    'Sprayed oni hoodie, black with ember hood and sleeves',
    _hoodie,
    0xFF1C1C22,
    print: 'street_oni_spray_ember',
    sleeve: 'street_sleeve_signs',
    colors: {ColorChannel.under: 0xFFE0322E, ColorChannel.accent: 0xFFF4F2EA},
  ),
  _look(
    'hoodie_cat',
    'Wall cat hoodie, plum',
    _pullover,
    0xFF4A1E6E,
    print: 'street_wall_cat_dusk',
    back: 'street_wall_cat_long_dusk',
    colors: {ColorChannel.accent: 0xFFFFC2A0},
  ),
  _look(
    'hoodie_stickers',
    'Sticker bomb hoodie, lemon with cobalt hood and sleeves',
    _hoodie,
    0xFFF6EC7A,
    print: 'street_sticker_bomb_candy',
    back: 'street_sticker_row_candy',
    sleeve: 'street_sleeve_signs_pink',
    colors: {ColorChannel.under: 0xFF2440D0, ColorChannel.accent: 0xFFFF3E9A},
  ),
  // Jackets over a tee.
  _look(
    'track_moon_snax',
    'Violet and lemon track suit over the MOON SNAX tee',
    _tee,
    _black,
    print: 'street_moon_snax_pink',
    outer: _track,
    bottom: 0xFF5A2AC8,
    colors: {ColorChannel.outer: 0xFF5A2AC8, ColorChannel.trim: 0xFFF6EC7A},
  ),
  _look(
    'wind_no_nap',
    'Red and cream windbreaker over the NO NAP tee',
    _tee,
    _white,
    print: 'street_no_nap',
    outer: _wind,
    bottom: 0xFF23232C,
    colors: {
      ColorChannel.outer: 0xFFE0322E,
      ColorChannel.trim: 0xFFF1E6CF,
      ColorChannel.accent: 0xFF23232C,
    },
  ),
];
