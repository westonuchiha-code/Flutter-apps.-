import 'package:pixel_kit/pixel_kit.dart';
import 'package:prints_maker/prints.dart';
import 'package:test/test.dart';

void main() {
  test(
    'there are the 15 catalogue prints plus the monster back and crests',
    () {
      final ids = allPrints.map((d) => d.id).toSet();
      expect(ids.length, allPrints.length, reason: 'ids are unique');
      for (final want in [
        'airbrush_raccoons',
        'halftone_animal',
        'bubble_word',
        'cartoon_racer',
        'cup_squiggle',
        'yo_mascots',
        'grin_skull',
        'shoe_jump',
        'wire_dunk',
        'sitcom_grid',
        'checker_race',
        'monster_lineup',
        'monster_lineup_back',
        'oops',
        'tiger_rawr',
        'etched_sailboat',
        'back_number_23',
        'crest_comets_23',
        'crest_river_rats_7',
        'crest_walrus',
        'slackr_logo',
        'slackr_brb_never',
        'slackr_not_trying',
        'slackr_skate_back',
        'rainforest_tree',
        'rainforest_endangered_back',
        'select_fighter',
        'no_worries_back',
        'cyber_surfer',
        'no_rules_skaters',
        'cereal_club',
        'city_corner_back',
        'drink_label',
        'collage_one_ink',
        'jungle_cat_frame',
        'bird_pop_grid',
        'globe_trees',
        'border_parrot',
        'neon_iguana_bones',
        'sunset_shark',
        'tiger_roar_face',
        'frog_stack',
        'bug_swarm_tile',
        'hero_beetle',
        'ball_game_tile',
        'ballpark_kids',
        'baseball_word_back',
        'crash_patches',
        'stencil_bolt_emblem',
        'title_screen_gloop',
        'skull_paint_drip',
        'dragon_pair_frame',
        'skeleton_punk_burst',
        'red_star_dents',
        'stencil_butterfly_halo',
        'firecracker_kaboom',
        'juno_kana_mark',
        'juno_panel_back',
        'monster_burst_back',
        'sleeve_juno_kana',
        'knit_knight_beat',
        'knit_dragon_crest',
        'pocket_patch_mark',
        'knit_patchwork_ridge',
        'knit_shard_intarsia',
        'knit_diamond_grey',
        'knit_fairisle_southwest',
        'knit_jacquard_drift',
        'knit_chevron_mono',
        'knit_burst',
        'parody_cluckle_fudge',
        'parody_starbugs',
        'parody_spotifly',
        'parody_apple_worm',
        'parody_amazoff',
        'parody_cringles',
        'parody_nope',
        'parody_roast_bird',
      ]) {
        expect(ids, contains(want));
      }
    },
  );

  test('Owner Art is a group of its own, every kind of print in it', () {
    final own = allPrints.where((d) => d.catalog == 'owner_art').toList();
    expect(own.length, greaterThan(40));
    for (final d in allPrints) {
      expect(d.id.startsWith('owner_'), d.catalog == 'owner_art', reason: d.id);
      expect(
        d.id.startsWith('street_'),
        d.catalog == 'street_jp',
        reason: d.id,
      );
    }
    expect(own.map((d) => d.kind).toSet(), {'front', 'back', 'tile', 'sleeve'});
    // The back prints that also go on jackets are the same either way
    // round (a jacket's shell is one half and its mirror image).
    for (final id in [
      'owner_stitch_skull_twins',
      'owner_marble_stare',
      'owner_x_eyes_wide',
    ]) {
      final d = own.firstWhere((d) => d.id == id);
      final px = d.sprite(clean: false).flatten(0);
      var same = 0;
      for (var y = 0; y < d.height; y++) {
        for (var x = 0; x < d.width; x++) {
          if (px[y * d.width + x] == px[y * d.width + d.width - 1 - x]) same++;
        }
      }
      expect(same / px.length, greaterThan(.97), reason: id);
    }
  });

  for (final d in allPrints) {
    group(d.id, () {
      final lo = d.sprite(clean: false), hi = d.sprite(clean: true);

      test('sizes: PS1 ${d.width}x${d.height}, clean 4x', () {
        expect((lo.width, lo.height), (d.width, d.height));
        expect((hi.width, hi.height), (d.width * 4, d.height * 4));
        // front prints are 32x32, back prints 40x24
        if (d.kind == 'back') {
          expect((d.width, d.height), (40, 24));
        } else if (d.kind == 'sleeve') {
          expect((d.width, d.height), (12, 32));
        } else {
          expect((d.width, d.height), (32, 32));
        }
      });

      test('PS1 version fits a 4-bit CLUT and only uses its palette', () {
        final used = lo.usedColors();
        expect(used.length, lessThanOrEqualTo(16));
        final palette = {for (final i in d.inks) i.argb};
        expect(palette.length, d.inks.length, reason: 'no duplicate inks');
        for (final c in used) {
          expect(palette, contains(c), reason: 'colour ${c.toRadixString(16)}');
        }
      });

      test('clean version keeps a small palette', () {
        expect(hi.usedColors().length, lessThanOrEqualTo(64));
      });

      test('transparent background, picture inside the canvas, not empty', () {
        for (final s in [lo, hi]) {
          final px = s.flatten(0);
          final opaque = px.where((c) => alphaOf(c) != 0).length;
          // every pixel is fully transparent or fully opaque
          expect(px.every((c) => alphaOf(c) == 0 || alphaOf(c) == 255), isTrue);
          final cover = opaque / px.length;
          // (A chest mark is small on purpose.)
          expect(
            cover,
            greaterThan(d.id.endsWith('_mark') ? .03 : .12),
            reason: 'not empty',
          );
          expect(cover, lessThan(.995), reason: 'has a transparent background');
          // the corners are free of ink for the round / cut-out designs
        }
      });

      test('clean version is the same design as the PS1 one', () {
        // Downsample the clean print 4x (majority opaque) and compare its
        // silhouette with the PS1 one.
        final a = lo.flatten(0), b = hi.flatten(0);
        var diff = 0;
        for (var y = 0; y < d.height; y++) {
          for (var x = 0; x < d.width; x++) {
            var n = 0;
            for (var j = 0; j < 4; j++) {
              for (var i = 0; i < 4; i++) {
                if (alphaOf(b[(y * 4 + j) * hi.width + x * 4 + i]) != 0) n++;
              }
            }
            final hiOn = n >= 8, loOn = alphaOf(a[y * d.width + x]) != 0;
            if (hiOn != loOn) diff++;
          }
        }
        // wire art is thin lines with glow halos: it differs most
        expect(
          diff / (d.width * d.height),
          lessThan(d.id == 'wire_dunk' ? .4 : .2),
        );
      });

      test('roles are known', () {
        for (final i in d.inks) {
          expect([
            'ink',
            'cloth',
            'cloth_dark',
            'cloth_light',
            'contrast',
            'accent',
            'under',
          ], contains(i.role));
        }
      });

      test('Pixel Forge can reload the saved sprite', () {
        final back = Sprite.fromJson(lo.toJson());
        expect(back.flatten(0), lo.flatten(0));
      });
    });
  }
}
