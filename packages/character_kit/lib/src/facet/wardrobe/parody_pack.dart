import '../parts.dart';
import 'outfits.dart';

/// The Parody Pack (the owner's decision: "Parody Pack exception" in
/// CLAUDE.md): joke tees after well-known brands, redrawn by us with
/// changed names and a gag you can see. A group of its own so it can be
/// taken out in one step: delete this file and its two lines (in
/// `outfits.dart` and `facet.dart`), and `tees_parody.dart` with its line
/// in `tool/prints/lib/prints.dart`, then run
/// `dart run tool/prints/bin/make_print_data.dart`.
const parodyPrints = [
  'parody_starbugs',
  'parody_spotifly',
  'parody_apple_worm',
  'parody_amazoff',
  'parody_cringles',
  'parody_nope',
  'parody_roast_bird',
  'parody_rooster_braces',
];

/// Whether the print [id] is one of the Parody Pack.
bool isParodyPrint(String? id) => id != null && id.startsWith('parody_');

const _jeans = {
  ColorChannel.bottom: 0xFF7C9CC2,
  ColorChannel.shoe: 0xFFF4F4F0,
  ColorChannel.sole: 0xFFE9E5DA,
};

Outfit _tee(String print, String label, int cloth) => Outfit(
  id: print,
  label: '$label (Parody Pack)',
  top: 'tee_boxy_oversized',
  bottom: 'jeans_baggy_wide',
  shoes: 'shoe_sneaker_white_chunky',
  print: print,
  colors: {ColorChannel.top: cloth, ..._jeans},
);

/// A tee for each print of the pack (the outfit's id is the print's).
final List<Outfit> parodyOutfits = [
  _tee('parody_starbugs', 'STARBUGS tee', 0xFFF4F2EA),
  _tee('parody_spotifly', 'SPOTIFLY tee', 0xFF23232C),
  _tee('parody_apple_worm', 'Apple worm tee', 0xFF23232C),
  _tee('parody_amazoff', 'AMAZOFF tee', 0xFFF1E6CF),
  _tee('parody_cringles', 'CRINGLES tee', 0xFFF4F2EA),
  _tee('parody_nope', 'NOPE tee', 0xFF23232C),
  _tee('parody_roast_bird', 'Roast bird tee', 0xFFF4F2EA),
  _tee('parody_rooster_braces', 'ROOSTER BRACES tee', 0xFFF4F2EA),
];
