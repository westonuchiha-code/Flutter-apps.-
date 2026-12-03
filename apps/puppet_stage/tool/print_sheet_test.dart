// Approval sheets for the big prints (character_kit's print panels: a
// chest print and a back print with pictures of their own on the page).
// Each row is one look: whole figure, then the torso close up from the
// front and the back, clean and PS1.
//
//   flutter test tool/print_sheet_test.dart --dart-define=OUT=/some/dir
//       --dart-define=NAME=P1
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, restPose;

const cellW = 320.0, cellH = 400.0, headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(ui.Canvas c, String s, double x, double y, {double size = 13}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1800));
  c.drawParagraph(p, ui.Offset(x, y));
}

void _cell(
  ui.Canvas canvas,
  Renderer r,
  Node actor,
  int col,
  int row,
  Vector3 target,
  double distance,
  RenderOptions o, {
  double lift = 0.05,
}) {
  final scene = Scene(
    sky: grey,
    ambient: 0xFFB4B4B8,
    sunDirection: Vector3(0.45, -0.6, -0.66),
    sunColor: 0xFF5C5A54,
    fogNear: 50,
    fogFar: 90,
  )..root.add(actor);
  canvas.save();
  canvas.translate(col * cellW, headerH + row * cellH);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
  r.paint(
    canvas,
    const ui.Size(cellW, cellH),
    scene,
    Camera(
      position: target + Vector3(0, lift, distance),
      pitch: -math.atan2(lift, distance),
      fov: 30,
    ),
    o,
  );
  canvas.restore();
  r.clearCache();
}

void _pose(FacetCharacter c, double degrees) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  c.root.rotation = Quaternion.axisAngle(
    Vector3(0, 1, 0),
    degrees * math.pi / 180,
  );
}

const _cream = 0xFFF1E6CF, _white = 0xFFF4F2EA, _black = 0xFF23232C;
const _navy = 0xFF1B2452, _red = 0xFFC4302B, _teal = 0xFF1F8F8F;
const _lav = 0xFF9AA0D6, _butter = 0xFFF2C230;

/// (who, outfit, chest print, back print, cloth colour, extra).
typedef _Look = (String, String, String?, String?, int, String);

const _accents = {
  0xFFF4F2EA: 0xFF1B2452,
  0xFF5A3B82: 0xFF2BA58A,
  0xFF1A1C24: 0xFFF2B21C,
  0xFFF1E6CF: 0xFF16A6A0,
  0xFF23232C: 0xFF23232C,
  0xFFF3E08A: 0xFFF3E08A,
  0xFF2F5A41: 0xFFE9E3CF,
};

const _sheets = <String, List<_Look>>{
  'tees_a': [
    ('juno', 'tee_and_jeans', 'airbrush_raccoons', null, _black, ''),
    (
      'juno',
      'tee_and_jeans',
      'monster_lineup',
      'monster_lineup_back',
      _cream,
      '',
    ),
    ('kei', 'tee_and_jeans', 'bubble_word', null, _white, ''),
    ('kei', 'tee_and_jeans', 'tiger_rawr', null, _black, ''),
    ('bo', 'tee_and_jeans', 'cartoon_racer', null, _white, ''),
    ('bo', 'tee_and_jeans', 'crest_comets_23', 'back_number_23', _navy, ''),
  ],
  'tees_b': [
    ('juno', 'tee_and_jeans', 'yo_mascots', null, _butter, ''),
    ('juno', 'tee_and_jeans', 'wire_dunk', 'back_number_23', _black, ''),
    ('kei', 'tee_and_jeans', 'halftone_animal', null, _cream, ''),
    ('kei', 'tee_and_jeans', 'crest_walrus', 'back_number_23', _teal, ''),
    ('bo', 'tee_and_jeans', 'sitcom_grid', 'monster_lineup_back', _lav, ''),
    ('bo', 'tee_and_jeans', 'grin_skull', null, _red, ''),
  ],
  'tees_c': [
    ('juno', 'tee_and_jeans', 'checker_race', null, _white, ''),
    ('juno', 'tee_and_jeans', 'etched_sailboat', null, _cream, ''),
    ('kei', 'tee_and_jeans', 'shoe_jump', null, _white, ''),
    ('kei', 'tee_and_jeans', 'oops', null, _lav, ''),
    ('bo', 'tee_and_jeans', 'cup_squiggle', null, _white, ''),
    ('bo', 'tee_and_jeans', 'crest_river_rats_7', 'back_number_23', _black, ''),
  ],
  // P2: the basketball jersey and the shooting shirt (0: the outfit's
  // own colours).
  'jerseys': [
    ('juno', 'jersey_comets', null, null, 0, ''),
    ('kei', 'jersey_river_rats', null, null, 0, ''),
    ('bo', 'jersey_comets', null, null, 0xFFC4302B, 'red'),
    ('juno', 'shooting_comets', null, null, 0, ''),
    ('kei', 'shooting_river_rats', null, null, 0, ''),
    ('bo', 'shooting_comets', null, 'name_number', 0xFF5A3B82, 'grape'),
  ],
  'jerseys_views': [
    ('juno', 'jersey_comets', null, null, 0, 'views'),
    ('kei', 'jersey_river_rats', null, null, 0, 'views'),
    ('bo', 'jersey_comets', null, null, 0xFFC4302B, 'views'),
    ('juno', 'shooting_comets', null, null, 0, 'views'),
    ('kei', 'shooting_river_rats', null, null, 0, 'views'),
    ('juno', 'jersey_comets', null, null, 0, 'move'),
    ('kei', 'shooting_river_rats', null, null, 0, 'move'),
  ],
  // P3: the hockey jersey; crests on pale cloth.
  'hockey': [
    ('juno', 'jersey_walrus', null, null, 0, ''),
    ('kei', 'jersey_walrus_navy', null, null, 0, ''),
    ('bo', 'jersey_walrus', null, null, 0xFF1A1C24, 'black'),
    ('juno', 'jersey_walrus', null, null, 0, 'views'),
    ('bo', 'jersey_walrus_navy', null, null, 0, 'views'),
    ('kei', 'jersey_walrus', null, null, 0, 'move'),
    ('bo', 'jersey_comets', null, null, 0xFFF4F2EA, 'away white'),
    ('kei', 'jersey_river_rats', null, null, 0xFFF1E6CF, 'cream'),
  ],
  // Batch 4: the raglan sweatshirt and the hoodie.
  'sweats': [
    ('juno', 'sweat_raglan_grey', null, null, 0, ''),
    ('kei', 'sweat_rainforest_tree', null, null, 0, ''),
    ('bo', 'sweat_rainforest_night', 'tiger_rawr', null, 0, ''),
    ('juno', 'slackr_hoodie', null, null, 0, ''),
    ('kei', 'slackr_hoodie_charcoal', null, null, 0, ''),
    ('bo', 'slackr_hoodie', null, null, 0xFF2F5A41, 'forest'),
  ],
  'sweats_views': [
    ('juno', 'sweat_raglan_grey', null, null, 0, 'views'),
    ('bo', 'sweat_raglan_grey', null, null, 0, 'views'),
    ('juno', 'slackr_hoodie', null, null, 0, 'views'),
    ('bo', 'slackr_hoodie_charcoal', null, null, 0, 'views'),
    ('kei', 'sweat_raglan_grey', null, null, 0, 'move'),
    ('kei', 'slackr_hoodie', null, null, 0, 'move'),
  ],
  // Chest prints lowered (owner's note): the same looks as before.
  'lowered': [
    ('juno', 'slackr_purple', null, null, 0, ''),
    ('juno', 'jersey_comets', null, null, 0, ''),
    ('juno', 'shooting_comets', null, null, 0, ''),
    ('juno', 'jersey_walrus', null, null, 0, ''),
    ('bo', 'slackr_charcoal', null, null, 0, ''),
    ('bo', 'jersey_comets', null, null, 0xFFC4302B, 'red'),
    ('bo', 'jersey_walrus_navy', null, null, 0, ''),
  ],
  // Batch 5: four 90s tees.
  'nineties': [
    ('juno', 'tee_select_fighter', null, null, 0, ''),
    ('kei', 'tee_no_rules', null, null, 0, ''),
    ('bo', 'tee_cyber', null, null, 0, ''),
    ('juno', 'tee_cyber', null, 'no_worries_back', 0xFFF4F2EA, 'white'),
    (
      'kei',
      'slackr_hoodie',
      'select_fighter',
      'no_worries_back',
      0xFF3A3A42,
      'hoodie',
    ),
    ('bo', 'sweat_raglan_grey', 'no_rules_skaters', null, 0, 'sweatshirt'),
  ],
  // Batch 6: cereal club, city corner, drink label, collage.
  'singles': [
    ('juno', 'tee_bonkos', null, null, 0, ''),
    ('kei', 'tee_city_corner', null, null, 0, ''),
    ('bo', 'tee_momo_sage', null, null, 0, ''),
    ('juno', 'tee_momo_pink', null, null, 0, ''),
    ('kei', 'tee_collage', null, null, 0, ''),
    ('bo', 'tee_momo_sage', null, 'city_corner_back', 0xFF7C8AA0, 'slate'),
  ],
  // Batch 7: the rest of the rainforest set.
  'rainforest2': [
    ('juno', 'tee_jungle_cat', null, null, 0, ''),
    ('kei', 'tee_bird_grid', null, null, 0, ''),
    ('bo', 'tee_globe_trees', null, null, 0, ''),
    ('juno', 'tee_border_parrot', null, null, 0, ''),
    ('kei', 'tee_jungle_cat', null, null, 0xFF23232C, 'black'),
    ('bo', 'tee_bird_grid', null, null, 0xFF23232C, 'black'),
  ],
  // Batch 8: kids' animal tees.
  'animals': [
    ('juno', 'tee_iguana_bones', null, null, 0, ''),
    ('kei', 'tee_sunset_shark', null, null, 0, ''),
    ('bo', 'tee_tiger_face', null, null, 0, ''),
    ('juno', 'tee_frog_stack', null, null, 0, ''),
    ('kei', 'tee_frog_stack', null, null, 0xFFF4F2EA, 'white'),
    ('bo', 'tee_sunset_shark', null, null, 0xFFF4F2EA, 'white'),
  ],
  // Batch 9: the pocket long-sleeve tee and the all-over prints.
  'allover': [
    ('juno', 'tee_long_pocket_charcoal', null, null, 0, ''),
    ('kei', 'tee_long_pocket_bone', null, null, 0, ''),
    ('bo', 'tee_bug_swarm', null, null, 0, ''),
    ('juno', 'tee_long_bug_swarm', null, null, 0, ''),
    ('kei', 'tee_ball_game', null, null, 0, ''),
    ('bo', 'tee_ball_game', null, null, 0xFF23232C, 'black'),
  ],
  // Batch 10: the chambray button shirt and its embroidered patches.
  'chambray': [
    ('juno', 'shirt_chambray_crash', null, null, 0, ''),
    ('kei', 'shirt_chambray_crash', null, null, 0, ''),
    ('bo', 'shirt_chambray_indigo', null, null, 0, ''),
    ('juno', 'shirt_chambray_ecru', null, null, 0, ''),
    (
      'kei',
      'shirt_chambray_crash',
      null,
      'no_worries_back',
      0xFF3C3C44,
      'black',
    ),
  ],
  // Owner Art (a group of its own): tees, all-overs, hoodies, jackets.
  'owner_tees_a': [
    ('juno', 'owner_art_tee_crown_head', null, null, 0, ''),
    ('kei', 'owner_art_tee_crown_head_riso', null, null, 0, ''),
    ('bo', 'owner_art_tee_stitch_skull', null, null, 0, ''),
    ('juno', 'owner_art_tee_stitch_skull_dots', null, null, 0, ''),
    ('kei', 'owner_art_tee_marble_face', null, null, 0, ''),
    ('bo', 'owner_art_tee_marble_toxic', null, null, 0, ''),
    ('juno', 'owner_art_tee_cone_hat', null, null, 0, ''),
  ],
  'owner_tees_b': [
    ('juno', 'owner_art_tee_cone_hat_pop', null, null, 0, ''),
    ('kei', 'owner_art_tee_spray_frown', null, null, 0, ''),
    ('bo', 'owner_art_tee_spring_head', null, null, 0, ''),
    ('juno', 'owner_art_tee_x_eyes_ember', null, null, 0, ''),
    ('kei', 'owner_art_tee_bar_teeth_candy', null, null, 0, ''),
    ('bo', 'owner_art_tee_scribble_neon', null, null, 0, ''),
    ('juno', 'owner_art_tee_step_eyes_glitch', null, null, 0, ''),
  ],
  'owner_allover': [
    ('juno', 'owner_art_tee_confetti', null, null, 0, ''),
    ('kei', 'owner_art_tee_confetti_rave', null, null, 0, ''),
    ('bo', 'owner_art_tee_splatter', null, null, 0, ''),
    ('juno', 'owner_art_long_x_eyes', null, null, 0, ''),
    ('kei', 'owner_art_long_bar_teeth', null, null, 0, ''),
    ('bo', 'owner_art_long_scribble', null, null, 0, ''),
  ],
  'owner_hoodies': [
    ('juno', 'owner_art_hoodie_skull_acid', null, null, 0, ''),
    ('kei', 'owner_art_hoodie_spring_teal', null, null, 0, ''),
    ('bo', 'owner_art_hoodie_spray_gum', null, null, 0, ''),
    ('juno', 'owner_art_hoodie_marble_sherbet', null, null, 0, ''),
  ],
  'owner_jackets': [
    ('juno', 'owner_art_track_skull_twins', null, null, 0, ''),
    ('kei', 'owner_art_track_marble_stare', null, null, 0, ''),
    ('bo', 'owner_art_wind_x_eyes', null, null, 0, ''),
    ('juno', 'owner_art_wind_confetti', null, null, 0, ''),
  ],
  'street_tees_a': [
    ('juno', 'street_jp_tee_no_nap', null, null, 0, ''),
    ('kei', 'street_jp_tee_no_nap_pop', null, null, 0, ''),
    ('bo', 'street_jp_tee_no_nap_night', null, null, 0, ''),
    ('juno', 'street_jp_tee_scrawl', null, null, 0, ''),
    ('kei', 'street_jp_tee_scrawl_blue', null, null, 0, ''),
    ('bo', 'street_jp_tee_scrawl_lime', null, null, 0, ''),
    ('juno', 'street_jp_tee_sticker_bomb', null, null, 0, ''),
  ],
  'street_tees_b': [
    ('kei', 'street_jp_tee_sticker_candy', null, null, 0, ''),
    ('bo', 'street_jp_tee_tag_badge', null, null, 0, ''),
    ('juno', 'street_jp_tee_tag_grape', null, null, 0, ''),
    ('kei', 'street_jp_tee_tag_fire', null, null, 0, ''),
    ('bo', 'street_jp_tee_wall_cat', null, null, 0, ''),
    ('juno', 'street_jp_tee_wall_cat_dusk', null, null, 0, ''),
    ('kei', 'street_jp_tee_wall_cat_mint', null, null, 0, ''),
  ],
  'street_tees_c': [
    ('bo', 'street_jp_tee_oni', null, null, 0, ''),
    ('juno', 'street_jp_tee_oni_ember', null, null, 0, ''),
    ('kei', 'street_jp_tee_oni_mint', null, null, 0, ''),
    ('bo', 'street_jp_tee_moon_snax', null, null, 0, ''),
    ('juno', 'street_jp_tee_moon_snax_pink', null, null, 0, ''),
    ('kei', 'street_jp_tee_moon_snax_mono', null, null, 0, ''),
    ('bo', 'street_jp_tee_sticker_tile', null, null, 0, ''),
  ],
  'street_more': [
    ('juno', 'street_jp_long_sticker_tile', null, null, 0, ''),
    ('kei', 'street_jp_hoodie_oni', null, null, 0, ''),
    ('bo', 'street_jp_hoodie_cat', null, null, 0, ''),
    ('juno', 'street_jp_hoodie_stickers', null, null, 0, ''),
    ('kei', 'street_jp_track_moon_snax', null, null, 0, ''),
    ('bo', 'street_jp_wind_no_nap', null, null, 0, ''),
  ],
  // The Parody Pack (a group of its own).
  'parody': [
    ('juno', 'parody_starbugs', null, null, 0, ''),
    ('kei', 'parody_spotifly', null, null, 0, ''),
    ('bo', 'parody_apple_worm', null, null, 0, ''),
    ('juno', 'parody_amazoff', null, null, 0, ''),
    ('kei', 'parody_cringles', null, null, 0, ''),
    ('bo', 'parody_nope', null, null, 0, ''),
    ('juno', 'parody_roast_bird', null, null, 0, ''),
    ('kei', 'parody_nope', null, null, 0xFFF4F2EA, 'white'),
    ('bo', 'parody_cluckle_fudge', null, null, 0, ''),
  ],
  // Batch 12: tee finishes (distressed, tie-dye) and their prints; the
  // renamed rooster parody; louder colourways.
  'finishes': [
    ('juno', 'tee_skull_distressed', null, null, 0, ''),
    ('kei', 'tee_skull_distressed_violet', null, null, 0, ''),
    ('bo', 'tee_dragons_tie_dye', null, null, 0, ''),
    ('juno', 'tee_dragons_tie_dye_lemon', null, null, 0, ''),
    ('kei', 'tee_long_tie_dye_aqua', null, null, 0, ''),
    ('bo', 'parody_cluckle_fudge', null, null, 0, ''),
    ('juno', 'tee_long_pocket_tangerine', null, null, 0, ''),
    ('kei', 'shirt_chambray_bubblegum', null, null, 0, ''),
  ],
  // Batch 13: punk and DIY tees, part 2.
  'punk': [
    ('juno', 'tee_skeleton_punk', null, null, 0, ''),
    ('kei', 'tee_skeleton_punk_cobalt', null, null, 0, ''),
    ('bo', 'tee_red_star_dents', null, null, 0, ''),
    ('juno', 'tee_red_star_dents_mustard', null, null, 0, ''),
    ('kei', 'tee_butterfly_stencil', null, null, 0, ''),
    ('bo', 'tee_butterfly_stencil_mint', null, null, 0, ''),
    ('juno', 'tee_firecracker', null, null, 0, ''),
    ('kei', 'tee_firecracker_sky', null, null, 0, ''),
  ],
  // Batch 14: merch hoodies (two-tone, sleeve prints, back panels).
  'merch': [
    ('juno', 'hoodie_merch_juno', null, null, 0, ''),
    ('kei', 'hoodie_merch_gao', null, null, 0, ''),
    ('bo', 'hoodie_merch_gao_grape', null, null, 0, ''),
    ('kei', 'hoodie_merch_juno', null, null, 0, 'move'),
  ],
  // Batch 15: chunky patterned knits with a picture knitted in.
  'knits': [
    ('juno', 'knit_praise_the_beat', null, null, 0, ''),
    ('kei', 'knit_praise_the_beat_cobalt', null, null, 0, ''),
    ('bo', 'knit_dragon_crest_mint', null, null, 0, ''),
    ('juno', 'knit_dragon_crest_black', null, null, 0, ''),
  ],
  // Batch 18: the knitted all-over patterns.
  'knittiles': [
    ('juno', 'knit_patchwork_ridge', null, null, 0, ''),
    ('kei', 'knit_shard_intarsia', null, null, 0, ''),
    ('bo', 'knit_diamond_grey', null, null, 0, ''),
    ('juno', 'knit_diamond_bubblegum', null, null, 0, ''),
    ('kei', 'knit_fairisle_southwest', null, null, 0, ''),
  ],
  'knittiles2': [
    ('bo', 'knit_fairisle_sherbet', null, null, 0, ''),
    ('juno', 'knit_jacquard_drift', null, null, 0, ''),
    ('kei', 'knit_chevron_mono', null, null, 0, ''),
    ('bo', 'knit_chevron_acid', null, null, 0, ''),
    ('juno', 'knit_burst', null, null, 0, ''),
  ],
  // Batch 16: the oversized tee look (pocket patch, bucket hat, mask).
  'whitetee': [
    ('juno', 'look_white_tee_bucket', null, null, 0, ''),
    ('kei', 'look_white_tee_bucket', null, null, 0, ''),
    ('bo', 'look_lilac_tee_bucket', null, null, 0, ''),
    ('juno', 'look_lilac_tee_bucket', null, null, 0, ''),
  ],
  // Batch 11: the rooster parody and two hoodie prints.
  'hoodies': [
    ('bo', 'parody_cluckle_fudge', null, null, 0, ''),
    ('juno', 'parody_cluckle_fudge', null, null, 0xFF23232C, 'black'),
    ('kei', 'hoodie_stencil_bolt', null, null, 0, ''),
    ('juno', 'hoodie_stencil_bolt', null, null, 0xFF23232C, 'black'),
    ('kei', 'hoodie_gloop', null, null, 0, ''),
    ('bo', 'hoodie_gloop', null, null, 0, ''),
  ],
  'slackr': [
    ('juno', 'slackr_purple', null, null, 0, ''),
    ('kei', 'slackr_forest', null, null, 0, ''),
    ('bo', 'slackr_charcoal', null, null, 0, ''),
    ('kei', 'slackr_purple', 'slackr_not_trying', null, 0xFF2F5A41, ''),
  ],
  // Names on backs: the tee with a crest, a name set by hand, long names.
  'names': [
    ('kei', 'tee_and_jeans', 'crest_comets_23', 'name_number', _navy, ''),
    ('bo', 'tee_and_jeans', 'crest_river_rats_7', 'name_number', _black, ''),
    ('juno', 'jersey_comets', null, null, 0, 'name:ACE 99'),
    ('kei', 'jersey_river_rats', null, null, 0, 'name:MAXWELL 4'),
    ('bo', 'jersey_comets', null, null, 0xFFF4F2EA, 'name:BARTHOLOMEW 100'),
    ('juno', 'tee_and_jeans', 'grin_skull', null, _black, ''),
    ('kei', 'tee_and_jeans', 'sitcom_grid', null, _white, ''),
  ],
  // The edges of the system: the old small prints, a chain over a print,
  // socks of their own (the back print in five pieces), an open jacket
  // (the chest print painted small), and a dance move.
  'checks': [
    ('juno', 'tee_and_jeans', 'ringedPlanet', null, _cream, 'old print'),
    ('kei', 'tee_and_jeans_night', 'bigNumber', null, _black, 'old print'),
    ('juno', 'bucket_tee', 'tiger_rawr', 'back_number_23', _black, 'chain'),
    (
      'kei',
      'tee_and_jeans',
      'yo_mascots',
      'monster_lineup_back',
      _cream,
      'socks',
    ),
    (
      'bo',
      'crew_track',
      'cartoon_racer',
      'back_number_23',
      _white,
      'open jacket',
    ),
    (
      'juno',
      'tee_and_jeans',
      'monster_lineup',
      'monster_lineup_back',
      _cream,
      'move',
    ),
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'P1');
  const only = String.fromEnvironment('ONLY');
  test('print sheets', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    final people = {'juno': junoDesign, 'kei': keiDesign, 'bo': boDesign};
    for (final e in _sheets.entries) {
      if (only.isNotEmpty && e.key != only) continue;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      final w = cellW * 6, h = headerH + cellH * e.value.length;
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(grey),
      );
      _text(
        canvas,
        'Big prints (${e.key}): chest 32 x 32 and back '
        '40 x 24 PS1 texels, 4x on the clean page',
        12,
        10,
        size: 18,
      );
      for (final (row, (who, outfit, print, back, cloth, extra))
          in e.value.indexed) {
        var d = wardrobeOutfit(outfit)!.on(people[who]!);
        d = d.copyWith(
          print: print,
          backPrint: back,
          colors: cloth == 0
              ? d.colors
              : ({
                  ...d.colors,
                  ColorChannel.top: cloth,
                  ColorChannel.accent: ?_accents[cloth],
                }..remove(ColorChannel.topShade)),
          backName: extra.startsWith('name:')
              ? extra.substring(5, extra.lastIndexOf(' '))
              : null,
          number: extra.startsWith('name:')
              ? extra.substring(extra.lastIndexOf(' ') + 1)
              : null,
          socks: extra == 'socks' ? 'socks_crew_white' : null,
        );
        expect(d.validate(), isEmpty, reason: '$who $print');
        final spec = d.toSpec();
        final clean = await buildFacet(spec, look: FacetLook.clean);
        final ps1 = await buildFacet(spec);
        final mid = Vector3(0, spec.height * 0.5, 0);
        final dist = spec.height * 2.1 + 0.5;
        final torso = Vector3(0, (spec.hipsY + spec.neckY) / 2 + 0.02, 0);
        if (extra == 'move') {
          for (final (col, (id, t, turn)) in const [
            ('shimmy', 0.2, 20.0),
            ('cheer', 0.25, -30.0),
            ('crouch', 0.9, 40.0),
            ('walk', 0.3, 200.0),
            ('kick', 0.4, 160.0),
            ('sit', 0.9, 30.0),
          ].indexed) {
            final c = col.isEven ? clean : ps1;
            final pc = Character(
              'human',
              c.root,
              c.joints,
              c.rest,
              c.hipsY,
              liftRef: FacetCharacter.liftRef,
            );
            final clip = clipsFor(pc)[id]!;
            restPose(pc);
            clip.apply(clip.duration * t);
            c.root.rotation = Quaternion.axisAngle(
              Vector3(0, 1, 0),
              turn * math.pi / 180,
            );
            _cell(
              canvas,
              r,
              c.root,
              col,
              row,
              mid - Vector3(0, 0.1, 0),
              dist * 0.8,
              col.isEven ? cleanO : ps1O,
              lift: 0.15,
            );
            _text(
              canvas,
              'Move: $id (${col.isEven ? 'clean' : 'PS1'})',
              col * cellW + 10,
              headerH + row * cellH + cellH - 22,
            );
          }
        } else {
          for (final (col, c, o, turn, close, tag) in [
            if (extra == 'views') ...[
              (0, clean, cleanO, 35.0, false, '3/4, clean'),
              (1, clean, cleanO, 35.0, true, '3/4, clean'),
              (2, clean, cleanO, 90.0, true, 'side, clean'),
              (3, clean, cleanO, 145.0, true, '3/4 back, clean'),
              (4, ps1, ps1O, -90.0, true, 'other side, PS1'),
              (5, ps1, ps1O, 180.0, false, 'back, PS1'),
            ] else ...[
              (0, clean, cleanO, 0.0, false, 'front, clean'),
              (1, clean, cleanO, 0.0, true, 'front, clean'),
              (2, ps1, ps1O, 0.0, true, 'front, PS1'),
              (3, clean, cleanO, 180.0, true, 'back, clean'),
              (4, ps1, ps1O, 180.0, true, 'back, PS1'),
              (5, ps1, ps1O, 145.0, true, '3/4 back, PS1'),
            ],
          ]) {
            _pose(c, turn);
            _cell(
              canvas,
              r,
              c.root,
              col,
              row,
              close ? torso : mid,
              close ? 1.55 : dist,
              o,
              lift: close ? 0.05 : 0.15,
            );
            _text(
              canvas,
              col == 0
                  ? '${spec.name}: ${spec.print ?? '-'} / '
                        '${spec.backPrint ?? '-'}'
                        '${extra.isEmpty ? '' : ' ($extra)'}'
                  : tag,
              col * cellW + 10,
              headerH + row * cellH + cellH - 22,
            );
          }
        }
        clean.dispose();
        ps1.dispose();
      }
      final img = await rec.endRecording().toImage(w.round(), h.round());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/${name}_${e.key}.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
