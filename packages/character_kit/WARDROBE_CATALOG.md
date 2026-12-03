# Wardrobe Catalogue (build list for the low-poly character creator)

Source: the owner's 59 reference photos (reference only: not copied into the repo; the owner does not own them).
Everything below is an ORIGINAL take: no brand names, logos or real likenesses. Where a photo shows a logo or print, the catalogue says `original graphic: <idea>`.
Items marked **(researched)** had their construction checked with generic web searches (retail listings and style guides; text only, no images saved). Search limits are noted in section 8 (follow-ups).

## Build status

Built garments are registered parts in `lib/src/facet/wardrobe/` (`wardrobeParts`), under the ids used here; their rows below are marked **BUILT**. Sheets: `apps/puppet_stage/tool/wardrobe_sheet_test.dart`.

| Batch | Items | Triangles (pair/whole part) | Tech done |
|---|---|---|---|
| Group 1, batch 1 | `tee_boxy_oversized`, `jeans_baggy_wide`, `shoe_sneaker_white_chunky` | tee 252 (torso 120 + arms 132), jeans 208, sneakers 152 (110 under long trousers) | T3 (`fit.dart`: `BodyForm`, garments cut from any body's form), first pieces of T10 (`patterns.dart`: denim weave, rib knit) and T11 (`prints.dart`: ringed planet, pixel ghost, big number 23), colourways per part, `Outfit` presets, shoes drop what long trousers hide |
| Group 1, batch 2 | `jacket_track_stripe`, `pants_track_sidestripe` | jacket zipped 284 with its seat (torso 152 + arms 132); open over the tee 322 (shell 100 + tee's visible part 90 + sleeves 132); pants 160 | T1 (`layer.dart`: an open jacket is a two-sided shell over the top, clear of it, drawn after the body; the covered part of the top is not built; zipped it is the whole top), T7 stand collar, T10 nylon sheen, `outer`/`trim` colour channels, `CharacterDesign.outer` + `outerOpen` |
| Group 1, batch 2b | (fix) | - | Open-jacket clipping: the top's rings under a shell sit at the shell's heights, the covered part of the top is its own piece drawn first, the front edge's facing lies on the top; `apps/puppet_stage/tool/layer_clip.dart` checks layers in motion |
| Group 1, batch 3 | `hat_bucket_soft`, `hat_snapback_flat` (+ `hat_snapback_flat_back`, worn backwards), `hat_beanie_cuff`, `neck_gold_medallion` | bucket hat 70, snapback 64 (with the peak given thickness in batch 4), beanie 70, chain 18 | Accessory slots built (`accessories.dart`): head and neck parts on their joints, in pieces of their own; hats go over every hair (`HatLine`: the hair is pressed down under the hat's edge); T8 (one cap, forward or backwards); `hat`/`metal` colour channels |
| Group 1, batch 4 | `jacket_windbreaker_colourblock`, `shoe_work_boot_timber`, `socks_crew_white` | windbreaker zipped 290 with its seat and hood; open over the tee 350 (shell 100 + hood 22 + sleeves 132 + tee 96); boots 184 the pair (120 under track pants, 110 under baggy jeans); socks 72 the pair | T7 hood (down, behind a funnel collar: `TopPart.buildExtra`), colour blocks painted on both jacket pictures (`jacket_paint.dart`), the sock slot (a tube of its own where socks show), boots leave out what trousers hide; snapback peak given thickness, bucket hat's under side lightened |
| Batch T (finishes) | every built garment | no triangles; no page space (tiles are laid inside each garment's own picture) | Real cloth and metal from the Fabric Lab / Metal Lab (`apps/texture_capture`): `wardrobe/fabric.dart` (`FabricFinish` painted / photo / redraw per slot, grey structure coloured from the channels), tiles brought in as data by `tool/fabric_tiles.dart`. Each part has a default finish (`FacetPart.defaultFinish`), which a design can override per slot: redraw (B) in general (jeans, track suit, boots, sneakers, beanie with its own upright rib), photo (A) for the windbreaker's nylon, painted for the tee, the medallion and the brimmed hats |
| Crops (owner's request, 2026-12-03) | crop tops `top_crop_tee`, `top_crop_hoodie`, `top_tube`, `top_crop_tank`, `top_tied_shirt`, `top_crop_longsleeve`, `top_crop_sweater` (`crop_tops.dart`); cropped jackets `jacket_crop_denim`, `jacket_crop_bomber`, `jacket_bolero`, `jacket_crop_moto`, `jacket_crop_track`, `jacket_crop_puffer` (`crop_jackets.dart`, each worn open or zipped) | all within the top budget (the hoodie's rib hem and the banded jackets' forearm ring are painted to stay in it) | Hems above the waist: the midriff is skin down to the bottom's waistband (`paintMidriff`); the waist under them is the body's own (slim) one, the hems hang out over it, and a dark shade under every hem that stands off the body (`buildHemShade`, `layer.dart`; the 'shade' piece, sorted behind everything) keeps the background from showing up into it, checked by `test/waist_gap_test.dart`. Sheets: `tool/crop_sheet_test.dart`, `tool/waist_sheet_test.dart`. Colourways: three inventive, at most one faithful. |
| Bottoms (owner's request, 2026-12-03) | pants `pants_cargo_baggy`, `pants_parachute_shiny`, `jeans_flared`, `jeans_skinny`, `pants_jogger_cuffed`, `pants_capri` (`pants.dart`); overalls `overalls_denim_baggy`, `overalls_denim_strap_down` (`overalls.dart`); shorts `shorts_skater_baggy`, `shorts_short`, `shorts_bike` and leggings `leggings_plain`, `leggings_striped` (`shorts.dart`); skirts `skirt_pleated_mini`, `skirt_plaid_mini`, `skirt_denim_mini`, `skirt_long_flowy` (`skirts.dart`) | all within the bottom budget (cargo 208, minis 238, long skirt 254) | Shared cuts in `wardrobe/legwear.dart`. The waist stays the body's own (only the seat's ease below the hips changes). Bottom-only colour channels `bottomTrim` / `bottomMetal` (kept with the gear colours), so a bottom never recolours the shoes or anything else. `BottomPart.paintOver` paints over the top (the overalls' bib and straps; not over a zipped jacket); `BottomPart.buildExtra` builds a skirt: a 16-sided tube of its own (the 'skirt' piece, sorted a little ahead of the seat it covers), legs dark inside it, a dark plate under its hem in the 'shade' piece so nothing shows up into it from below; `test/bottoms_test.dart` draws every skirt on every body from all round and from below. Sheets: `tool/bottoms_sheet_test.dart`, `tool/waist_sheet_test.dart` (`TARGET=legs`, `COLORWAY=`). Colourways: three inventive, at most one faithful. |

**Group 1 is complete.**

### Planned next: "Fun hats" (owner's request; head slot, original designs, every one over every hair style)

Moving parts are animated (a spin, a wobble or a bob driven by time and the head's motion) so they show in dances: `FacetMover` (spin, spring, bob), rigid pieces on a joint that `FacetCharacter.animate(time)` moves. Built in small batches.

| id | Hat | Notes | Status |
|---|---|---|---|
| `hat_propeller_beanie` | Helicopter / propeller beanie | Panelled beanie, a propeller on top that spins (a node of its own) | **BUILT** (fun hats 1) |
| `hat_dunce_cone` | Dunce cone | Tall paper cone | **BUILT** (fun hats 1) |
| `hat_wizard` | Wizard hat | Tall floppy cone, wide brim, stars and moons | **BUILT** (fun hats 2) |
| `hat_top` | Top hat | Tall cylinder, flat brim, band | **BUILT** (fun hats 1) |
| `hat_hatter` | Oversized tilted top hat | Flared crown, band with a tag tucked in it (our own design) | **BUILT** (fun hats 2) |
| `hat_fedora_band` | Fedora | Pinched crown, brim, ribbon (also in 2.2) | **BUILT** (fun hats 2) |
| `hat_drinking` | Drinking hat | Helmet holding two soda cans, straws to the mouth | **BUILT** (fun hats 4) |
| `hat_ufo` | UFO hat | Saucer on the head, a little dome, lights | **BUILT** (fun hats 2) |
| `hat_antennae` | Alien antennae headband | Two bobbles on springs that wobble | **BUILT** (fun hats 1) |
| `hat_cooking_pot` | Cooking pot | Worn upside down, handle sticking out | **BUILT** (fun hats 4) |
| `hat_slime` | Slime monster | Goopy blob with eyes, drips that jiggle | **BUILT** (fun hats 4) |
| `hat_skull_cap` | Skull cap | Fitted cap, no cuff | **BUILT** (fun hats 3) |
| `hat_bandana_tied` | Bandana | Tied on the head, knot and tails behind | **BUILT** (fun hats 3) |
| `hat_crown_king` | King's crown | Tall, points, gems | **BUILT** (fun hats 3) |
| `hat_tiara_queen` | Queen's crown / tiara | Daintier, arched | **BUILT** (fun hats 3) |
| `hat_beanie_cat_ears` | Cat-ear beanie | Knit beanie with two cat ears on top | **BUILT** (fun hats 3) |
| `hat_squid` | Squid hat | A squid draped over the head, tentacles hanging and wobbling | **BUILT** (fun hats 4) |
| `hat_rat_ears` | Rat ears | Round rat ears on a band or beanie (a nod to Rat Quest; our own design) | **BUILT** (fun hats 3) |
| `hat_rice_cone` | Conical straw hat | Wide straw cone with a chin strap | **BUILT** (fun hats 4) |
| `hat_bow_big` | Big hair bow | | **BUILT** (fun hats 4) |
| `hat_horns`, `hat_horns_ram` | Horns | Devil pair or curling ram pair | **BUILT** (fun hats 4) |
| `hat_halo` | Halo | Floats above the head, bobbing gently | **BUILT** (fun hats 2) |
| `hat_brain` | Exposed brain | Cartoon brain on top of the head, comic not gory | **BUILT** (fun hats 4) |

## 0. How to read this

**Photo references** are `B<batch>-<index>` (1-based line in `batch1..4.txt`). Index of what each photo is:

| Ref | What it shows |
|---|---|
| B1-1 | Big 90s hip hop crew photo: bucket/fedora/bowler/snapback hats, gold medallions, stripe tracksuits, silk shirts, boombox, camcorder, squat pose |
| B1-2 | Man, black bowler, wrap shades, black graphic tee, chain, MPC-style sampler on shoulder |
| B1-3 | Cropped grey cable-knit, olive wide trousers, thick belt, white cat-eye shades, bucket bag, silver sneakers |
| B1-4 | Yellow plaid cropped blazer, long denim skirt with slit, denim boots, yellow baguette bag, shaved head |
| B1-5 | Seven-person group on gold drape: orange/navy stripe track jacket, navy tracksuits, yellow rain shell, white/navy puffer, beanies, caps |
| B1-6 | Street scene: colour-block windbreaker, NY-style cap, distressed cargos, work boots; denim overalls over varsity jacket; flannel + graphic sweatshirt; puffer; payphone, boombox, bodega, graffiti |
| B1-7 | Girl at speaker mural: denim bucket hat, hoops, yellow tee, patched denim overalls with jogger cuffs, yellow/white sneakers |
| B1-8 | Orange crop tank, brown/cream varsity jacket worn off the shoulders, green belt, black two-tone wide jeans, hoops, nameplate chain |
| B1-9 | Striped rugby shirt under denim overalls, backwards striped cap/bandana, hoops, ID badge, camcorder, white platform sandals |
| B1-10 | Brown sweatshirt, cream carpenter overalls gathered at ankle, tan work boots, long cross chain, black bob |
| B1-11 | Orange sleeveless puffer vest over cropped zip top, huge-pocket carpenter jeans, white high-tops, braids, nameplate chain |
| B1-12 | Harajuku: green polka-dot oversized shirt, graphic shorts, crochet beanie, pigtails, retro runners, pouch, bicycles |
| B1-13 | Oversized navy field jacket, patterned open-collar shirt, baggy cargo trousers, black leather shoes |
| B1-14 | Four-man 90s ad: colour-block puffers, half-zip anorak pullover, leather racing jacket, baggy jeans, white sneakers |
| B1-15 | Olive flat cap, suede boxy jacket, orange shirt, white tee, huge pleated olive trousers, chunky white sneakers, leaning on rail, skateboard |
| B1-16 | Tie-dye long-sleeve, yellow/green tiger-print baggy pants, chunky grey sneakers, wispy bleached braids, choker, plastic bag |
| B1-17 | Green 5-panel cap, round glasses, cartoon-kid graphic tee, black cardigan, cream wide pleated trousers, black leather shoes |
| B1-18 | Bleached hair, red round shades, plaid shirt under multi-panel nylon vest, neon moto pants, white socks, chunky derby shoes |
| B1-19 | Blue shaggy hair, red duffle coat with toggles, cow-print strap bag, rolled jeans, lace-up boots with strap, squat on kerb |
| B1-20 | White beanie, red/grey chevron hooded windbreaker, belt, light baggy ripped jeans, red/white sneakers |
| B2-1 | Three gothic-Harajuku girls: faux-fur long coat with tulle, tartan jacket+skirt, mauve shrug + navy pinafore, platform shoes |
| B2-2 | Red zip track jacket with patches, grey beanie, wide light jeans, white socks, black/white sneakers, sitting on a step |
| B2-3 | "Monotone" mag page: black bucket hat, white long shirt, black scarf, big backpack, black/grey side-stripe track pants, chunky high-tops |
| B2-4 | White/blue 5-panel cap, white graphic tee over white long-sleeve (one striped sleeve), white crossbody strap, grey cargo parachute pants with beaded chain |
| B2-5 | Thrift store: black beret with check band, denim/green varsity jacket, khaki work shirt, light cuffed jeans, skate shoes, red socks |
| B2-6 | Close-up: green polka-dot beanie, headphones with ribbon decoration, dotted tee with stripe + arrow graphic, green mesh sleeve, vending machines |
| B2-7 | Turquoise turtleneck, black mini skirt, glossy over-knee boots, tiny round shades, leaning on small red car |
| B2-8 | Pink bob wig, purple leopard top, gold lace pencil skirt, red tights, ankle-strap platform boots; partner in white tee + shiny orange nylon shorts |
| B2-9 | Green/navy colour-block windbreaker over graphic tee, straight cuffed jeans, white retro sneakers |
| B2-10 | 2006 nerd/emo: navy striped polo over grey long-sleeve, khaki cargos, pin-covered messenger bag, glasses, high-top canvas shoes |
| B2-11 | Five-man 90s boy band: denim jacket, red jersey tee + beanie, jacquard sweater, striped sweater, black SS turtleneck, silver parachute pants, cross chains |
| B2-12 | Olive corduroy overshirt-jacket with purple lining, striped graphic tee, light jeans, chain pendants, leather wristbands, glasses |
| B2-13 | Maroon beanie, olive field parka, denim frog-button shirt, wide pinstripe workwear pants, grey runners |
| B2-14 | Two chunky knit sweaters (jacquard / navy with stripes), cropped light jeans, 8-eye black boots with white laces, chains, small pouch |
| B2-15 | Red/white/blue hooded windbreaker, skull graphic tee, purple shell pants, black high-tops, mullet |
| B2-16 | White graphic tee, brown corduroy tapered trousers, checker socks, white high-tops; brown cord trucker jacket, light jeans, 8-eye boots |
| B2-17 | Navy pocket tee over white thermal long-sleeve, studded belt, black baggy jeans, narrow shades |
| B2-18 | 2006 nerd: navy tee with grey sleeve stripes + comic-hero print, headphones on neck, pin-covered messenger bag, khaki cargos, navy high-tops |
| B3-1 | 90s anime girl: purple bob, choker, star earrings, cream tee with ringed-planet print, purple jacket off shoulders, gold-buckle belt, lilac trousers |
| B3-2 | Visual-kei: red/black horned cap, oversized 23-number tee, red tartan wide skirt, striped socks, white/black creepers, heart pendant, doll bag, rainbow wristbands |
| B3-3 | Black kawaii-print tee, black arm warmers, pastel plaid pleated mini, heart-lock chain, tote |
| B3-4 | Vintage store: black durag, red/blue patchwork flannel over bunny-print tee, cuffed jeans with patch, round-buckle belt, red hi-top sneakers |
| B3-5 | Yellow beanie, colour-block chore jacket with cord collar, cream turtleneck, black pleated wide trousers + wallet chain, white socks, derby shoes, lowrider |
| B3-6 | Purple cat-print fitted tee over striped long-sleeve turtleneck, bootcut faded jeans, pink heart earrings, chunky skate sneakers |
| B3-7 | Fitted navy text tee, chunky patchwork cardigan, khaki cargos with contrast stitching, double-row studded belt, hobo bag, low canvas sneakers, round glasses |
| B3-8 | Punk-ish: oversized leather biker jacket, burgundy cardigan, purple plaid mini, concho belt, lace tights, red lace-up boots, chains |
| B3-9 | Red cable sweater-vest over white long-sleeve with frill collar, check wide trousers, white sneakers, long curls |
| B3-10 | Oversized olive field jacket, pink/purple striped knit tee, jeans |
| B3-11 | Blue numbered football jersey over white long-sleeve, fuzzy blue head wrap, baggy dark jeans |
| B3-12 | Brown striped oversized sweater, wide light jeans, black chunky Mary-Janes, ponytail + bangs, glasses, boot shelf behind |
| B3-13 | Park group shot: logo-style tees, red overshirt, crest sweatshirt, white trousers, colour-block hooded jacket, baggy jeans, patterned knit vest, backwards cap |
| B3-14 | Preppy: red sweater vest over pinstripe oxford, red tartan pleated mini, black knee socks, red headband, backpack, thermos |
| B3-15 | Flat-lay "90s": white scoop crop tank, brown plaid flannel, cuffed high-waist denim shorts, black belt with silver buckle, satin scrunchie, black 10-eye boots |
| B3-16 | Lavender washed oversized tee with psychedelic print, pink corduroy wide cargos, layered silver chains, slicked bun |
| B3-17 | Streetwear crew of eight: hooded puffer, script sweatshirt, teal/navy anorak, knit long cardigan, colour-block windbreaker, denim shirt-jacket, overshirt + hoodie, beanies |
| B3-18 | Black bandeau tube top, sage low-rise cargo parachute pants, white sneakers with dark stripes, long wavy hair, gold pendant |
| B4-1 | STYLE TARGET: faceted low-poly anime girl: long pink twin tails with teal bows, cream chunky sweater, mint pleated mini skirt |
| B4-2 | STYLE TARGET: PS1/PS2-era low-poly girl: long side-lock grey hair, oversized black hoodie/jacket with one sleeve dangling, red striped tie, white skirt, thin long legs, white sneakers, white waist bag, green handheld console |
| B4-3 | Room scene: black oversized graphic hoodie, black baggy jeans, long red-dyed hair, bed, posters (smoking omitted from the catalogue) |

Body-type codes: **S** = slim (Juno), **L** = tall and lean (Kei), **K** = chunky kid (Bo). Every existing top/bottom/shoe was measured on one body, so each new item needs per-body shapes (see build order, tech needs).
Priority: **A** iconic/high reuse, **B**, **C** one-off. Difficulty at ~100-300 triangles: **E**asy, **M**edium, **H**ard (with why).
Budgets (from `FacetBudget`): hair 200, top 290, bottom 260, shoes 150 triangles; whole model 500-900. Accessories have no slot budget yet: assume 30-80 tris each, 150 for hats with brims and bags.

Notes on style targets (B4-1, B4-2) that shape every item below:
- Faceted, flat-shaded planes; big shapes, no small detail geometry. Hair is chunky ribbons/slabs, tails are long tapering prisms. Oversized tops with big sleeve cylinders; skirts are a stack of flat pleat wedges (about 8-10 around, 2 tris each).
- Proportions: big head, long thin legs, tiny feet in chunky white sneakers. Keep clothes oversized on top, tiny on bottom (mini skirts, long socks) to echo this.
- Detail lives in the painted 128x128 page: stripes, plaid, prints, stitching, folds are painted, not modelled.

---

## 1. Style families and palettes

| # | Family | Photos | Idea | Palette (name hex) |
|---|---|---|---|---|
| 1 | **90s East Coast hip hop** | B1-1, 2, 5, 6, 7, 8, 9, 10, 11, 14, B3-13 | Baggy everything, gold chains, bucket hats and caps, colour-block puffers/windbreakers, tracksuits, overalls, work boots, boombox. | Brick `#9C4A3A`, Gold `#D8A83A`, Navy `#1F2B5A`, Royal `#2F5FC4`, Tangerine `#F07A25`, Cream `#F1E6CF`, Hunter `#1F6B52`, Denim `#4A6FA5`, Timber `#C69A58`, Signal red `#D02A2A` |
| 2 | **Japanese street / Ura-Harajuku** | B1-12, 13, 15, 16, 17, 18, B2-3, 4, 5, 13, B3-17 | Layered, oversized, mixed prints, work/military pieces, chunky shoes, odd colour pops, bags and keychains. | Olive `#5E6B3A`, Rust `#B8602E`, Ink `#222B3A`, Bone `#E9E3D2`, Neon lime `#C6F43A`, Dot pink `#E8527A`, Seafoam `#7FC8A9`, Storm grey `#8D93A0` |
| 3 | **Gothic Lolita / visual kei / punk** | B2-1, 2-8 (partly), B3-2, 8 | Black + tartan, platform creepers, chains, pale skin, heavy liner, big hair, lace/tulle, doll bags. | Black `#16131A`, Tartan red `#B0222E`, Bottle green `#1F4F3F`, Blood red `#7A1020`, Lace cream `#EADFCB`, Violet `#5A3B82`, Heart pink `#F27AA8`, Silver `#BFC3CC` |
| 4 | **Y2K / 90s boy band** | B2-11, 7, 8, 15, B1-14, B3-18 | Shiny silver/metallic baggy pants, chunky knits, turtlenecks, tiny shades, frosted tips, cross pendants. | Chrome `#C9CDD6`, Electric blue `#2A5BD7`, Ice blue `#9CC7E8`, Cobalt navy `#1A2550`, Hot pink `#F04C9B`, Grape `#6F2DA8`, Lemon `#F6E34A`, Jet `#0E0E12` |
| 5 | **2000s emo / nerd** | B2-10, 18, 17, B3-7 | Polos and band-style tees, hoodies, cargos, canvas high-tops, glasses, pin-covered messenger bags, studded belts. | Khaki `#A98A4B`, Army green `#4C5A3C`, Navy `#1B2442`, Chuck white `#EDE9DC`, Skinny-jean black `#1B1B20`, Pin red `#C0282D`, Slate `#6B7280`, Cord tan `#8A6A44` |
| 6 | **Grunge / indie / thrift** | B2-12, 16, B3-4, 6, 8, 10, 12, 15, B4-3 | Flannel, cardigans, corduroy, washed tees, faded jeans, boots, layering of tees over long sleeves. | Flannel brown `#5B3A29`, Tan `#BFA27A`, Moss `#6C7A45`, Wash-denim `#8CA6C2`, Washed lavender `#9AA0D6`, Wine `#7A2535`, Mustard `#C9962E`, Charcoal `#3A3B40` |
| 7 | **Preppy 90s** | B3-9, 14, B1-17 | Sweater vests, oxford shirts, tartan pleated minis, knee socks, headbands, loafers. | Apple red `#C42B2B`, Oxford white `#F3F1EA`, Pinstripe blue `#B9C6E4`, Collegiate navy `#1D2A4F`, Camel `#B8895A`, Houndstooth brown `#7A4A33` |
| 8 | **Streetwear crews** | B3-17, B1-6, B1-18, B3-4 | Mixed-era hoodies, anoraks, puffers, beanies, denim shirt-jackets, sneakers, group poses. | Anorak teal `#1F7E86`, Navy `#1B2A4A`, Warm grey `#9A9A96`, Red `#D23B2E`, Denim light `#A9C3DD`, Black `#101012`, Sand `#C8B896` |
| 9 | **90s anime look** | B3-1, B3-3, B4-1 | Soft pastels and cel-shaded purples; big tees with a motif, jacket off the shoulders, chokers, star earrings, pleated minis. | Dusk violet `#7E4FB0`, Lilac `#B9A2DD`, Butter `#F3E6B0`, Gold `#D9A93C`, Sakura pink `#F2A6C0`, Mint `#9FD8C0`, Night `#2A1E45` |
| 10 | **Workwear / military-surplus** | B1-10, 13, B2-13, B3-10, B1-15 | Field jackets, carpenter overalls, work boots, cargos, suede and corduroy. | Olive drab `#4F5A38`, Duck cream `#E8DCC0`, Work-boot tan `#C69A58`, Indigo `#2B3A67`, Chore brown `#6B4A2B`, Ticking stripe `#4B5563` |

The creator's palette channels already map: `top`, `accent`, `under`, `bottom`, `shoe`, `sole`, `sock`, `hair`. Each item below names the channels it should use.

---

## 2. Item catalogue by slot

Column key: **Build** = silhouette, fit, construction details that must read at low poly. **Look** = material/texture notes, colourways seen -> suggested original colourways, print (original). **Layer/fit** = what it goes over/under and body types. **P/D** = priority and difficulty.

### 2.1 Hair (slot `hair`; budget 200 triangles)

Hair must clear the shoulders for long styles (tech need T4). Colours seen: black, jet-blue-black, brown, chestnut, auburn, strawberry-blond, bleached blond, platinum, pink, bright blue, red-wine, grey-silver, orange-pink. Suggested palette channel set: `hair`, `hairShade`, `hairLight`; optional `accent` for streaks (the bucket hat style already uses `accent`).

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `hair_blunt_bob_bangs` | Blunt bob with fringe | B1-10, B3-1, B2-8 (pink), B4-2 | Chin-to-jaw length, straight sides that hug the head, flat horizontal fringe at brow, slight flick at the ends. Bangs cover brow. Four-sided wedge cap + 6-8 fringe/side slabs. | Black `#1B1620`, pink wig `#F27AA8`, silver `#C9CCD4`. Painted gloss band. | Under hats only if brim is small; all bodies | A / E |
| `hair_long_straight_center` | Long straight, centre part | B3-3, B3-11, B3-18 (wavy variant), B1-8, B4-3 | Falls past shoulder blades in two curtains; part line painted on scalp. Back panel + two front panels, bevelled ends. Must sit OUTSIDE the shoulders of top meshes. | Black `#16131A`, wine red `#7A2535` (B4-3), chestnut `#5B3A29`, blond `#E0C27A` | Fits all; hoods and big collars cover the back panel | A / M (clearance) |
| `hair_long_wavy_side` | Long wavy, side/centre part | B1-3, B1-8, B3-18, B3-6 | Same base as above, but outline broken with 3-4 wave steps per side (zig-zag edges), volume at ear level. | Brunette `#5A3A28`, honey `#C79A55`, black. | Fits all | A / M |
| `hair_long_blunt_bangs` | Long hair with full blunt bangs | B3-7, B3-6, B3-14, B3-12 | Long straight panels + full-width fringe over the brow; cheeks framed by short side pieces. | Brown `#5C4033`, blond `#E4C77D` | All | A / M |
| `hair_curly_long` | Long loose curls | B3-9 | Big spiral clusters: 6-8 chunky "sausage" prisms hanging to mid-chest, volume wider than skull. | Strawberry blond `#C98A4B` | All; widest hair, check shoulder clearance | B / H (silhouette needs many tris) |
| `hair_curly_pigtail_bangs` | Curly twin puffs with bangs | B2-1 (left girl, mid girl bob), B1-11 (braids partial) | Two big rounded tufts at ears, short curly fringe; mid-girl variant: curly bob helmet with a bow. | Auburn `#6E3B25`, near-black `#1E1519` | S/L; sits under bow/hat | B / M |
| `hair_twin_tails_long` | Long twin tails (anime) | B4-1, B2-1 (right girl low straight pigtails), B3-1-style | Two tails from high pigtail ties; tapering prism strips with 2-3 kinks reaching waist/hip; ties painted as accent bands, optional bow accessory (see 2.4). Style target B4-1: chunky faceted ribbons, ~14 tris per tail. | Sakura pink `#F2A6C0`, black, brown | Tails must not cut through backpack straps/hoods (T4 clearance) | A / M |
| `hair_pigtails_short_pink` | Short bunches, coloured | B1-12 | Two short pigtails hanging from under a beanie, each ~chin length, thin. | Orange-pink `#F08A6A` | Under crochet beanie | C / E |
| `hair_braids_small_long` | Long small braids | B1-11, B1-16 | Many thin braids from centre part falling past chest; modelled as 6-8 slim prisms with painted braid texture. B1-16 variant: wispy bleached strands + a pulled-back top (painted strands). | Black `#1A1516`, bleached `#E8E0C8` | All | B / M |
| `hair_shaggy_blue_short` | Choppy shaggy (dyed) | B1-19 | Short messy crown with long jagged fringe, side pieces over ears, spiky tips; 12-16 spikes of 1-2 tris. | Electric blue `#2A55D8`, also any dye | S/L; under beanies | B / M |
| `hair_messy_short_swoop` | Short messy, swept fringe | B1-13, B2-10, B2-17, B2-18 | Crown mass + fringe swept to one side, ear-length sides, a few loose tufts. | Dark brown `#2B1F1A`, ginger `#A8643A` | L/K | A / E |
| `hair_mid_wavy_men` | Mid-length wavy, centre/side | B2-12, B1-15, B2-5 (under beret) | Ear-to-chin, wavy ends, parted; works under flat cap (hair flips out below the cap edge). | Chestnut `#5B3A2A` | L | A / M |
| `hair_wolf_mullet` | Mullet | B2-15 | Short top/sides, long back panel to the collar bone; fringe small. | Black `#1E1A1C` | L | C / E |
| `hair_buzz_shaved` | Shaved / buzz | B1-4, B1-1 (several) | Skull-tight shell painted with fade, no geometry beyond the head. | Black stubble | All | A / E |
| `hair_short_curly_top` | Short curly / high-top | B1-1 (left), B3-8 | Flat-top box or soft curly cap: slightly larger than skull with step edges. | Black `#161214`, blond curl `#D7B25E` | All | B / E |
| `hair_blond_swoop_frosted` | Boy-band swoop, frosted tips | B2-11 | Front swept up/back with bleached tips, short sides; painted light tips. | Blond `#E8D08A` + tips `#F6EBC0` | L | B / E |
| `hair_slick_side_part` | Slick side part | B2-11, B1-1 | Smooth cap with painted part; gel highlight band. | Black, brown | L/K | B / E |
| `hair_spiky_short` | Short spiky / gelled | B2-8 (partner), B2-10 | 10-14 small spikes radiating from crown, painted wet highlights. | Black `#15121A`, brown | All | B / E |
| `hair_bleached_short_crop` | Bleached short crop | B1-14, B1-18 (longer shaggy variant) | Close cut with textured top; the B1-18 variant is long shaggy mid-length (to chin). | Bleach `#F1E4A8`, platinum | L | B / E |
| `hair_ponytail_bangs` | High ponytail, short bangs | B3-12, B2-7-ish | Crown cap + ponytail prism (kicks out from tie), thin bangs. | Black-brown `#2A1E1D` | S | B / E |
| `hair_bun_slick_center` | Slicked centre part with bun | B3-16 | Smooth cap, painted centre part, small ball bun at the nape/top. | Dark brown `#2B1D1B` | All | C / E |
| `hair_visual_kei_layered` | Layered blond with long front strands, black underlayer | B3-2 | Choppy layers, two long strands to the chest, dark underside painted; wears cap with horns (see 2.2). | Blond `#E8D27C` over black | L | C / M |
| `hair_anime_long_sidelocks` | Long hair with sidelocks, short back | B4-2 | Style target: hair is a chunky helmet with two long tapered sidelocks hanging in front of the shoulders, shaggy fringe. | Silver-blond `#C8C4B8` | S; sidelocks must clear hood/collar | B / M |

Hair colour sets (offer all hair styles): natural (black, dark brown, brown, chestnut, honey blond), dyed (blue, pink, wine red, orange-pink, bleach/platinum, silver grey, lavender). Streaks/tips use `hairLight` or `accent`.

### 2.2 Headwear (slot `head`; 40-120 tris each)

Caps need a "worn backwards" flag and a "brim up/down" tilt where noted. Hair interplay: each hat declares which hairs it "hides" (like `bucketHat` already does with tufts).

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `hat_bucket_soft` **(researched)** **BUILT** | Soft bucket hat | B1-1 (red), B1-7 (denim), B2-3 (black), B1-6 | Six-panel crown, low (about 0.4 head), brim ~0.25 head wide all round, sloping down; unstructured so the brim droops 10-20 degrees; two eyelets each side (painted). Existing `bucketHat` can be the base. | Denim `#6C8EBF` with white patch; black `#15151A` with silver pin dots; red `#C73A32`. | Over hair tufts/bobs. S/L/K. | A / E |
| `hat_snapback_flat` **BUILT** | Flat-brim snapback | B1-1, B1-6, B1-14, B1-5, B3-13 | Structured high front panel, flat/slightly curved wide brim, plastic snap strap at the back (painted). Option: backwards. Brim 0.3 head. | Wool/twill; red `#CF3030`, navy `#1D2A4F`, blue/orange. Embroidery = original: "crown + star" badge. | Over short hair/braids. | A / E |
| `hat_dad_curved` | Curved-brim dad cap | B1-5, B1-14 (blue), B3-13 | Soft unstructured crown, strongly curved brim, strap/buckle back. | Faded navy `#27335F`, red brim `#B83030`. | | B / E |
| `hat_trucker_5panel` | Mesh trucker / 5-panel cap | B2-4, B1-17 | Foam front panel (white/blue) + mesh back, curved brim, snap back; B1-17 variant: flat-top camp-style 5-panel with short brim, green. | Panel `#F4F4F0` with blue brim `#2B6FD6`; green `#3F8F58` + navy brim. Print: original "wave and sun" badge. | | B / E |
| `hat_flat_cap_8panel` **(researched)** | Flat / newsboy cap | B1-15 | Eight wedge panels meeting at a top button, fuller soft crown pulled forward, short stiff peak, sits slightly tilted. Olive wool. | Olive `#5A6334` wool; also camel, grey herringbone. | Hair flips out under edge (mid hair). | B / M (round crown) |
| `hat_beret_banded` | Beret with check band | B2-5 | Flat disc crown, overhang on one side, tiny stalk, painted check band at the edge. | Black `#18181C` + grey check band. | | B / E |
| `hat_beanie_cuff` **BUILT** | Cuffed knit beanie | B1-20 (white), B2-13 (maroon, short), B3-5 (yellow), B3-17 (black, grey), B1-5 (black), B2-2 (grey) | Skull-hugging dome + folded cuff ring (separate band 8-10 tris); two heights (short "docker" and long). Painted rib lines. | White `#EDEDEA`, maroon `#7E1F2E`, yellow `#F1C21B`, black, grey `#8F949B`. | S/L/K. Hides hair top, hair flares at edge. | A / E |
| `hat_beanie_pattern_slouch` | Crochet/pattern slouchy beanie | B1-12 (green/white crochet), B2-6 (lime with pink dots) | Taller dome that slumps back a bit; painted pattern: crochet blocks, polka dots. | Lime `#8EDB4A` + pink dots `#F0527F`; mint/white crochet. | Pigtails/ties hang below | B / E |
| `hat_wrap_fuzzy` | Fuzzy head wrap | B3-11 | Chunky fabric wrap, wide band + knot at the front; blue textured. | Cobalt mixed `#2D55B8` | Long straight hair below | C / M |
| `hat_durag_bandana` | Durag / bandana cap | B3-4 (black durag with long tails), B1-9 (striped cap tied back) | Smooth cap hugging skull with a seam line and two ties/tail flaps at the back; B1-9 variant is a folded striped band at the brow. | Black `#16161A`; navy/white stripe `#1F2F5E` + `#F0F0F0`. | Hair hidden | B / E |
| `hat_fedora_band` | Fedora | B1-1 (white, tan, black) | Pinched crown with dent, 0.3 head brim, ribbon band; brim down in front. | Black `#16161A`, cream `#EAE2C8`, mustard `#C9962E`. | | B / M |
| `hat_bowler` | Bowler / derby | B1-1, B1-2 | Rounded hard crown, small upturned brim edge (0.12 head), ribbon band. | Black, charcoal. | | B / E |
| `hat_horned_cap_flat` | Flat-brim cap with horns | B3-2 | Red/black snapback with two small devil horns on top and a glossy black brim. | Red `#D32F2F` + black. Original: tiny stitched "bat" badge. | Pairs with visual kei hair | C / M |
| `hat_headband_sport` | Sweat/regular headband | B3-14, B1-1 (wrap) | Thin band over hair at the forehead, 8 tris. | Red `#C42B2B`, white | | B / E |
| `hat_hood_up` | Hood up | B4-3, B3-17, B1-6 | Hood is part of the top (see 2.5); the head slot can show "hood up" variant of hooded tops. | Same as top. | Needs top with a hood mesh. | A / M |
| `hat_hair_clip` | Hair clips and bows | B1-10, B1-12, B3-... | Tiny clip (pink, 2 tris), ribbon bow (6 tris) for tails (B4-1 teal bows). | Pink `#F27AA8`, teal `#4FB8A8`. | | A / E |
| `hat_scrunchie` | Satin scrunchie | B3-15 | Torus ring, 12 tris; sits at a ponytail/wrist. | Cream `#EBCFB4` | Wrist slot alternative | B / E |
| `hat_headphones_decor` | Headphones with ribbon trim | B2-6 | Thin band over head, ear cup + decorations (small bow/flowers) painted pink. | Black + pink ribbon | Over hair; cord painted | B / M |

### 2.3 Eyewear and face (slot `face`; 20-60 tris)

Lenses are flat quads with painted frame and gloss; no transparency (the engine has no depth buffer); paint lens as tinted fill with a lighter diagonal highlight.

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `face_wrap_shades` | Wide wrap shades | B1-2, B1-1 | Wide rectangular lenses, thick top bar, arms to ears. | Black with dark gradient lens. | | A / E |
| `face_round_wire` | Thin round wire glasses | B1-17, B2-12, B3-12 | Round, 0.18 head, metal frame lines. | Gold `#C9A24A`, silver; clear lens. | | A / E |
| `face_thick_rect` | Thick black rectangular glasses | B2-10, B2-18, B3-7 (round-ish) | Chunky frame, 0.07 thick; nerd look. | Black `#111113` | | A / E |
| `face_tiny_round_tint` | Tiny round tinted shades | B2-7, B3-5, B1-14 | Small round lenses, thin frame; tint amber/purple. | Purple `#6B3FA0`, amber `#D49A3A` | | A / E |
| `face_narrow_rect_y2k` | Narrow rectangle Y2K shades | B2-17 | Short thin horizontal lenses, silver rim. | Smoke lens, silver frame | | B / E |
| `face_cat_eye_white` | White cat-eye shades | B1-3 | Angular upswept frame, small lenses. | White frame, grey lens | | B / E |
| `face_bold_rect_color` | Chunky coloured rectangular shades | B1-4 | Thick yellow rectangular frame, clear lens. | Yellow `#F3D133` | | B / E |
| `face_round_red_tint` | Round red-tint shades | B1-18 | Round lenses with red tint, teal arms. | Red lens `#D93A4B` | | B / E |
| `face_aviator` | Aviators | B1-1 | Teardrop lenses + double bridge. | Gold frame, brown lens | | B / E |
| `face_earring_hoops` | Hoop earrings | B1-7, B1-8, B1-9 | Ring, 6-8 tris, diameter 0.18 head. | Gold `#D8A83A`; large size variant. | Hair must not cover | A / E |
| `face_earring_star` | Dangling star earrings | B3-1 | Small chain + 4-point star quad. | Silver | | C / E |
| `face_earring_heart` | Heart earrings | B3-6 | Pink heart quads. | Pink `#F27AA8` | | C / E |
| `face_makeup_dark_lip` | Dark lip and heavy liner | B1-10, B2-8, B3-8 | Painted on the face page (lip colour/eye shadow channel). | Wine `#6A1B2F`, black liner | A paint layer, not mesh | B / E |
| `face_tattoos` | Arm/neck tattoo decals | B1-2 | Painted on arm skin page; original small designs (flower, banner). | Black ink | Decal on skin | C / E |

#### Accessories library, batch A1: glasses (**BUILT**)

Source: the owner's accessories references (`REFERENCE_INBOX.md`, 80s/90s accessories). `wardrobe/glasses.dart` (`glassesParts`), all in the `face` slot. Sheets: `apps/puppet_stage/tool/accessory_sheet_test.dart` (`NAME=A1`).

Tech done: the **gear page** (`Tex.gearPage`, 64 texels square, made only for a character that wears something on it: the body page is full, and a character without glasses is byte for byte as before), `AccessoryPart.gear`, the `gear` piece (depth bias over the face, under hair and hats; its own material in the .glb), colour channels `frame`, `frame2`, `lens`, `lens2`, `frameMetal` (`FacetPalette.gear`). Glasses are sized from the wearer's own eyes, so they fit every eye style and head. Clear glasses are open frames (nothing see-through: no depth buffer); shades and novelty lenses are painted.

| id | Glasses | Triangles (on Juno) | Colourways | Status |
|---|---|---|---|---|
| `face_round_wood` | Thick round wooden frames, thin metal bridge with rivets, striped wooden arms bent at the ear (the owner's three-view reference) | 44 | Ebony / walnut arms, walnut / maple arms, bone / rosewood arms, matte black; frame, grain and metal are channels | **BUILT** (A1) |
| `face_flip_shades` | Round wire glasses, round shades flipped up on a top hinge | 56 | Black wire smoke, gold wire green, silver wire rose | **BUILT** (A1) |
| `face_spiral_nerd` | Swirl-lens nerd glasses | 28 | Sky blue, black, bubblegum | **BUILT** (A1) |
| `face_tiny_oval` | Tiny 90s oval shades, low on the nose (covers `face_tiny_round_tint`) | 28 | Silver smoke, gold rose, silver ice blue, gold amber | **BUILT** (A1) |
| `face_chunky_gold_arm` | Chunky flat-top shades, fat link-cut gold arms | 20 | Black / gold, crystal / gold, black / silver | **BUILT** (A1) |
| `face_soft_square_fade` | Oversized soft-square see-through frames, one colour fading to another, thin gold arms with coloured tips | 44 | Royal to aqua, plum to rose, smoke to clear | **BUILT** (A1) |
| `face_hex_tortoise` | Six-sided acetate frames, keyhole bridge, gold hinge pins | 44 | Tortoiseshell, black, clear honey | **BUILT** (A1) |
| `face_3d_paper` | Card anaglyph 3D glasses, hooked card arms | 14 | White or black card; red/cyan, red/blue, magenta/green, red/green lenses | **BUILT** (A1) |
| `face_3d_paper_stripe` | The same, our own slanted stripes | 14 | Blue and charcoal, red and white, black and yellow | **BUILT** (A1) |
| `face_3d_paper_stars` | The same, a starry print | 14 | Navy gold stars, black silver stars, purple pink stars | **BUILT** (A1) |
| `face_3d_rainbow` | Card glasses with holographic rainbow lenses | 14 | Black, white, hot pink | **BUILT** (A1) |
| `face_3d_shutter` | Chunky plastic shutter 3D visor with a cable | 22 | Black LCD green, grey amber, black ice blue | **BUILT** (A1) |

A6 (bags and belts) is built: see "A6: bags, belts, chains and leg straps (built)". Still queued, handed to the hair agent (2026-12-03): Shirts 3, Hair + clothes 4 clothes, Glasses 2, scarves, masks, mask prints, jackets, Hair 3 extras. (`street_jp` is built: see "Street JP (built)".) (A2 earrings and A3, the necklace system, are built: see below.)

#### Accessories library, batch A2: earrings (**BUILT**)

`wardrobe/earrings.dart` (`earringParts`), a new `ears` slot (a pair; budget 48 triangles), on the gear page (`Tex.earrings`). Sheets: `accessory_sheet_test.dart` with `NAME=A2` (close / ways / cast / bodies, and `A2_swing`: the drops on their springs as the head turns).

Hoops and drops are moving parts on springs (`FacetMover` with `gear: true`: on the gear page, drawn under the hair), one a lobe, out of step with each other; huggies, studs and cuffs are fixed. Each hangs from its ear's lobe (`earLobe`: the lowest point of that head's own ear, a little behind the jaw's corner; where the ear would be on a head drawn without ears), in a plane mostly fore and aft, turned out enough to show from in front (A2b: re-anchored after the owner's note; sheets `NAME=A2b`, with back views). Long hair covers them, as it would. Colourways: one faithful at most, the rest our own (lacquered and anodised metals, odd pairings).

| id | Earrings | Triangles | Moves | Status |
|---|---|---|---|---|
| `ear_bamboo_hoop` | Bamboo hoops (knotted cane all round) | 32 | spring | **BUILT** (A2) |
| `ear_bamboo_triangle` | Bamboo triangle hoops | 12 | spring | **BUILT** (A2) |
| `ear_big_hoop` | Big thin hoops (covers `face_earring_hoops`) | 40 | spring | **BUILT** (A2) |
| `ear_huggie` | Small huggie hoops | 24 | fixed | **BUILT** (A2) |
| `ear_drop_cassette` | Cassette tapes (label stripes, reels; no text) | 8 | spring | **BUILT** (A2) |
| `ear_drop_cube` | Colour-tile cubes (our own two-by-two tiles) | 28 | spring | **BUILT** (A2) |
| `ear_drop_bolt` | Lightning bolts | 18 | spring | **BUILT** (A2) |
| `ear_drop_skate` | Roller skates (boot, star, two wheels) | 42 | spring | **BUILT** (A2) |
| `ear_drop_peace` | Peace signs | 20 | spring | **BUILT** (A2) |
| `ear_critter_stud` | Critter studs (our own bug-eyed little critter) | 16 | fixed | **BUILT** (A2) |
| `ear_cuff` | Ear cuffs (two bands high on the rim) | 16 | fixed | **BUILT** (A2) |

#### Piercings: face styles that come with one (**BUILT**, batch P1)

The owner's design: piercings are not a system of their own. They are extra entries of the face part library's style lists (`face_parts.dart`: `mouthStyles`, `noseStyles`, `browStyles`), each a plain style with a piercing built in (`FaceFeature.piercing`, and `base` for the style it is drawn as). Any plain style takes any piercing of its kind as `"<style>+<piercing>"` (`cat+labret`, `wedge+bridgeBar`). The style then offers a material and colour: `FaceDesign.mouthJewel` / `noseJewel` / `browJewel` (a `Jewel`: `JewelMaterial` + colour; none: surgical steel). `plainMouthStyles` etc. are the lists without them (a random character keeps to those).

They are painted on the face picture, where the feature is: a lip's follow the mouth through every emotion, a brow's ride the brow as it lifts and frowns. A stud is a texel or two with a dark edge and a shadow, so it reads on any skin, clean and PS1. Sheets: `accessory_sheet_test.dart` with `NAME=P1` (`P1_styles`, `P1_moods`, `P1_materials`, `P1_cast`).

| Kind | Styles with a piercing |
|---|---|
| Mouth | `snakeBites`, `labret`, `sideSpikes`, `spiderBites`, `angelBites`, `medusa`, `lipRing`, `lipRings`; ready-made pairings `fang+lipRing`, `cat+medusa`, `flat+snakeBites` |
| Nose | `septumHorseshoe`, `septumRing`, `septumClicker`, `nostrilStud`, `nostrilHoop`, `nostrilStar` (star wire), `bridgeBar`; `button+septumRing`, `tick+nostrilHoop` |
| Brow (the character's left) | `browBarbell`, `browRing`, `browDouble`, `browSpikes`; `thick+browBarbell`, `tapered+browRing` |

Materials (`JewelMaterial`, shines in `wardrobe/materials.dart`): surgical steel, gold, rose gold, black steel; and in any colour: anodised titanium, glossy plastic, matte rubber (bright neon is just a colour), clear acrylic, enamel. Their tiles are built (M1, below).

#### M1 Material tiles — built

Plastic, rubber, acrylic and enamel are textures, not flat colours: each is a 16-texel grey tile cut from one of the owner's photos, with a six-step shine ramp measured from the same photo (its light and dark, taken on a coarse copy so grain is not counted as shine). Only these small derived tiles are in the repo (`wardrobe/material_tiles.g.dart`, written by `tool/material_tiles.dart <photo-game>/assets/textures`); the photos are not.

| Material | Source photo | Reads as |
|---|---|---|
| Glossy plastic | `b85_blueplastic` | smooth, faint mould grain, dark under side, one hard white glint |
| Matte rubber / silicone | `door_mat` | fine grain, a soft short ramp, no glint |
| Clear acrylic / glass | `g144_glass_shard` | glassy streaks, wide ramp, a soft broad highlight; a clear stud shows the skin through its middle |
| Enamel | `subway_tile` | glazed and even, deep under side, a soft glaze highlight; an enamel stud is a coloured centre in a steel rim |

Each tints to any colour. API (`facet.dart`): `materialTexel(material, colour, x, y)` (the tile, repeating), `materialShine(material, colour, t)` (the ramp, with the glint), `materialHasTile`, `jewelShine`. Metals keep their painted ramps. Used so far by the piercings; A4 to A6 use them for the jelly watch, slap bracelets, plastic rings and claw clips. Sheets: `accessory_sheet_test.dart` with `NAME=M1` (`M1_tiles`: tile, ramp and a ball at two sizes in five colours; `M1_materials`: the piercings in each).


#### A4 Wrists and rings — built

`wardrobe/wrists.dart`. Both are on the gear page (`Tex.wrists`, `Tex.rings`), so a character without them is as before. Bracelets are bands of facets round the forearm just above the hand, sized from the arm as it is dressed (they ride over a cuff or a sleeve). Rings are a new accessory slot, `PartSlot.hands`: a strap across one finger of the mitt and a raised face on the back of the hand. Colour channels `wrist`, `wrist2`, `wristMetal`, `ring`, `ring2`, `ringMetal`. The M1 tiles are used on the bigger pieces. Sheets: `accessory_sheet_test.dart` with `NAME=A4` (wrists) and `NAME=A4r` (rings).

| Id | Item | Build | Materials | Colourways |
|---|---|---|---|---|
| `wrist_slap` | Slap bracelet (right) | wide band | glossy plastic tile, zigzag and confetti | 6 |
| `wrist_beads` | Bead bracelets (three left, one right) | bands of painted beads | plastic and clear acrylic beads, enamel tile beads | 5 |
| `wrist_spiked_cuff` | Spiked cuffs (both) | strap + five cone spikes each | rubber-grain strap, metal spikes (any colour) | 5 |
| `wrist_pyramid_cuff` | Pyramid-stud cuff (left) | wide strap, two rows of studs | strap, metal studs | 5 |
| `wrist_jelly_watch` | Jelly digital watch (left) | strap + case with an LCD face | clear acrylic strap with glitter, plastic case | 6 |
| `wrist_bangles` | Bangles (right) | three loose tilted hoops | enamel, candy-striped plastic, metal | 5 |
| `wrist_jelly_bands` | Jelly bands (four left, two right) | thin rings | matte rubber | 5 |
| `wrist_friendship` | Friendship bracelet (left) | band | knotted thread chevrons | 5 |
| `ring_mood` | Mood ring | domed stone | enamel, colour drifting across | 5 |
| `ring_swirl` | Two-drop swirl ring | round face | two colours | 5 |
| `ring_eyeball` | Eyeball ring | tall face | enamel white, any iris | 5 |
| `ring_smiley` | Smiley ring | round face | glossy plastic | 5 |
| `ring_signet` | Signet ring | flat face, a star cut in | metal, enamel ground | 5 |
| `ring_chunky` | Chunky plastic rings (two right, one left) | faceted blocks | clear acrylic | 5 |
| `ring_smiley_eyeball` | Smiley and eyeball rings (one each hand) | as above | as above | 4 |

Colourways are our own (one plain black-and-silver at most per item). Budgets: a wrist item up to 48 triangles (stacks 64 to 72), rings 48.

#### A5 Hair accessories — built

`wardrobe/clips.dart`, `hairClipParts`. Worn in the head slot (in place of a hat), painted in the hat's corner of the body page, colours on the hat's channels (`hat`, `hatAccent`, `hatTrim`). A clip sits on the hair itself, whatever the style: the hair is built once to find its surface along a line from the middle of the head. Sheets: `accessory_sheet_test.dart` with `NAME=A5`.

| Id | Item | Build | Materials | Colourways |
|---|---|---|---|---|
| `clip_butterflies` | Butterfly clips | six across the front of the hair, wings up | clear acrylic, three colours | 6 |
| `clip_scrunchie` | Scrunchie | a gathered ring high at the back (best with a tail or a bun) | printed cloth | 6 |
| `clip_claw` | Claw clip | two jaws with teeth and squeeze tabs, back of the head | tortoiseshell acrylic (and five shells of our own) | 6 |
| `band_printed` | Printed 80s headband | band round the head, low at the back; hair in its way is tucked under | stretch cloth, our own triangle-and-squiggle print | 6 |
| `band_padded` | Padded headband | padded arc ear to ear, lying on the hair | satin (enamel tile), plain or polka dots | 6 |
| `clip_bobby_pins` | Bobby pins | two crossed on the left, three in a row on the right | metal or lacquer | 5 |
| `clip_bats` | Bat clips | a cut bat each side | enamel | 5 |
| `clip_skulls` | Skull clips | a cut skull each side | enamel | 5 |
| `clip_snaps` | Snap clips | three left, two right | enamel, three colours | 5 |

Known limits: on very big hair (an afro) a band sinks into it; the scrunchie sits where a high tail is tied and does not move a tail to it.

#### Accessories library, batch A3: the necklace system (**BUILT**)

`necklace.dart` (the data: `Necklace`, `NecklaceChain`, `NecklaceLength`, `NecklaceMetal`) and `wardrobe/necklaces.dart` (building, painting, pendants, ready-made parts). Sheets: `accessory_sheet_test.dart` with `NAME=A3` (`A3_system`, `A3_pendants`, `A3_pictures`, `A3_layers`, plus the usual close / ways / cast / bodies).

A character's own necklaces are a list on the design (`CharacterDesign.necklaces`, JSON `necklaces`), up to 5, worn as the part `neck_necklaces` in the neck slot. Each one is:

| Choice | Values |
|---|---|
| Chain | Cuban, rope, ball (with a capsule clasp at the nape), cable, box; and the choker kinds: cowrie shells, tattoo lattice, bead flowers, studded strap, spiked strap (real spikes), plain strap |
| Thickness | a slider, 0 fine .. 1 huge |
| Length | choker, collar bone, mid chest, long (two of one length step down the chest: that is the layering) |
| Metal | gold, silver, brass, gunmetal (the Metal Lab's ramps), copper, rose gold (the lab's steps in their colour); and finishes beyond the plain metals: oil slick, black chrome, pearl, anodised hot pink / electric blue / acid lime |
| Pendant's metal | the chain's, or its own (`pendantMetal`) |
| Pendant | none, or any of the pendants below, on any chain |
| Colour | a strap's / beads' colour, a pendant's enamel, lacquer, stone or plastic |

Pendants (`necklacePendants`): `dog_tags` (a pair, stamped dots, no letters), `peace`, `kanji_ai` 愛, `kanji_yume` 夢, `kanji_chikara` 力, `kanji_ryu` 龍, `kanji_samurai` 侍 (drawn stroke by stroke, `kanjiStrokes`; engraved plates, or lacquer with the sign in metal when given a colour), `big_star` (our own big pendant: a stone-set star), `smiley`, `heart_lock`, `bat_heart` (bat wings and a heart lock, for a choker), `pacifier`.

Tech: on the gear page under the glasses (`Tex.necklaces`: three pendant pictures, three chain pictures; necklaces of one look share theirs, so at most 3 different chains and 3 different pendants at once); links repeat at an even pitch along the chain; nothing see-through (gaps are painted dark, or skin under a choker's lattice); pendants are cut to their outline in facets. A longer chain lies further out on the shoulders. On a figure with no neck to speak of (Kei, Bo) a choker goes round the top of the collar. 16-34 triangles a chain, 106 for five fine ones.

Ready-made parts (neck slot; 5-6 colourways each, at most one of them the reference's: the rest are our own pairings of metal, second metal and colour, per the owner's colour rule): `neck_cuban_chain`, `neck_rope_chain`, `neck_ball_chain`, `neck_cable_chain`, `neck_box_chain`, `neck_ball_stack` (three chunky ball chains at the neck base), `neck_fine_five` (five fine chains stepped down the chest), `neck_layered_trio`, `neck_dog_tags`, `neck_peace`, `neck_kanji_ai` / `_yume` / `_chikara` / `_ryu` / `_samurai`, `neck_big_star`, `neck_smiley`, `neck_heart_lock`, `neck_pacifier`, `neck_choker_cowrie`, `neck_choker_tattoo`, `neck_choker_flower`, `neck_choker_studded`, `neck_choker_spiked`, `neck_choker_batwing`. All **BUILT** (A3). (`neck_gold_medallion` from Group 1 is unchanged, on the body page.)

### 2.4 Neck (slot `neck`; 20-80 tris)

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `neck_gold_medallion` **BUILT** | Thick gold chain with medallion | B1-1 (many), B1-5 | Chunky link ring around the neck draped to the chest, round medallion (0.15 head) hanging on it; 12-16 tris. Original medallion: a sun with a face. | Gold `#D8A83A` + highlight | Drapes over tops; clip to ring of torso | A / M (drape follows chest) |
| `neck_nameplate` | Nameplate chain | B1-8, B1-11 | Thin chain + wide plate (text block painted). | Gold; original name: "NOVA" / "RIO" etc. | | B / E |
| `neck_long_pendant_cross` | Long chain with cross | B1-10, B2-11, B3-8, B3-... | Long chain reaching sternum/belly, cross pendant. | Silver `#C0C4CC`, gold | | A / E |
| `neck_silver_links` | Silver link chain (single or layered) | B2-14, B3-16, B1-2 | Chain 8-10 tris, 2-3 layers at different lengths. | Silver | | A / E |
| `neck_choker` | Black choker | B3-1, B2-1, B1-16 | Thin band at the throat; optional charm. | Black `#14121A`, velvet | | A / E |
| `neck_heart_pendant` | Heart pendant | B3-2, B3-3 (heart lock) | Chain + heart quad. | Pink or silver | | B / E |
| `neck_beads` | Beaded necklace | B3-6 | Painted beads on a short ring. | Pink/turquoise beads | | C / E |
| `neck_cord_pendant` | Cord necklace | B2-10 | Black cord choker length. | Black | | B / E |
| `neck_scarf_black` | Black long scarf | B2-3 | Wrapped scarf with two hanging tails, 30 tris. | Black | Over shirt, under backpack straps | C / M |
| `neck_tie_patterned` | Necktie | B1-1, B3-... | Narrow knot + flat blade over shirt; painted pattern. | Pattern: original "triangles" | Over shirt front only | B / E |
| `neck_tie_plaid_bow` | Plaid ribbon bow tie | B2-1 | Big loose bow at the collar, tartan. | Tartan red/blue | | C / E |
| `neck_headphones` | Headphones around neck | B2-18 | Band behind the neck, two cups on the chest; white. | White `#F2F2F0` | | B / E |
| `neck_id_lanyard` | ID badge/lanyard | B1-9 | Thin strap + card quad on chest; original badge: "ACCESS" laminated. | Green/white | | C / E |
| `neck_camera_pouch` | Neck strap pouch/camera | B1-12 | Strap with a small pouch on the belly. | Red | | C / E |

### 2.5 Tops (slot `top`; budget 290 triangles)

All tops are single-surface rings over the torso and arm (see `TorsoRing`, `LimbRing`). Layered looks (tee over long sleeve, jacket over tee) are built with the `under` colour channel and extra rings: **neck ring, hem ring, cuff ring** (see tech need T1).

#### 2.5a Tees, tanks, jerseys

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `tee_boxy_oversized` **BUILT** | Boxy oversized crew tee | B1-7, B1-9-ish, B2-17, B3-16, B3-3, B1-2, B2-15, B2-16, B3-4 | Wide short sleeves hanging to mid-bicep, body to hip, drop shoulder, round neck ring. Hem straight. | Cotton; solid or washed. Washed lavender, yellow `#F2C230`, black, white, navy. Prints: see section 3. | Base layer; goes under almost anything. All bodies (one per body). | A / E |
| `tee_fitted_baby` | Fitted/baby tee | B3-6, B3-7 | Close fit, short sleeves, hem at the waistband. | Burgundy `#7A2550`, navy `#1D2442`. Text: original "I'M FINE." | | A / E |
| `tee_pocket` | Pocket tee over thermal | B2-17 | Boxy tee + chest pocket (painted) over a long-sleeve layer. | Navy tee `#1D2A4F`; cream waffle. | | B / E |
| `tee_crop_tank` | Cropped scoop tank | B1-8, B3-15 | Ribbed scoop neck, thin straps, hem above navel; bare midriff shows skin page. | Orange `#F28A2E`, white. | Under jackets, vests | A / E |
| `tee_tube_top` | Bandeau tube top | B3-18 | Strapless band across the chest, hem at the waist. | Black `#141418` | | B / E |
| `tee_tie_dye_long` | Tie-dye long-sleeve tee | B1-16 | Boxy long sleeve, banded dye painted horizontally; sleeve to wrist. | Navy + orange stripes. | | B / E |
| `tee_striped_long` | Striped long-sleeve (mock/turtle) | B3-6 (under), B1-9 (rugby), B2-12 (striped tee) | Fitted long sleeves; stripe bands every 0.07 head painted; turtle collar ring or crew. | Blue/black stripes, olive/black. | Under a tee (B3-6) or alone. | A / E |
| `tee_thermal_waffle` | Thermal waffle long-sleeve | B2-17, B3-15 | Sleeves to wrist visible under tee sleeves; waffle painted. | Cream `#EDE6D2`, grey | Under tees. | A / E |
| `tee_jersey_ringer` | Ringer jersey tee | B2-11 | Red body, white contrast collar + sleeve band. | Red + white; also navy/yellow. | | B / E |
| `jersey_numbered_football` | Numbered football jersey (oversized) | B3-11, B3-2 (tee version "23") | V-neck or round, short sleeves with two stripes around the sleeve, big number painted on the chest (original "10", "23"), cropped at the waist when oversized. | Royal `#2748B8` + white; red/gold; purple + white. | Over long sleeve; K body oversize. | A / E |
| `tee_mesh_sleeve_under` | Sheer mesh sleeves | B2-6 | Tight long sleeves under the tee, green translucent painted gradient. | Green `#5BD890`, teal. | Under tee | C / E |

#### 2.5b Shirts, polos, knits

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `polo_stripe_chest` | Striped polo | B2-10 | Polo collar (two flaps), 3-button placket painted, short sleeves, white chest stripes. | Navy `#1B2A5F` + white stripes. | Over a long-sleeve. | B / E |
| `shirt_oxford_pinstripe` | Oxford button shirt | B3-14, B2-3 (long white shirt) | Collar with points (two flaps), button placket, cuffs, long sleeves; B2-3 variant is a long shirt-tail to mid-thigh. | White with blue pinstripe; plain white. | Under vests/jackets. | A / M (collar) |
| `shirt_frill_collar` | Frill-collar blouse | B3-9 | Ruffle collar as a ring with scalloped edge, long sleeves, untucked shirt-tails visible at hem. | Cream `#F0E8D6` | Under sweater vest. | B / M |
| `shirt_polka_oversized` | Oversized short-sleeve polka shirt | B1-12 | Giant drop-shoulder shirt to the thigh, striped collar band, chest pocket; pattern painted dots. | Green `#2F9A68` + white dots. | Over a tee. | B / M |
| `shirt_open_collar_print` | Open-collar patterned shirt | B1-13, B1-1 (silk print) | Camp collar ("spread"), open 3 buttons, sleeves rolled. | Original print: "tiles and flowers" in cream/maroon; gold silk paisley (B1-1). | Under jackets | B / M |
| `shirt_flannel_plaid` | Plaid flannel (open or closed) | B1-6, B1-18, B3-4, B3-15 | Oversized long sleeves, camp or point collar, chest pockets, hem to hip, usually unbuttoned, rolled cuffs. B3-4: patchwork of red/blue panels. | Brown/tan `#6B4630`, red/black, blue/pink pastel plaid (B1-18). | Over a tee; also tied round the waist (variant, see belts). | A / M |
| `shirt_work_khaki` | Khaki work shirt | B2-5 | Pointed collar, snap-look buttons, chest pocket, long sleeves, boxy. | Khaki `#BDAA7A` | Under denim jacket | B / E |
| `shirt_denim_frog` | Denim Chinese-button shirt | B2-13 | Mandarin collar, frog-closure painted, long sleeves. | Light denim `#7FA0CC` | Under parkas | C / M |
| `shirt_orange_overshirt` | Rust/orange overshirt | B1-15 | Open overshirt, long sleeves, camp collar, extends past hip. | Rust `#C0602C` | Over white tee, under suede jacket. | B / E |
| `shirt_tan_vintage_silk` | Silk patterned shirts and suit sets | B1-1 | Wide collar, big print: original "gold maze", "zodiac wheels". | Gold `#D9B050` + brown; orange | Pair with matching baggy trousers | C / M |
| `knit_cable_crop_sweater` | Cropped cable-knit sweater | B1-3 | Boxy, wide sleeves ending at bunched cuffs, hem above the belt; rib collar; painted cable lines. | Grey `#8B8F99`, cream. | Over bare midriff / tank | A / E |
| `knit_crewneck_chunky` | Chunky striped/oversized crewneck | B2-11 (stripe), B3-12 (brown stripes), B2-14 (navy zigzag) | Boxy body, long sleeves with rib cuffs, fuzzy outline painted; sleeves bunch at the wrist. | Brown `#7B5A47` + dark stripes; blue + cream/black stripes (B2-11). | | A / E |
| `knit_jacquard_multi` | Multi-colour jacquard sweater | B2-14, B2-11 | Same silhouette; painted zig-zag band pattern. | Red/blue/black/green; maroon/blue geometric. | | B / E (painted) |
| `knit_turtleneck` | Turtleneck sweater / short-sleeve | B2-7 (turquoise), B2-11 (black SS), B3-5 (cream under jacket) | Neck tube ring 6-8 tris; fitted; the turquoise one has long fitted sleeves; B2-11 short sleeves. | Turquoise `#2E9AB8`, black, cream. | | A / E |
| `knit_vest_cable` | V-neck cable sweater vest | B3-9, B3-14 (plain crew), B1-... | Sleeveless, V or scoop neck, ribbed armholes and hem; short, hem at the waist. | Red `#B8272E`. | Over shirt (sleeves of the shirt show from the arm slot). | A / E |
| `knit_vest_pattern_long` | Long patterned knit vest | B3-13 (tan vest), B1-1 | Longer vest to hip with geometric (original) band pattern. | Tan/brown/cream. | Over a shirt | C / M |
| `cardigan_plain_black` | Plain black cardigan | B1-17 | Open front, long sleeves, boxy, button placket. | Black `#17171B`; chocolate. | Over tee | A / E |
| `cardigan_chunky_patch` | Chunky patchwork cardigan | B3-7 | Wide shawl-ish edge, colour-blocked panels (red/grey/brown) painted; long sleeves. | Mixed wool. | Over tee | B / E |
| `shrug_puffed` | Puff-shoulder shrug | B2-1 (right girl) | Cropped to the bust, puffed shoulder seams (extra ring), long sleeves, gathered neck. | Mauve `#8D7BA0` | Over blouse + jumper dress | C / M |

#### 2.5c Sweatshirts and hoodies

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `sweat_crew_oversized` | Oversized crewneck sweatshirt | B1-10, B1-6, B3-17 (white script) | Dropped shoulders, wide sleeves with rib cuffs, rib hem; embossed chest print (painted, original). | Brown `#6D4A26` with cream print; grey heather, white. | Under overalls (straps cross over it) | A / E |
| `hoodie_oversized` | Oversized pullover hoodie | B4-3, B3-17, B2-12 (under), B4-2 | Big hood (ring behind the neck, 10-14 tris), kangaroo pocket painted, drawstrings, rib cuffs; hood up/down. Style target B4-2: boxy with one sleeve dangling. | Black `#16161A`, navy, mint. Distressed gothic print = original. | Under jackets; head slot `hat_hood_up` | A / M |
| `hoodie_zip` | Zip hoodie | B3-17 (blue hoodie under overshirt) | Front zip painted, hood, pockets. | Blue `#4A7AB8` | | B / M |
| `top_crop_zip_pull` | Cropped zip tee/top | B1-11 | Cropped to the ribs, central zip, white yoke + coloured band. | White/orange | Under vest | C / E |

### 2.6 Outerwear (slot `top`, over a `top` layer; budget 290 triangles, see tech need T1)

These are the iconic pieces. All need a **front-open variant** (zip/button open, showing the `under` layer).

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `jacket_track_stripe` **BUILT** | Three-stripe-style track jacket | B1-1 (teal), B1-5 (orange/navy), B2-2 (red with patches) | Stand collar, full zip, hem to hip, rib or elastic cuffs and hem; two contrasting stripes down the arms (painted, original: "two bars + dots"). B2-2: patches as painted badges. | Teal `#1F8F8F` + gold stripe; orange `#F37B28` + white piping; red `#C93A2E` + white. | Over tee; open variant | A / E |
| `jacket_windbreaker_colourblock` **(researched)** **BUILT** | Colour-block hooded windbreaker | B1-6, B1-20, B2-9, B2-15, B3-17, B1-5 (yellow rain shell) | Boxy hip-length nylon shell, funnel collar with a stowed hood (collar ring + hood variant), full zip, side slash pockets, elastic hem and cuffs (rings), bungee cord at hem. Back has a horizontal yoke seam and a colour block. B1-20: chevron yoke (V shape) in red over grey. B2-15: white shoulders, red body, blue band. | Nylon sheen = painted gloss band. Colourways: red/grey chevron; forest/navy/gold/red blocks; white/red/blue; yellow rain shell `#F2D130`. | Over tee/hoodie. Open variant. | A / M (hood + blocks) |
| `jacket_puffer_colourblock` | Colour-block puffer jacket | B1-14, B1-5 (white/navy), B1-6 (navy), B3-17 (hooded black) | Quilted bands (4-5 horizontal baffles; each baffle = a bevelled ring), stand collar, zip, rib cuffs; bulky silhouette 1.3x torso. | Navy `#1B2A5A` with cream sleeve stripe; black; blue + red. Nylon sheen. | Over hoodie; K body suits | A / M |
| `vest_puffer_sleeveless` | Puffer vest | B1-11, B1-5 (existing `pufferVest` on K) | Sleeveless baffled vest, high collar, zip, hem at the hips. | Orange `#F26B2B`, navy. | Over tee/crop top | A / E |
| `vest_nylon_panel` | Panelled nylon vest | B1-18 | Short utility vest: front panel colour block (blue/grey), big chest pockets, shoulder straps, zip. | Blue/grey `#3C4FC7` + `#8C9098`. | Over flannel | B / M |
| `jacket_anorak_halfzip` | Half-zip anorak pullover | B1-14 (orange), B3-17 (teal/navy) | Hooded or stand collar, short zip to the sternum, kangaroo pocket painted as a band; band logo block (original "arc and bar"). | Orange `#F27D2A`, teal `#1F7E86`. | Pullover over tee | A / M |
| `jacket_varsity_leather_sleeve` **(researched)** | Varsity jacket (leather sleeves) | B1-8, B1-6, B1-14 (racing variant) | Wool body + contrasting sleeves; rib collar, cuffs and waistband (rings); snap front painted; chest chenille letter = original "monogram: star". B1-8 worn off the shoulders (sleeves hang, body at the hips). | Brown body `#6A4A33` + cream sleeves with stripe cuffs; navy + white; red + cream. | Over tee/tank. Option "off shoulders" as a pose/variant. | A / M |
| `jacket_varsity_denim` | Denim/green varsity bomber | B2-5 | Denim body, green sleeves, green rib collar with stripe, embroidered chest tag; slightly oversized, hem to hip. | Denim `#4F78B5` + green `#1F7A5C`. | | B / E |
| `jacket_racing_leather` | Leather racing jacket | B1-14 | Fitted moto cut, banded cream/orange stripe down arm, padded elbows, high collar. Original patches: "flame badge". | Red `#C42B27` + black + cream. | | B / M |
| `jacket_biker_leather` | Oversized leather biker jacket | B3-8 | Wide notch lapels, diagonal zip, belt loops, shoulder epaulettes, hem to hip, creased sleeves painted. | Black `#18171B` leather sheen. | Over cardigan, skirt | B / M (lapels) |
| `jacket_field_m65` **(researched)** | Field jacket | B3-10, B2-13, B1-13 (navy) | Oversized, collar stand, 4 large flap pockets (2 chest, 2 hip), drawcord waist (painted), cuff tabs, hem to hip/thigh. | Olive `#58633F`, navy `#2A3052`. | Over tee/shirt; hood optional | A / M |
| `jacket_suede_boxy` | Boxy suede jacket | B1-15 | Short boxy jacket, point collar, big chest flap pocket, side slits, rolled cuffs. | Olive suede `#6F6A3C` (nap = painted noise). | Over overshirt | B / E |
| `jacket_corduroy_trucker` | Corduroy overshirt-jacket | B2-12 (olive), B2-16 (brown) | Point collar, chest flap pockets, button front, boxy; B2-12 has a purple lining peeking at the collar (accent). Cord ribs painted vertical. | Brown `#6D4731`, olive `#6A6A3A`, purple lining `#5D3C8E`. | Over striped tee/hoodie | A / E |
| `jacket_denim_oversized` | Oversized denim jacket | B2-11, B3-17 (shirt jacket) | Point collar, button front, chest pockets, big shoulders, sleeves to wrist, hem to hip; denim wash painted. | Navy `#1F2B52`, light `#8FB0D6`. | Over tee | A / E |
| `jacket_chore_colourblock` | Colour-block chore jacket | B3-5 | Cord collar (dark), 3 colour blocks (yellow/blue/green/black), button front, 2 patch pockets. | Yellow `#F2C21A`, royal `#2A3DB8`, green `#1F6B4F`. | Over turtleneck | B / E |
| `coat_duffle_toggle` **(researched)** | Duffle coat | B1-19 | Short boxy coat, collar + hood (hood folded flat behind the neck), 3 toggles with leather loops (painted + 3 small prisms), 2 patch pockets, hem to mid-thigh, red wool. | Red `#C8281F`, navy, camel. | Over tee | B / M |
| `coat_faux_fur_long` | Long faux-fur coat | B2-1 | Shaggy long coat to the shin, big rounded collar; silhouette is a cone, painted fur streaks. Tulle under-skirt (see bottoms). | Black `#16141A` plush. | Over everything, over skirts | B / H (long, wide; skirt clipping) |
| `blazer_plaid_crop` | Cropped plaid blazer | B1-4 | Notch lapels, 2-button, boxy and cropped to the waist, padded shoulders; painted tartan. | Yellow/black `#F2D130` + `#18181C`. | Over bare skin/tank | B / M |
| `jacket_tartan_dbl` | Double-breasted tartan jacket | B2-1 (mid girl) | Double-breasted 4-button, peak lapels, fitted, hem at hip, tartan painted. | Red/blue/green tartan. Matching mini skirt. | | B / M |
| `parka_field_long` | Longer olive parka | B2-13 | A longer variant of `jacket_field_m65` to mid-thigh; hood and big pockets. | Olive | | C / M |
| `jacket_hooded_puffer_black` | Black hooded puffer | B3-17 | See `jacket_puffer_colourblock` plus hood. | Black | | C / M |

### 2.7 Dresses, overalls and jumpers (full-body items; they span `top` and `bottom`)

Budget: these replace both slots, so allow up to ~450 triangles together (not 290+260). Need tech need T2 (a `fullBody` slot flag that masks top/bottom).

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `overalls_denim_baggy` **(researched)** **BUILT** (with `overalls_denim_strap_down`) | Baggy denim overalls | B1-6, B1-7, B1-9, B1-14 (belongs to crew) | Bib to mid-chest with a patch pocket (painted), two straps over the shoulders that cross or run straight at the back (modelled as two thin prisms), metal buttons/buckles at the bib corners (4 tris), baggy legs with side-button openings (painted), tapered or jogger-cuffed ankle in B1-7; patches/rips painted (original patch: orange "Star Rangers" ticket). Sits over a tee/sweatshirt/rugby shirt. | Mid-blue `#4F78B5`, indigo `#2B3F73`, faded `#8DB0D8`. | Layer rule: wears over any `top` at `tee/sweat/rugby`; the top's torso must be visible around the bib. One strap down variant for pose. | A / H (needs 2 layers) |
| `overalls_cream_carpenter` | Cream carpenter overalls | B1-10 | Same bib with loop/tool pockets (painted), hammer loop, big hip pockets with flaps, legs that gather into a cuff at the ankle (jogger) ending above work boots. | Cream duck `#E9DDC0`, olive, brown. | Over sweat/tee | A / H |
| `overalls_short` | Short overalls | (not in photos; derived from B1-7 pattern) | Same as above but ends mid-thigh, cuffed. Original; useful for K body. | Denim | | B / M |
| `jumper_pinafore_long` | Long jumper/pinafore dress | B2-1 (right girl) | Straps over shoulders (two thin prisms) with bib, high waist seam, long full skirt to mid-calf (8-10 wedges); sits over a knit top. | Navy `#202A4A` | Over `knit_turtleneck`, shrug | B / M |

### 2.8 Bottoms (slot `bottom`; budget 260 triangles)

Baggy trousers need "stacking" at the ankle: extra length folds into 2-3 horizontal rings (see `LimbRing` with duplicate `t`). Waist: low or high rise as a ring variant. Hip pocket details are painted unless noted.

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `jeans_baggy_wide` **BUILT** | Baggy wide-leg jeans | B1-20, B1-8, B3-12, B3-11, B2-2, B4-3, B1-14, B2-17 | Rise at hip, leg 1.6x thigh width, falls in a straight line to the floor with 2 stacking rings on top of the shoe; hem frayed (painted). | Wash blue `#7C9CC2`, dark indigo `#1F2B52`, black `#18181C`, black two-tone panels (B1-8). | Under all tops. S/L/K. Shoe tops hidden. | A / E |
| `jeans_straight_cuffed` | Straight light jeans, rolled cuffs | B2-9, B2-5, B2-16 (light), B3-4 | Straight leg, rolled cuff ring at the ankle (10 tris), a high rise; cropped to ankle. | Light `#9BB8D8`, mid `#6F92BD`. | | A / E |
| `jeans_bootcut_faded` | Bootcut/flared faded jeans | B3-6 | Fitted thigh, flares to a wide hem, fade whiskers painted. | Dark `#2F3B5E` with light streaks. | | B / E |
| `jeans_carpenter_pocket` | Carpenter jeans with big pockets | B1-11 | Huge baggy leg, giant flap pockets on thighs (box extrusion 10 tris each), hammer loop; boxers waistband shows above. | Indigo `#2D3F7A` with an original flag-ish patch. | | A / M |
| `jeans_ripped` | Ripped/distressed jeans | B1-20, B1-6 | Same as baggy with painted tears. | Faded blue | | B / E |
| `pants_cargo_baggy` **BUILT** | Baggy cargo pants | B2-10, B2-18, B1-13 (navy), B1-6 (camo) | Existing `baggyPants` base: side cargo pockets as boxes (8 tris each), straight wide leg stacking at ankle. | Khaki `#A98A4B`, navy, camo (original pattern). | | A / E |
| `pants_cargo_lowrise_zip` | Low-rise cargo with contrast stitching | B3-7, B3-18 | Rises below the belly button, wide leg, stitched seam lines painted; cargo pockets; B3-18 has drawcord/zip hems. | Khaki `#A99B7A`, sage `#8E9A78`. | Belt sits on the hip | A / M |
| `pants_parachute_shiny` **BUILT** | Shiny parachute pants | B2-11 (silver), B2-3 (grey/black), B2-4 (grey with beaded chain), B1-1 | Very baggy nylon, gathered ankle with elastic/toggle, wide thigh pleats (4 big folds), leg pockets; chrome sheen paint. | Silver `#C6CAD4`, purple, black, orange `#F06A1C`. | | A / M (volume) |
| `pants_track_sidestripe` **BUILT** | Track pants with side stripe | B2-3, B1-1, B1-5 | Straight/tapered leg, elastic ankle zips, side stripe painted full length, small emblem. | Black with grey stripe; navy with white; teal. | Matches track jacket | A / E |
| `pants_shell_ski` | Padded shell pants | B2-15 | Baggy, quilted look (painted), drawcord ankle, high waist with a drawstring. | Purple `#7A3FB8` | | C / E |
| `pants_moto_panel` | Moto race pants | B1-18 | Neon body, white leather knee panels, side print text, narrow ankle. | Neon yellow-green `#C6F43A`, white, blue lettering "SPEED". | | B / M |
| `pants_tiger_print` | Tiger-stripe baggy pants | B1-16 | Wide baggy, hand-painted bold stripe print; large zip pockets. | Yellow `#F2D230` + green + black. | | B / E |
| `pants_pleated_wide` | Wide pleated trousers | B1-15, B1-17, B3-9, B3-5, B1-13 | High waist, two front pleats, extremely wide leg, a break at the shoe with stacking; belt loops. Pleats as 3 vertical wedge folds. | Olive `#5C5C2E`, cream `#EDE4D0`, black, houndstooth brown (B3-9). | Belted or loose | A / M |
| `pants_cord_tapered` | Tapered corduroy trousers | B2-16 | Straight to tapered, ankle cropped, ribs painted vertical. | Tan `#A8683C` | Shows socks | B / E |
| `pants_cord_cargo_wide` | Wide pink corduroy cargos | B3-16 | Wide leg, big patch pockets at the thighs, ribs painted. | Pink `#E69AC4`, brown, forest. | | B / E |
| `pants_workwear_stripe` | Striped wide workwear pants | B2-13 | Wide straight leg, ticking stripe painted, side seam piping, no cuff. | Charcoal `#454852` ticking. | | C / E |
| `shorts_denim_cuffed` | High-waist cuffed denim shorts | B3-15 | High rise, wide leg that ends above the knee with a wide rolled cuff; belt loops. | Light `#8FB0D6` | Existing `longShorts` can adapt | A / E |
| `shorts_patterned_knee` | Graphic knee shorts | B1-12 | Knee-length baggy shorts with an all-over print (original: "comic panels"). | Multi-colour | | C / E |
| `shorts_nylon_baggy` | Shiny nylon shorts | B2-8 (partner) | Baggy to the knee, drawcord waist, elastic cuffs; glossy orange. | Orange `#F26A18` | | B / E |
| `skirt_pleated_mini_plaid` | Plaid pleated mini | B2-1 (tartan), B3-8 (purple), B3-14 (red), B3-3 (pastel) | Skirt of 8-10 flat wedge pleats, hem 1/3 up the thigh, waist ring. Painted tartan with a bold stripe. Style target B4-1: bigger, flat facets. | Tartan red `#B0222E` + green; pastel pink/lilac `#E8B6CC`; purple `#6B3FA0`. | Layer: tucks under tops; hem flares over thighs; clipping with legs minimal if hem is short. | A / M (pleat ring) |
| `skirt_pleated_mini_solid` | Solid pleated mini | B4-1 (mint), B4-2 (white) | Same silhouette, solid; B4-1 mint `#8FD8B8`; B4-2 white `#F4F2EA`. | Mint, white, black | | A / E |
| `skirt_mini_straight` | Straight mini skirt | B2-7 | Slightly A-line, hem mid-thigh, glossy black. | Black `#17171B` | | B / E |
| `skirt_pencil_lace` | Lace pencil skirt | B2-8 | Knee-length, straight, painted lace pattern (original). | Gold `#D8A04A` + orange | | B / E |
| `skirt_long_denim_slit` | Long denim skirt with slit | B1-4 | A-line to the ankle with a front slit up to the thigh (two panels), button seam. | Blue `#4B6FA6` | | B / M |
| `skirt_wide_tartan_long` | Wide tartan skirt-trousers | B3-2 | Hakama-like wide leg skirt to mid-calf; mostly a skirt cone with a centre fold. | Red tartan | | B / M |
| `skirt_tulle_layer` | Layered tulle skirt | B2-1 | Black under-slip + red ruffle + tulle hem; 3 stacked rings. | Black/red | | C / H |

### 2.9 Socks and legwear (slot `socks`)

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `socks_crew_white` **BUILT** | White crew socks | B1-18, B3-5, B2-2, B1-14-ish | Shows 0.15 head above the shoe or below trousers; ribbed top painted. | White `#F2F2EE` | | A / E |
| `socks_slouch` | Slouch socks | existing `shortsAndSlouchSocks` | Scrunched rings at the ankle (2 rings). | White, red | | A / E |
| `socks_knee_black` | Black knee-high socks | B3-14, B2-1 | Fitted to just below the knee, rib painted. | Black | With mini skirts | A / E |
| `socks_striped` | Striped socks | B3-2 | Horizontal bands; yellow/black. | Yellow/black | | B / E |
| `socks_checker` | Checkerboard socks | B2-16 | Painted check at the ankle, folded above the shoe. | Black/white | | B / E |
| `socks_red_crew` | Coloured crew socks | B2-5 | Red crew visible under cuffed jeans. | Red `#C62828` | | B / E |
| `tights_opaque_colour` | Opaque coloured tights | B2-8 | Colour skin-tight legs, ends in boots. | Red `#D4272F` | Replaces leg skin | B / E |
| `tights_sheer_lace` | Sheer/fishnet/lace tights | B3-8 | Painted dark mesh over leg skin, with a lace top garter band. | Black | | B / E |

### 2.10 Shoes (slot `shoes`; budget 150 triangles)

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `shoe_sneaker_white_chunky` **BUILT** | Chunky white sneakers | B1-15, B1-20, B1-14, B3-18 (with stripes), B1-7 (yellow/white), B3-9 | Thick sole (soleH x 1.4), padded tongue/collar, laces painted; big toe box. | White `#F4F4F0`, yellow accent, stripes. | A / E |
| `shoe_sneaker_retro_low` | Retro low trainer | B2-9, B3-3 | Slim profile, suede side panels painted, thin sole. | White + grey | | A / E |
| `shoe_hightop_canvas` | Canvas high-tops | B2-10, B2-18, B2-15, B2-16, B3-7 (low) | Existing `highTop` (K). Rubber toe cap, ankle patch, white toe sole stripe; ankle goes above the shoe. | Navy `#1F2A52`, black, white, red. | A / E |
| `shoe_skate_low` | Skate shoes | B2-5, B3-6, B2-2 | Existing `skate`; padded tongue, thick laces, vulcanised sole with side stripe. | Black/white, blue/black. | A / E |
| `shoe_hightop_basket` | Leather high-top sneakers | B1-11, B3-4 (red) | Big ankle collar with strap, thick sole. | White, red/black. | A / E |
| `shoe_runner_pink` | Retro runner | B1-12, B1-3 (silver) | Slim runner with swoosh-like side wedge (original "wave"), mesh toe. | Pink/white, silver `#C9CCD3` | B / E |
| `shoe_dad_chunky_grey` | Chunky dad trainers | B1-16, B2-3, B2-13 | Bulky multi-layer sole, panelled upper painted. | Grey `#9DA2AE` + neon | B / E |
| `shoe_work_boot_timber` **BUILT** | Work boots | B1-6, B1-10 | Chunky lace boots to the ankle, heavy lug sole (soleH x 1.6), padded collar; stacking trousers overlap. | Wheat nubuck `#C79A57` | A / M |
| `boot_combat_8eye` **(researched)** | 8/10-eye combat boots | B2-14, B2-16, B3-15, B3-12 (platform variant), B3-8 (red) | Ankle/calf height, 8-10 lace pairs painted, welt stitch yellow, thick bouncy sole, padded collar loop. Colour variants: black (white laces), cherry red. | Black `#17171A`; cherry `#7A1A22`. | A / M |
| `boot_strap_buckle` | Lace boots with strap | B1-19 | Same as combat boot but with a wrapped belt strap at the ankle (painted white band). | Black + white strap. | C / E |
| `shoe_derby_chunky` | Chunky derby shoes | B1-18, B3-5, B1-13 | Round-toe lace-up with thick sole and painted yellow stitching. | Black `#18181A`, with a white/yellow toe. | A / E |
| `shoe_loafer_leather` | Leather loafers | B1-17, B1-13 | Slim, low profile, penny strap painted. | Black `#141418` | B / E |
| `shoe_platform_mary_jane` | Platform mary janes | B2-1 (mid), B3-12 | Round toe, ankle strap with a buckle, thick platform 1.6x. | Black `#16151A` | S | A / M |
| `shoe_platform_loafer` | Platform loafers | B2-1 (right) | Chunky platform with penny strap; extreme sole height 0.14 head. | Black | S | B / M |
| `boot_platform_ankle_strap` | Platform ankle boots | B2-8 | Chunky sole, ankle strap, round toe. | Black | | B / M |
| `shoe_creeper` **(researched)** | Creeper platform shoes | B3-2 | Sole height about 1.5x shoe height (5-8 cm for a real shoe), thick waffle/crepe sole (side painted with a notch pattern), lace-up round toe, metal-tipped toe; white and black two-tone. | Black/white; sole `#E9E5DA`. | A / M |
| `boot_overknee_glossy` | Glossy over-the-knee boots | B2-7 | Calf + thigh tube: 8-12 tris extra, slim block heel; sheen painted. | Black | Replaces socks; hides bottoms' lower legs | B / M |
| `boot_denim_ankle` | Denim ankle boots | B1-4 | Pointed denim boots with heel, over-the-ankle on bare leg. | Denim `#5173A8` | | C / E |
| `shoe_platform_sandal` | White platform sandals | B1-9 | Thick sole, straps; 3 straps painted. | White | | C / E |
| `shoe_silver_metallic` | Silver metallic sneakers | B1-3, B2-11 | Same as retro low, metallic sheen. | Silver | | C / E |

### 2.11 Belts, chains and waist items (proposed new `waist` accessory slot)

The current slot list has no belt slot. Either put belts on `wrists`-style slot `waist` (recommended new slot, see tech needs) or paint belts on the bottom. Recommend a new `waist` accessory.

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `belt_thick_big_buckle` | Thick belt with big buckle | B1-3, B1-17, B3-1 (gold round buckle) | 0.07 head wide ring at the waist/hip, round gold buckle (6-8 tris). | Dark brown `#3A241A`; black with gold `#D8A83A` | A / E |
| `belt_studded` | Studded double-row belt | B2-17, B3-7 | Wide belt with rows of studs (painted). | Brown/black + silver studs | B / E |
| `belt_skinny_buckle` | Skinny belt with silver buckle | B3-15, B3-4 | Thin belt, rectangle buckle. | Black | B / E |
| `belt_green_web` | Coloured web belt | B1-8 | Bright webbing with a metal clasp. | Green `#2FA64A` | C / E |
| `belt_concho` | Concho/round-stud belt | B3-8 | Round silver plates painted around. | Black + silver | C / E |
| `chain_wallet` | Wallet chain | B2-4, B3-5, B2-14 | Drooping loop from belt loop to pocket; 12 tris; beaded variant (B2-4). | Silver; pink/blue beads | B / M |
| `waist_flannel_tie` | Flannel tied round the waist | (variant of B3-15 style) | Sleeve knot at the hips with hanging sleeves. | Plaid | C / M |
| `waist_belt_bag` | Belt bag / fanny pack | B2-1 (black), B4-2 (white) | Small bag at the hip/front; strap ring. | Black, white | A / E |

### 2.12 Wrists, hands (slot `wrists`; 10-40 tris)

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `wrist_watch_digital` | Digital/sport watch | B2-10, B2-18 | Wide square face + strap ring. | Black `#14141A` | | A / E |
| `wrist_watch_gold` | Metal analog watch | B1-1, B1-5 | Round face + metal band. | Gold/silver | | B / E |
| `wrist_bands_rainbow` | Rubber rainbow bands | B3-2 | 4-6 thin rings of colour. | Rainbow | | B / E |
| `wrist_leather_bands` | Leather cuff wristbands | B2-12 | Wide studded cuff. | Black | | B / E |
| `wrist_bangle_stack` | Bangles / beaded bracelets | B1-2, B2-16 | 3-5 thin rings. | Silver, colours | | B / E |
| `wrist_arm_warmers` | Arm warmers | B3-3 | Tube from wrist to elbow, ribbed. | Black / grey | | B / E |
| `hand_gloves_white` | White gloves | B2-1 (mid) | Hand cover (hand mesh recolour). | White | | C / E |
| `hand_rings` | Rings | many | Tiny bands on fingers. | Silver | | C / E |

### 2.13 Bags (slot `back`; 30-120 tris)

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `bag_backpack_large` | Large black backpack | B2-3, B1-6, B3-14 (school) | Rounded box on the back with straps over the shoulders (two thin prisms), front zip pocket, keychain. | Black `#16161A`; navy; school red. | Over jackets; hoods + long hair clearance (T4). | A / M |
| `bag_messenger_pins` | Messenger bag with pin badges | B2-10, B2-18 | Cross-body shoulder strap (diagonal prism), flap bag at the hip; painted pin badges (original: circles with stars and skulls). | Olive `#4A5B3B` | Strap over top layers | A / M |
| `bag_crossbody_sling` | White crossbody sling | B2-4 | Diagonal strap + small pouch at the hip. | White | | B / E |
| `bag_shoulder_hobo` | Hobo shoulder bag | B3-7, B2-14 | Soft pouch hanging at the hip. | Grey | | B / E |
| `bag_bucket_small` | Bucket bag | B1-3 | Held in the hand: tall bucket with a top handle. | Burgundy `#5E2B33` | | B / E |
| `bag_baguette_monogram` | Baguette handbag | B1-4 | Small rectangular bag with a short handle/shoulder strap; original monogram pattern: "double F loops" painted. | Yellow `#F2C21A` | | C / E |
| `bag_knit_skull_patch` | Knit shoulder bag with skull patch | B2-1 | Soft hanging bag to the hip; patch painted. | Brown `#7E5A55` | | C / E |
| `bag_cow_strap` | Cow-print strap bag | B1-19 | Narrow strap across the body, small pouch; painted cow pattern. | Black/white | | C / E |
| `bag_doll_hip` | Doll hung on a bag | B3-2 | Plush doll attached by a loop (see held props). | Blue plush | | C / M |
| `bag_tote_black` | Tote bag | B3-3 | Open tote held at the side. | Black | | B / E |
| `bag_plastic_shopping` | Plastic shopping bag | B1-16, B3-... | Held; transparent white with printed text (original "MARKET"). | White | | B / E |
| `bag_pouch_yellow` | Small pouch | B1-12 | Held by cord. | Yellow | | C / E |

### 2.14 Held props (slot `held`; 40-200 tris)

| id | Name | Photos | Build | Look | Layer/fit | P/D |
|---|---|---|---|---|---|---|
| `prop_boombox` | Boombox | B1-1, B1-6 | Wide box with two round speakers (octagon rings), handle, cassette door, tuner slots, antenna. 80-120 tris. Carried on the shoulder or at the side. | Silver `#BFC3CB`, black speaker cones, original badge "TRX". | A / M |
| `prop_sampler_mpc` | Pad sampler | B1-2 | Flat slab with 4x4 pad grid (16 painted squares), screen, knob, buttons; carried on the shoulder. | Grey `#B9BCC0`, black pads. | B / E |
| `prop_camcorder` | Camcorder | B1-1, B1-6, B1-9 | Chunky handheld: body box, lens barrel (8-gon), viewfinder, grip strap. | Black/silver | A / M |
| `prop_compact_camera` | Compact camera | B1-12 | Small box with lens. | Silver | C / E |
| `prop_map` | Folded city map | B2-3 | Two folded panels with a painted route; held at the chest. | Cream, orange route | C / E |
| `prop_phone` | Cell phone | B1-4, B3-15 | Slim rectangle; flip variant (2000s). | Black/pink | B / E |
| `prop_thermos` | Thermos bottle | B3-14 | Cylinder with cap. | Steel | C / E |
| `prop_handheld_console` | Green handheld console | B4-2 | Wide rounded rectangle with screen and a d-pad; held up to the face. | Green `#2FB05A` | B / E |
| `prop_skateboard` | Skateboard | B1-15 | Deck 0.8 head wide, 4 wheels (small prisms), grip painted; leaning/under foot. | Black grip, red deck. | B / M |
| `prop_plush_toy` | Plush toy | B3-2, B3-17 | Round plush on a strap; teal bunny. | Blue/pink | C / M |
| `prop_paper_bag` | Paper/shopping bag | B1-... | Standard bag. | Kraft | C / E |
| `prop_star` | Small star | B4-1 | The girl holds a star; a gold star quad. | Gold | C / E |

---

## 3. Graphic tee print ideas (all original)

Paint area: chest panel about 40x40 px of the torso page; one or two colours plus a base. Style: block shapes, thick outlines.

1. **Rooftop radio**: boombox on a rooftop with skyline, text "ON AIR 92.5".
2. **Bodega cat**: sleepy orange cat on a stack of crates, "OPEN LATE".
3. **Cartoon kid**: a round-faced kid with a blunt fringe, big eyes, doing a peace sign (original character, not a likeness).
4. **Ringed planet**: gold ring + stars on cream/purple (B3-1 vibe).
5. **Kawaii cover**: magazine-cover style girl with pink twin tails, with fake katakana-like decorative marks and a barcode.
6. **Skull rose**: skull with rose + "NEVER GOOD" in gothic letters (B2-15 vibe).
7. **Skate eye**: single eye with a flame shape and "STAY ROLLING".
8. **Tangled coral**: psychedelic coral flowers in pink/teal outlines (B3-16 vibe).
9. **Stadium 92**: sports typography number 92 and "STADIUM" (no team name).
10. **Bunny + cherry**: a cartoon rabbit eating cherries (B3-4 vibe).
11. **Band-style logo tee**: invented band "VELVET MOTORS" with a lightning bolt.
12. **Cat priestess**: seated cat statue silhouette in gold on purple (B3-6 vibe).
13. **City map**: subway-style lines and station circles, "ALL LINES".
14. **Arrow-circle**: blue arrow in a ring with lime stripe (B2-6 vibe).
15. **Comic hero panel**: halftone original masked hero (red/blue) (B2-18 vibe).
16. **Faces poster**: duotone portrait of an original bearded poet with glasses and the word "THEATER" replaced by "POETRY" (B2-9 vibe).
17. **Cassette heart**: cassette tape with a heart window.
18. **Pixel ghost**: pixel-art ghost with a sheet, cute.
19. **Wolf moon**: wolf howling at a moon in two colours.
20. **Pizza orbit**: pizza slice orbiting a planet.
21. **Pet frog**: bucket-hat frog with sunglasses, "NO RAIN".
22. **Studded heart**: heart with spikes, "SOFT PUNK".
23. **Motor club**: racing numbers 7 and 12, checkered flag.
24. **Retro console**: a handheld game and "PLAYER 2".
25. **Big number tee**: just a huge outlined "23" (B3-2) or "10" (jersey).
26. **Ink wash text**: the line "I DON'T CARE" replaced by original "NOT RIGHT NOW" (B3-7 vibe).
27. **Safe word tee**: "GOOD LUCK" in tall letters.
28. **Polka dots + arrow**: dotted tee base with lime stripe (B2-6).

Pattern prints (all-overs, painted): tiger stripe, tie-dye bands, tartan (red, blue, pastel), houndstooth, check band, camo, cow, leopard, argyle/jacquard zigzag, polka dots, tile-and-flower, paisley, comic panels, ticking stripes, chevron colour-blocks, original "flame" and "wave" patterns.

---

## 3b. Graphic tees, jerseys and patterned knits (owner's second set of photos; print system and 20 prints built, garments planned)

Source: 24 more reference photos (reference only, not copied into the repo). Several show licensed things: a real team, brand marks, cartoon characters, a band, real people. **Only the look is taken.** Every print, word, team and mascot below is our own: no brands, sports teams, logos, cartoon characters, real people or band names.

### Print styles (for `tee_boxy_oversized` and the jerseys)

| id | Style | Our own take |
|---|---|---|
| `print_airbrush_raccoons` | Airbrushed wildlife on washed black | A huddle of raccoons all grabbing at one soda can, soft airbrush shading, a faded moon behind |
| `print_halftone_animal` | Giant halftone animal face with stars | One big face (an owl or a bear) in coarse dots filling the chest, a scatter of stars |
| `print_bubble_word` | Graffiti bubble letters in a black oval | An invented word ("ZOOT") in fat outlined letters with a shine, inside an oval |
| `print_cartoon_racer` | 90s cartoon racing car, jagged title | A squashed, grinning stock car kicking up dust under a lightning-edged title ("TURBO SNAIL") |
| `print_cup_squiggle` | Paper-cup confetti squiggle | Teal brush swipe, purple squiggle, loose confetti dashes: all-over or a chest band |
| `print_yo_mascots` | Cartoon mascots in red, gold and green with a "YO!" title | Our own trio (a frog, a cat and a pigeon in caps) under a blocky "YO!" |
| `print_grin_skull` | Distressed band-style grinning skull on black | A wide-grinned skull, cracked print, an invented band name ("VELVET MOTORS", from section 3) |
| `print_shoe_jump` | Big-head mascot leaping over a giant shoe sole | Our own big-headed kid mid-jump over a huge tread pattern |
| `print_wire_dunk` | Neon wireframe-grid dunk | A wireframe figure dunking over a perspective grid, magenta and cyan |
| `print_sitcom_grid` | Photo-grid sitcom parody | A 3x3 grid of our own cartoon faces (Juno, Kei, Bo and friends) with a made-up show title |
| `print_checker_race` | Racing tee with a checkered banner | Numbers 7 and 12, a waving checkered banner, "MOTOR CLUB" |
| `print_monster_lineup` | Monsters lineup, text on the back | Five odd little monsters in a row on the front; "GET READY" across the back |
| `print_oops` | Sketchy "Oops" | The word in wobbly pencil strokes with a spilt-ink blot |
| `print_tiger_rawr` | Tiger with gothic "Rawr" and lightning | A roaring tiger head, the word in blackletter, two bolts |
| `print_etched_sailboat` | Etched sailboat | Fine-line engraving of a boat on swells, one colour on cream |

### New garment types

| id | Garment | Build | P/D |
|---|---|---|---|
| `jersey_basketball_tank` **(built, P2)** | Basketball tank jersey | Sleeveless, deep armholes and a scoop or V neck with contrast trim bands, long loose body; a big number, an arched team word above it, a number on the back. Our team: e.g. "COMETS" 23, "RIVER RATS" 7 | A / E |
| `jersey_hockey` **(built, P3)** | Hockey jersey | Very wide body and sleeves to the wrist, laced V collar, a big chest crest, two or three stripes round the sleeves and hem, number on the back and shoulders. Our crest: e.g. a snarling walrus in a ring | A / M (laced collar, width) |
| `shirt_shooting_warmup` **(built, P2)** | 90s warm-up shooting shirt | Loose short-sleeved pullover in two colour blocks: body one colour, V-neck and wide side panels (running into the sleeves) another, piped between; a quarter-zip or plain V. Our team word on the chest | A / E |

### Patterned knits (chunky sweaters as knit pattern tiles)

All on the `knit_crewneck_chunky` silhouette (boxy, rib collar, cuffs and hem), painted from repeating knit tiles. The Fabric Lab's knit and colourway tools in `apps/texture_capture` can generate the tiles; each needs 2-3 colourways. Original patterns only.

| id | Pattern | Tile idea |
|---|---|---|
| `knit_patchwork_ridge` | Multicolour patchwork with raised stripes and motifs | Irregular panels of ridged stripes, waves and blobs in six or more colours, no two panels alike |
| `knit_shard_intarsia` | Geometric intarsia in diagonal shards | Large angled colour shards crossing the chest, three or four colours |
| `knit_diamond_grey` | Diamond on marled grey | Speckled grey ground, one or a few solid diamonds, dark collar |
| `knit_fairisle_southwest` | Southwestern fair isle bands | Stacked bands of stepped diamonds, zigzags and crosses in teal, rust, cream and navy |
| `knit_jacquard_drift` | Camo-like beige jacquard | Large soft drifting shapes in sand, tan and brown, tweedy fill |
| `knit_chevron_mono` | Black and white zigzag chevron | Bold nested chevrons across the body, flecked yarn |
| `knit_burst` | Purple firework bursts | Big radiating starbursts in cream and gold over purple |

### The print system (P1, built)

Big prints are in: `wardrobe/print_panel.dart`, data in `wardrobe/print_data.g.dart` (written by `dart run tool/prints/bin/make_print_data.dart` from the designs in `tool/prints`). Sheets: `apps/puppet_stage/tool/print_sheet_test.dart`.

- **Built prints (all 20 from `tool/prints`):** chest `airbrush_raccoons`, `halftone_animal`, `bubble_word`, `cartoon_racer`, `cup_squiggle`, `yo_mascots`, `grin_skull`, `shoe_jump`, `wire_dunk`, `sitcom_grid`, `checker_race`, `monster_lineup`, `oops`, `tiger_rawr`, `etched_sailboat`; crests `crest_comets_23`, `crest_river_rats_7`, `crest_walrus`; back `monster_lineup_back`, `back_number_23`. The three small prints (`ringedPlanet`, `pixelGhost`, `bigNumber`) still work as before.
- **Size:** chest 32 x 32 PS1 texels, back 40 x 24, each four times finer on the clean page (the design's own clean drawing, not an upscale). On the body that is about 2.5 times the torso picture's density.
- **How it is worn:** `CharacterDesign.print` (chest) and `.backPrint` (back), on any top with a `TopPart.prints` placement (the oversized tee so far). The panel is part of the torso: the top is cut along the panel's edges and those facets sample the print's picture (a decal lying on the cloth tore in the triangle sort at 3/4 views). The panel's ground is the torso picture's own texels from that place, so folds and shading run through and only the ink is new. Cloth roles: `cloth` shows the garment's colour, `cloth_dark` / `cloth_light` darken / lighten it.
- **Writing** reads the right way round on both sides (the panel's own mapping; nothing is drawn mirrored).
- **Page room (128 x 128 PS1 page).** The page had 928 free texels in four scraps, no 32 x 32 block. The chest print takes the top 32 x 32 of the open jacket's shell picture (`Tex.outer`, free whenever no jacket is worn open). The back print (40 x 24) goes in the gaps: 32 x 24 where the socks' picture is plus an 8 x 24 strip beside the hands; if socks are worn as a part of their own, in five pieces round them. Pieces cost nothing on screen (the panel's facets are split along them).
- **Limits.** Under an open jacket the shell needs its picture back: the chest print is then painted straight into the torso picture at half size (16 x 16), and the back print is left out (it is covered). A panel costs triangles (about 45 for the chest, 50 for the back, 110 for the back with socks): `FacetBudget.print` / `.backPrint` allow for them. Fine writing and halftones break up in the PS1 look at a distance, as they would have.

### Jerseys, names and team words (P2, built)

- **`jersey_basketball_tank`** (`wardrobe/jersey_tank.dart`): sleeveless, bare arms, armholes and a scoop neck painted as skin bound in trim (accent with a fine under-colour line), a side stripe from armhole to hem, two trim lines at the hem; mesh cloth (redraw by default). Colourways: Comets navy, River Rats black, away white, street red. Outfits `jersey_comets`, `jersey_river_rats`.
- **`shirt_shooting_warmup`** (`wardrobe/shooting_shirt.dart`): loose pullover in two blocks: body in `top`, side panels, sleeves, V-neck and hem band in `accent`, piping in `under`; smooth warm-up cloth (redraw by default). Outfits `shooting_comets`, `shooting_river_rats`.
- **A jersey reads like a real one:** the team's word and number on the chest (`crest_comets_23`, `crest_river_rats_7`), the **wearer's name over a big number on the back**. The back is made when the character is built (back print `name_number`, the default on the basketball jersey): the name is `CharacterDesign.backName`, or the character's own name; the number is `CharacterDesign.number`, or the number the chest print ends in. Letters are our own 4 x 7 pixel font (`wardrobe/pixel_font.dart`), bold when the name fits (up to 6 letters), plain up to 8, cut after that; the ends sit a texel lower (a shallow arch). The tee can wear it too.
- **A team word alone** (warm-ups): chest print `word:COMETS`, `word:RIVER RATS` (any word; one or two lines), made the same way, with a swoosh under it. Letters are white with the accent round them, or on pale cloth the accent.
- **Small writing at PS1 size:** KOOKS is now 5 x 7, VELVET MOTORS 4 x 7 (the skull a little smaller), RATS straight 4 x 7 at PS1 size (still arched on the clean page).
- **SLACKR** (our own parody of the 90s attitude-tee brands; `tool/prints/lib/src/designs/tees_e.dart`): `slackr_logo` (the slacker over a boxy logo with a small line under it), `slackr_brb_never`, `slackr_not_trying`, back `slackr_skate_back` (falling off a skateboard, the logo in an oval). One bone ink with lime, for faded cloth. Outfits `slackr_purple`, `slackr_forest`, `slackr_charcoal`. (No hoodie yet to put them on.)
- **Clip check** (`layer_clip_scan_test.dart`, now takes `outfit^top`): both tops under the track jacket and the windbreaker scan like the tee does (no new pokes; shell sorts within the tee's range, a little more under the track jacket on Bo with the shooting shirt).
- **Known limits:** the crests' inks are fixed (white and gold, white and teal), so they are weak on a white jersey; the hockey jersey's shoulder numbers and sleeve stripes are still to come.

### Hockey jersey, pale cloth, the Parody Pack (P3, built)

- **`jersey_hockey`** (`wardrobe/jersey_hockey.dart`): very wide body and sleeves to the wrist, a yoke over the shoulders in the trim colour, three stripes round each forearm and the hem, ribbed cuffs, a ribbed collar with a V in front laced across a dark placket (painted; the lace ends hang). Redraw knit by default. The walrus crest on the chest (`crest_walrus`), the wearer's name and number behind. Colourways: walrus white, walrus navy, black and gold, forest and cream. Outfits `jersey_walrus` (31), `jersey_walrus_navy` (8).
  - Clip check: clean on its own. Under an open jacket it sorts through the shell about twice as often as the tee does (it is far wider than a jacket is cut for): wear it as the top layer.
  - Not built: numbers on the shoulders. Both arms share one picture (the right arm's is the left's mirrored), so a number would read backwards on one of them; it needs a picture per arm.
- **Crests on pale jerseys:** prints have a fifth colour role, `contrast` (its own colour on dark cloth, a dark ink on pale cloth). The white of `crest_comets_23`, `crest_river_rats_7` and `back_number_23` uses it, so they show on the away-white jersey.
- **The Parody Pack** (the owner's decision: "Parody Pack exception" in CLAUDE.md; everything else keeps the no-brands rule). Eight joke tees after well-known brands (the eighth, the rooster badge, came in batch 11), redrawn by us, names changed, the gag in the picture: `parody_starbugs` (a beetle in the green coffee badge), `parody_spotifly` (a fly and its buzz lines in the green circle), `parody_apple_worm` (a worm out of the bitten apple), `parody_amazoff` (the smile arrow as a frown, on a cardboard box), `parody_cringles` (the moustached can man cringing), `parody_nope` (the tick gone limp), `parody_roast_bird` (the blue bird served on a plate, an X flag in it). Black die-cut sticker edges except NOPE.
  - **A group of its own:** ids `parody_*`; prints in `tool/prints/lib/src/designs/tees_parody.dart`; `parodyPrints`, `parodyOutfits` and `isParodyPrint` in `wardrobe/parody_pack.dart` (not in `wardrobeOutfits`). To remove: delete those two files and their lines in `tool/prints/lib/prints.dart`, `outfits.dart` and `facet.dart`, and run `make_print_data.dart`.

### Sweats, the first rainforest prints (batch 4, built)

- **`sweat_crewneck_raglan`** (`wardrobe/sweats.dart`): a loose fleece crewneck to the hips; raglan sleeves in the second colour (`accent`) coming up over the shoulders to the collar with a stitched slanting seam; ribbed collar, cuffs and hem in the sleeves' colour. One-colour sweatshirts set both channels the same. Colourways: pastel yellow, black, grey with navy sleeves, cream with forest sleeves. Outfits `sweat_raglan_grey`, `sweat_rainforest_tree`, `sweat_rainforest_night`.
- **`hoodie_pullover_kangaroo`** (same file): the same cut with the hood lying down behind the neck (built, cut from the plain top rows of the sleeve's picture), its edges crossing in a V at the throat, two thin drawcords (`accent`), a pouch pocket with slanted openings above the ribbed hem. The chest print sits between the cords and the pocket; the back print sits low, under the hood. Colourways: washed purple, forest green, charcoal, heather grey. Outfits `slackr_hoodie`, `slackr_hoodie_charcoal`. (Under an open jacket the hood is not built.)
- **Rainforest prints** (`tool/prints/lib/src/designs/tees_f.dart`; generic slogans, no organisation names): `rainforest_tree` (a chunky painted tree in a doodled frame, SAVE THE / JUNGLE) and back `rainforest_endangered_back` (a folk-art panel: toucan, jaguar, tree frog, flowers; banners RAINFOREST and IN DANGER: "ENDANGERED" is one texel too wide for 40).
- **Chest prints lowered** (owner's note): every top's chest panel sits about four torso texels lower, its top a hand's width under the collar (`PrintPlacement.frontY`, and the collar clearance in `print_panel.dart`).
- **Parody polish:** a fatter SPOTIFLY fly, a bolder AMAZOFF frown, and NOPE's tick is now a proper tick that then droops.

### 90s tees, first four (batch 5, built)

`tool/prints/lib/src/designs/tees_g.dart`; outfits `tee_select_fighter`, `tee_no_rules`, `tee_cyber`.

- `select_fighter`: a fighting game's character-select screen, six of our own cast (the faces of the KOOKS grid) with a gold cursor on Kei; SELECT over it, FIGHTER under it ("YOUR" does not fit 32 texels in letters that read).
- `no_worries_back` (back): a cartoon B-boy, a huge floppy hat over his eyes, tongue out; NO / WORRIES in slanted marker letters.
- `cyber_surfer`: a kid in a backwards cap riding a computer keyboard over the globe on a violet to magenta sky; CYBER / SPACE.
- `no_rules_skaters`: NO RULES in sticker letters, each on its own crooked coloured square, over three cartoon skaters.
- Chest prints now also keep clear of the hem (short bodies in ribbed sweats).

### Single prints: cereal club, city corner, drink label, collage (batch 6, built)

`tool/prints/lib/src/designs/tees_h.dart`; outfits `tee_bonkos`, `tee_city_corner`, `tee_momo_sage`, `tee_momo_pink`, `tee_collage`.

- `cereal_club`: a kids' club tee for an invented cereal, BONKOS; its mascot Bonko (a round teal beast with stubby horns, crossed eyes, a huge grin and a spoon), cereal rings flying, CLUB in a red burst.
- `city_corner_back` (back): a bright cartoon street corner: a brick building and a yellow one, a corner shop with a striped awning, a lamp post, a hydrant, a pink car, a zebra crossing, a big sun. Worn with a word on the chest (`tee_city_corner`: ZOOT in front, the corner behind).
- `drink_label`: an old label for an invented peach soda, MOMO FIZZ: a red rising sun, a glass jar with a peach slice, the name down both sides in stacked capitals printed straight on the cloth (our own Latin letters, no borrowed script; dark ink, so pastel cloth only: sage, pink, slate).
- `collage_one_ink`: a cut-and-paste collage in one pale ink for black cloth (an eye and a bird in halftone dots, a moon over rooftops in engraving lines, a hand), as a chest print for now; an all-over version waits for the tile system.

### Rainforest set, part 2 (batch 7, built)

`tool/prints/lib/src/designs/tees_i.dart`; outfits `tee_jungle_cat`, `tee_bird_grid`, `tee_globe_trees`, `tee_border_parrot`.

- `jungle_cat_frame`: a small square painting on a night sky (a spotted jungle cat lying along a branch, a moon, big leaves) in a saw-toothed frame, hot pink outside and lime inside. For washed grey or black cloth.
- `bird_pop_grid`: one perched bird six times (3 x 2), each square in a different pair of poster colours; SAVE THE BIRDS under it (the words use the `contrast` role: dark on pale cloth, cream on dark).
- `globe_trees`: a blue globe with five trees growing out of the top, GO GREEN under it. A chest print: the reference is a back print with words curved round the globe, which do not read at 40 x 24.
- `border_parrot`: a red parrot on a branch (orange sun, violet hill) inside a wide black border of bright triangles with a square at each corner. The reference repeats the border as a band at the hem: not built (needs a hem print panel).

### Kids' animal tees (batch 8, built)

`tool/prints/lib/src/designs/tees_j.dart`; outfits `tee_iguana_bones`, `tee_sunset_shark`, `tee_tiger_face`, `tee_frog_stack`.

- `neon_iguana_bones`: a rearing iguana as its skeleton in neon on black: a solid lime skull with a pink eye, a spine of beads, cyan crest, ribs and claws, the tail curling under. Black cloth only (three neon inks, no backing).
- `sunset_shark`: a round sunset badge (orange sky, sun, palms, sea) with a cartoon shark bursting up out of the water, mouth wide open. For bright blue; fine on white.
- `tiger_roar_face`: just the face, mid-roar: white ruffs and brows, black stripes, narrowed yellow eyes, four fangs. For orange (it is outlined, so it holds on its own colour).
- `frog_stack`: three fat tree frogs sitting on each other (blue, green with red eyes, orange), each one's eyes standing up either side of the frog above.

### Pocket long-sleeve tee and all-over prints (batch 9, built)

- **`tee_long_pocket`** (`wardrobe/tee.dart`, beside the oversized tee whose body it shares): long loose sleeves to the wrist, creased at the elbow and gathering over a plain stitched cuff; a stitched chest pocket with a pointed bottom on the wearer's left. A chest print takes the pocket's place; the back takes a back print. One colour channel; colourways washed charcoal, faded sage, bone, washed navy. Outfits `tee_long_pocket_charcoal`, `tee_long_pocket_bone`.
- **All-over prints** (`CharacterDesign.allOver`, `Outfit.allOver`; `allOverIds` lists them): a print of kind `tile` (32 x 32, drawn to join at every edge) repeated over the whole top, sleeves too, under the folds and shading. A chest and a back print can lie over it (their panels take the tiled cloth as their ground). On `tee_boxy_oversized` and `tee_long_pocket` so far (`paintAllOver` in `wardrobe/print_panel.dart`: one line in a top's torso and arm painting adds it to another).
  - It takes no page room: it is painted into the torso's and the arm's own pictures. On the torso it is laid by the cloth's measure, a whole number of tiles round (no seam), because the torso picture gives the wide chest only as many texels as the narrow sides.
  - **Limit:** that leaves about ten texels across the chest at PS1 size, so motifs are blots there (fine on the sleeves and on the clean page). A sharper all-over at PS1 size would need the torso picture itself made bigger.
- `bug_swarm_tile` + `hero_beetle` (`tool/prints/lib/src/designs/tees_k.dart`): little ants, beetles, flies, moths, spiders and ladybirds crawling every way, in one ink that is dark on pale cloth and pale on dark; one big green and red beetle on the chest. Outfits `tee_bug_swarm` (white), `tee_long_bug_swarm` (black, long sleeves).
- `ball_game_tile` + `ballpark_kids` + `baseball_word_back`: flat neon balls, stars, bolts, bats and dashes on orange; a tipped-up ball diamond with four kids in pink caps on the chest; BASEBALL in tall yellow capitals with a pink shadow across the back. Outfit `tee_ball_game`. (The reference is one giant picture printed over the whole shirt; ours is a tile with a chest and a back print.)

### Chambray button shirt with embroidered patches (batch 10, built)

- **`shirt_chambray_button`** (`wardrobe/shirt_button.dart`): a boxy button shirt a size up. A point collar (two leaves folded down round the neck, 12 triangles, cut from the plain top rows of the sleeve's picture as the hood is), a stitched placket with buttons in the accent colour, long sleeves pleated into stiff buttoned cuffs, shirt tails cut up at the side seams (what is worn below shows in the notch), a yoke and box pleat behind, a fine chambray weave. A plain chest pocket on the wearer's left unless a chest print brings its own. Takes a back print. Colourways chambray blue, indigo, washed black, ecru. Outfits `shirt_chambray_crash`, `shirt_chambray_indigo`, `shirt_chambray_ecru`.
- `crash_patches` (`tool/prints/lib/src/designs/tees_l.dart`): the embroidery, as one chest print with the middle left clear for the buttons. On the wearer's right a frog on tiptoe on a wobbling stack of three books, reaching up after a fly; on the left the fly looping away above the pocket, and the pocket itself (stitched in the cloth's own colour, darker) with CRASH! on it in red thread edged in white. Our own frog and fly (the reference has licensed cartoon characters). At PS1 size the word is a red and white squiggle.
- Limits: the placket and buttons are painted in the torso picture, where a chest texel is about three times as wide as tall, so the band is two texels and a button one (half a texel off the middle). The hem is level (a ring): the shirt tails are only the painted notches.

### Rooster parody and two hoodie prints (batch 11, built)

- `parody_cluckle_fudge` (**Parody Pack**, under the widened exception; `tees_parody.dart`, `parodyPrints`, outfit `parody_cluckle_fudge`): a yellow badge with our own rooster's head on it, facing the other way from the one it is after, beak wide open mid-crow, CLUCKLE FUDGE under it in two lines (dark on pale cloth, pale on dark). The owner's name for it; it was first built as ROOSTER BRACES with a braces gag, dropped at the owner's word in batch 12. The pack is now eight.
- `stencil_bolt_emblem` (`tool/prints/lib/src/designs/tees_m.dart`; outfit `hoodie_stencil_bolt`, heather grey): one ink, cut like a spray stencil: a heavy ring broken into three arcs, a disc inside it, a lightning bolt knocked out of the disc. Dark on pale cloth, pale on dark. Our own emblem, not a parody (the reference's emblem is a real mark: only "a stencil emblem on a grey hoodie" is taken).
- `title_screen_gloop` (same file; outfit `hoodie_gloop`, black): the title screen of a game that was never made: a skull melting in green slime, GLOOP in fat dripping capitals, a menu under it (START with the cursor on it, CONTINUE). Our own title, not a parody.
- Both hoodie prints are on `hoodie_pullover_kangaroo` (the reference's stencil hoodie is a zip hoodie: `hoodie_zip` is not built).

### Tee finishes and the first punk prints (batch 12, built)

- **Tee finishes** (`CharacterDesign.treatment`, `Outfit.treatment`; `wardrobe/treatments.dart`, `Treatment.all`): what has been done to the cloth after the tee was made. Painted into the tee's own torso and sleeve pictures by the cloth's measure (as the all-over prints are), so they run unbroken round the body, under the folds and under any print; no triangles, no page room. On `tee_boxy_oversized` and `tee_long_pocket` so far (two lines in a top's painting add it to another).
  - `distressed`: bleach blotches and spatter (rust on dark cloth, pale on light), frayed holes showing skin, ripped hems on the body and the short sleeves; the wear gathers at the collar, shoulders and hems.
  - `tie_dye`: crumple dye, veins and blots of a second dye, which is the **accent colour** (so any pairing works).
  - Limits: holes are painted, not cut (nothing shows through from behind, and a hole never falls inside a print's ink). Tie-dye is the crumple kind only (no spirals or bullseyes yet).
- `skull_paint_drip` (`tool/prints/lib/src/designs/tees_n.dart`): our own skull face (round dome, hollow sockets, a heart for a nose, a grin of square teeth with one missing) with red paint poured over the top and running down in drips. Outfits `tee_skull_distressed` (black, the faithful one), `tee_skull_distressed_violet`.
- `dragon_pair_frame`: one ink (dark on pale cloth, pale on dark): a tall frame with two horned dragons curled head to tail inside it, TWINS turned on its side down the frame. The reference is fine line art; at 32 texels ours are solid shapes. Outfits `tee_dragons_tie_dye` (grey and black, the faithful one), `tee_dragons_tie_dye_lemon` (lemon and hot pink); `tee_long_tie_dye_aqua` is the long tee in aqua and violet with no print.
- **Colour (the owner's rule, 2026-12-03: references set shapes, not palettes; one faithful colourway at most):** `tee_long_pocket` is now washed charcoal (faithful), tangerine, grape soda, mint chip; `shirt_chambray_button` is chambray blue (faithful), bubblegum with lime buttons, acid yellow with violet buttons, teal with tangerine buttons. New outfits `tee_long_pocket_tangerine`, `shirt_chambray_bubblegum` (the bone, indigo and ecru outfits stay).
- The rooster parody is now `parody_cluckle_fudge` (see batch 11).

### Punk and DIY tees, part 2 (batch 13, built)

`tool/prints/lib/src/designs/tees_o.dart`. Each has one faithful outfit and one in our own colours.

- `skeleton_punk_burst`: one ink (pale on dark, dark on pale), like a photocopied gig poster: a skeleton in profile with its jaw dropped in a scream, a fan of liberty spikes, a studded collar, on a torn block of halftone dots with solid stars in the corner. Outfits `tee_skeleton_punk` (black), `tee_skeleton_punk_cobalt`.
- `red_star_dents`: a worn, flaking red star and across it THE DENTS (a band that never was) in white capitals, each letter at its own height. Outfits `tee_red_star_dents` (black, with the distressed finish), `tee_red_star_dents_mustard`.
- `stencil_butterfly_halo`: the butterfly is bare cloth in a cloud of sprayed pink dots, its wing cells drawn in by hand in a dark line, curled feelers, flicked spots. Outfits `tee_butterfly_stencil` (white), `tee_butterfly_stencil_mint`.
- `firecracker_kaboom`: a streaky red firecracker at a slant, its fuse spitting orange and yellow sparks, KABOOM in small type inside a ring doodled twice round. Outfits `tee_firecracker` (white), `tee_firecracker_sky` (sky blue with lemon tie-dye).

### Merch hoodies: two-tone, sleeve prints, framed back panels (batch 14, built)

- **`hoodie_two_tone`** (`wardrobe/sweats.dart`): the pullover hoodie with its hood and sleeves in a second colour (the `under` channel), cords in the accent. Colourways forest with cream sleeves (the faithful one), grape with lemon, hot pink with black, tangerine with teal.
- **Sleeve prints** (`CharacterDesign.sleevePrint`, `Outfit.sleevePrint`; `sleevePrintIds`): a print of kind `sleeve` (12 x 32) painted down the outside of a long sleeve's picture, under the folds. On the hoodies, the raglan sweatshirt and `tee_long_pocket`. No triangles, no page room.
  - **Limit:** the two arms share one picture, one of them mirrored, so a sleeve print is the same on both arms and its writing is backwards on one of them. Different prints per arm, or writing that reads on both, would need a second sleeve picture, and the page has no room for one.
- `juno_kana_mark` (`tool/prints/lib/src/designs/tees_p.dart`): a small chest mark, a four-point star and JUNO in katakana and capitals over a rule; the rest of the chest bare.
- `juno_panel_back`: a black frame of three comic panels (speed lines on teal, dots on yellow, a burst on pink) with Juno drawn across them, and a white title bar with JUNO in capitals and katakana.
- `monster_burst_back`: a framed box with a burst of orange and yellow rays and our own monster in it (round, violet, horned, one eye, fangs, claws up); its name GAO down the left in katakana, ROAR down the right on its side.
- `sleeve_juno_kana`: a star mascot at the shoulder, JUNO in katakana one letter above the next, a strip of barcode at the cuff.
- The katakana (ジュノ, ガオ) are drawn here by hand, six dots tall (`_kana` in `tees_p.dart`).
- Outfits `hoodie_merch_juno` (black, hot pink hood and sleeves: mark, panel, sleeve print), `hoodie_merch_gao` (forest and cream: the monster), `hoodie_merch_gao_grape` (grape and lemon: mark, monster, sleeve print).
- Not built from these references: the long tall back panel (ours is the 40 x 24 back print), a mascot on one sleeve only, the outlined (hollow) words.

### Chunky patterned knits, the "ugly sweaters" (batch 15, built)

- **`knit_crewneck_chunky`** (`wardrobe/sweats.dart`, on the raglan sweatshirt's cut): plain stitches in the body colour (each a small V), a zigzag yoke under the collar and a row of diamonds above the rib, worked in two more colours (the accent and the `under` channel) and round the sleeves too; ribbed collar, cuffs and hem in the accent. The bands are laid by the cloth's measure, so the teeth are the same width all the way round. Room on the chest for a knitted-in picture (a chest print), a back print, a sleeve print. Colourways cranberry, cream and forest (the faithful one); cobalt, lemon and hot pink; mint, grape and tangerine; black, lime and magenta.
- The stitches are painted: the Fabric Lab has a rib tile but no plain-knit tile yet (`rib_navy` only), so there is no photo or redraw finish for the body.
- `knit_knight_beat` (`tool/prints/lib/src/designs/tees_q.dart`): a stitch a dot (the clean version is the same grid as the PS1 one): a knight in a bucket helm with red headphones over it, arms up in a Y with a drumstick in each fist, a sun with rays behind him, PRAISE / THE BEAT under him. Our own knight and words (the reference is a game's knight and its slogan). Outfits `knit_praise_the_beat`, `knit_praise_the_beat_cobalt`.
- `knit_dragon_crest`: a cream-edged shield with our own dragon's face head on (cream horns, heavy brows, gold slit eyes, a green snout, two fangs), a snowflake each side. Outfits `knit_dragon_crest_mint`, `knit_dragon_crest_black`.
- (Built in batch 18: the seven knit tile patterns.)

### The oversized tee look: pocket patch, embroidered bucket hat, face mask (batch 16, built)

- `pocket_patch_mark` (`tool/prints/lib/src/designs/tees_r.dart`): a chest print that is only a pocket (stitched in the cloth's own colour, on the wearer's left) with a small woven patch sewn on it, orange with a white four-point star. The rest of the chest is bare.
- **`hat_bucket_script`** (`wardrobe/hats.dart`): the bucket hat with two signs embroidered big on its front in the hat's accent colour, 山川 ("mountains and rivers": our own words, drawn here five dots square), a stitched rule under them. Colourways black with white thread (the faithful one), cobalt with lemon, tangerine with violet, mint with hot pink.
- **`mask_face_pleated`** (`wardrobe/face_mask.dart`; the face slot, on the gear page like glasses): a pleated cloth mask from under the eyes to under the chin, bowed out over the nose and mouth, a bound top edge, an elastic loop to each ear. 24 triangles. Colours: the cloth (`frame`) and its binding (`frame2`); white, black, hot pink with lime binding, cobalt with lemon binding. It shares the face slot with glasses: one or the other.
  - Limit: the loops are thin flat strips and there is no depth buffer, so from behind they show as a line each side of the neck.
- Outfits `look_white_tee_bucket` (white tee, black wide trousers, black hat, white mask: the faithful one) and `look_lilac_tee_bucket` (lilac tee, tangerine trousers, cobalt hat in lemon thread, hot pink mask).
- Not built here: the canvas sneakers (the shoes batch is next).
- Fix after the owner saw it clip through the face: the panel is now laid on the head's own facets (`faceSurface` / `faceCorners` in `body.dart`: jaw, chin and width of any face), a finger clear of them, out over the bridge and tip of the nose however far it stands out, and wrapped round the cheeks nearly to the side of the head; the loops stand clear of the side of the head. The gear piece's depth bias went from 0.02 to 0.025 (still under the hair's). A test holds every corner of it in front of the face on the three base bodies and twelve random ones. Sheet: `apps/puppet_stage/tool/mask_sheet_test.dart` (front, 3/4, side with moods on, clean and PS1).

### Skate shoes (batch 17, built)

Seven shoes from one last (`wardrobe/skate_shoes.dart`: a `_Cut` per shoe says how wide and tall it is, how thick its sole, whether it has a shaft, an arch cut out of the sole, a wheel; each has its own picture). They leave out what trousers hide, like the built sneakers and boots. Five colours each: the upper (`shoe`), a panel (`shoePanel`), the heel and tongue (`shoeHeel`), the sole (`sole`), the laces (`lace`); the three new ones are kept with the gear colours and a shoe paints its own default when they are not set. Side marks are our own: a double arrow, a four-point star. Sheets: `apps/puppet_stage/tool/shoe_sheet_test.dart` (close up, every colourway, on the cast bare-legged and under jeans and track pants).

| Id | What | Triangles (pair) | Colourways |
|---|---|---|---|
| `shoe_skate_puffy` | Puffy 90s skate shoe: wide, suede, a wave of leather along the side, punched toe, collar in fat rolls, a pillow of a tongue, fat laces, a stitched cup sole. Star mark. | 152 | Oxblood / cream (the faithful one), slime / grape, sky / tangerine, bubblegum / teal |
| `shoe_grind_plate` | 90s grind shoe: a thick straight-walled sole with an arch cut out of it (real geometry) and a hard plastic plate in the arch, a mud guard curling over the toe. Double arrow. | 184 | Black / hazard yellow (faithful), ice / hot magenta, forest / safety orange, violet / aqua |
| `shoe_heel_wheel` | Heel-wheel shoe: a six-sided wheel on an axle under a heel that stands clear of the floor, its well painted on the sole's side; toe cap, heel cup, two racing bars. Star on the heel. | 192 | White / cherry / royal, black / acid lime, lilac / sunflower, teal / coral |
| `shoe_skate_suede_low` | Suede skate low: slim, a heel cut on a slant in its own colour, mesh let into the quarter, a vulcanized sole with a stripe round it and a toe bumper. Double arrow. | 152 | Pine / mustard (faithful), grape / highlighter, brick / turquoise, butter / cobalt |
| `shoe_skate_mid` | Skate mid-top: a shaft, toe cap and wing, a pale punched quarter, a padded mesh collar with a checkerboard band under it (the checker trim), laces up the shaft. Star. | 184 | Black / petrol / white (faithful), cream / flame / plum, cobalt / lemon, mint / raspberry |
| `shoe_runner_chunky_2k` | Chunky 2000s runner: the toe curled well up, quilted ribs over the waist, a flash over the toes, a heel clip, a sculpted wavy midsole with an air window, on pods. Double arrow on the heel. | 152 | Cherry / yolk / slate (faithful), silver / laser blue, ink / volt / ember, peach / jade |
| `shoe_platform_hi_quilted` | Padded platform hi-top: a tall shaft quilted in ribs, fat ribs down the side, an ankle strap with a star, rope laces, a slab platform in two layers grooved at toe and heel. | 152 | Bone (faithful), hot pink / black, electric blue / orange, moss / lilac |

- Outfits `skate_puffy_jeans` and `track_heel_wheels`.
- Limits: both shoes of a pair share one mirrored picture, so the mark is on the inside as well as the outside; the grind plate's arch is a notch three facets wide (no curve); the wheel does not turn; the checkerboard is the mid-top's own trim, not an option on the others yet.

### Knitted all-over patterns (batch 18, built)

Seven tiles for `knit_crewneck_chunky` (`tool/prints/lib/src/designs/tees_s.dart`; kind `tile`, 32 x 32, a stitch to a dot, no seam either way). Worn as the design's `allOver`: the pattern is knitted through the body and sleeves in place of the two bands, under the stitch texture, with the collar, cuffs and hem ribs kept plain; a chest print still goes over it. Two new ink roles, `accent` and `under`, take the sweater's own second and third colours (their own colours on a tee, which gives none), so the ground is the `top` colour and every colourway of the sweater recolours the whole pattern. Shapes are kept big because the flat chest has about ten PS1 texels across.

| Id | Pattern | Yarns besides the ground |
|---|---|---|
| `knit_patchwork_ridge` | Panels that do not line up, each its own pattern (ridged stripes, blobs, waves, upright ridges, checks), dark seams | accent, under, pink, teal, yellow, orange, navy, violet |
| `knit_shard_intarsia` | Two sets of uneven diagonal bands crossing, cream slivers, thin dark lines | accent, under, cream, ink |
| `knit_diamond_grey` | Marled ground (flecked darker and lighter), a big diamond with a small one inside and a dark line round it, little diamonds at the corners | accent, under, flecks of the ground's own tones, ink |
| `knit_fairisle_southwest` | Stacked bands: stepped diamonds with cream hearts on a dark band, a fat zigzag, a band of crosses, a row of dots | accent, under, cream, navy |
| `knit_jacquard_drift` | Large soft shapes drifting like camouflage, tweedy fleck | accent, under, a darker and a lighter tone of the ground |
| `knit_chevron_mono` | Nested chevrons four stitches deep, flecked yarn | accent, flecks |
| `knit_burst` | Eight-rayed starbursts with a bright heart and sparks past the tips, smaller bursts where tiles meet | accent, under, pink sparks |

- Outfits: `knit_patchwork_ridge` (cherry), `knit_shard_intarsia` (cobalt, lemon, hot pink), `knit_diamond_grey` (the faithful grey) and `knit_diamond_bubblegum`, `knit_fairisle_southwest` (navy, rust, teal: the faithful one) and `knit_fairisle_sherbet` (lilac, tangerine, mint), `knit_jacquard_drift` (moss, tangerine, plum), `knit_chevron_mono` (black and bone: the faithful one) and `knit_chevron_acid` (violet and lime), `knit_burst` (grape, cream, gold).
- Limits: at PS1 size on a wide chest (Bo) the chevrons break into steps and checks, and the fair isle's small crosses and dots merge; the sleeves take one tile round, so their pattern is finer than the body's and does not meet it at the shoulder seam.

### Queue (from the later references; all our own, none built)

- A small chest mark (pocket-sized, with a big back print). (Built: the pocket long-sleeve tee.)
- (Built: the character-select grid, the B-boy back print, the keyboard surfer, the sticker-letter skaters.) (Built: the all-over bug print with its big beetle, the all-over ball game print with BASEBALL across the back.) (Built: the chambray button shirt with its patches and the CRASH! pocket.)
- Rainforest souvenir tees (generic eco slogans only; six are built): still to do, a three-panel jungle back print and a hem band repeating a border.
- (Built: all six punk and DIY tees.)
- (Built: the tee finishes, distressed and tie-dye.)
- Anime and game merch (references 54 to 59; licensed characters there, so the look only: our own cast, words and monsters), after the punk tees:
  - (Built: the two-tone merch hoodie with sleeve prints, the Juno back panel, the monster in a burst.)
  - (Built: the two ugly-sweater knits.)
  - (Built: the oversized white tee look.)
- (Built: the seven skate shoes, batch 17.)
- For whoever builds outerwear and casual tops (moodboard batch 5, lines 48 to 50; shapes and styling only, our own colours):
  - A rumpled oversized button shirt with rolled sleeves worn open over a tee, wide cargo trousers with toggled hems, penny loafers, a canvas tote.
  - An 18-look grid of layered Japanese casual outfits: striped knits, oversized coats, waistcoats over long shirts, wide skirts and trousers, flat caps and berets, totes and baskets.
  - A fuzzy suede-and-sherpa zip jacket: brown sherpa trim, seams turned outward, an embroidered chest letter and script (ours), over a hoodie, with a beanie and blue rectangular shades.

### Still to do for the jerseys and knits

- **Sleeve and shoulder marks** for jerseys (numbers, stripes).
- **All-over tiles** for the knits and the squiggle: a repeating tile mapped round the torso and sleeves, with the ribs kept plain.
- **A small chest mark** (a pocket-sized front print with a big back print), and more prints from the later references: our own city-corner back print, a drink-label print with invented text, a one-ink collage; a long-sleeve pocket variant of the tee.

---

### A6: bags, belts, chains and leg straps (built)

`wardrobe/bags.dart` (`bagParts`, `waistParts`). Bags are the `back` slot; belts, wallet chains and leg straps are a new accessory slot, `PartSlot.waist` (budget 68 triangles), so a figure can wear one of each. Both are on the gear page (`Tex.bags` at (32,40,32,12), `Tex.waist` at (32,52,32,12): the page's last free corner), so a character without them is as before. New colour channels `bag`, `bag2`, `bagMetal`, `belt`, `belt2`, `beltMetal` (in `FacetPalette.gear`). Four colourways each, one near the reference at most. The creator lists them under Bags and Belts.

- **Fit:** everything is sized from the figure (`_unit`: the hips-to-spine length) and laid on the clothes as they are: a belt is a hoop round the widest the clothes are at the waist, so over a tee that hangs out it is worn over the tee (as a bum bag is); straps lie on the chest and the back (`chestSurface` and its twin for the back); a leg strap goes round the trouser leg or the bare thigh.
- **Bags:** `bag_bum_colourblock` (three slanted blocks, a zip with a ring pull, a blank label; on a webbing strap round the waist), `bag_mini_backpack_suede` (napped flap, clasp, tassel), `bag_mini_backpack_patent` (hard shine, zip pocket, heart pull; both with two shoulder straps over the front), `bag_round_studded` (a disc with a ring of pyramid studs on a thin cross-body strap), `bag_crossbody_pouch` (a flap pouch with a snap on a wide belt worn across the body; from Hair + clothes 4). 32 to 42 triangles.
- **Waist:** `belt_studded` (two rows of pyramid studs, a frame buckle), `belt_star_buckle` (stars along it, a big plate buckle with a star), `chain_wallet_double` (a thin belt, two chains hanging in curves from the front hip to a wallet at the back pocket), `chain_wallet_dagger` (the same with a dagger charm on a spring), `strap_leg_heart` (a band with eyelets on the left thigh, a heart on a spring), `strap_thigh_holster` (a webbing belt, two straps round the left thigh, a strap between, a flap pouch; from Hair + clothes 4). 26 to 66 triangles.
- **Known limits:** nothing is see-through, so chain gaps are painted dark. The chains themselves do not swing, only the dagger and the heart do. The cross-body strap is flat on the chest and takes no account of a hood or a collar. With a tee that hangs out a belt sits on the tee, above the trousers' own painted belt. A leg strap is on the left leg only.
- Sheets: `flutter test tool/accessory_sheet_test.dart --dart-define=NAME=A6` (bags) and `NAME=A6w` (waist) in `apps/puppet_stage` (close / ways / cast / bodies, with back views).

### Owner Art (built)
Prints redrawn by us with the pen (pixel_kit; `tool/prints/lib/src/designs/tees_owner_art.dart`) after seven of the owner's own pictures. Nothing is sampled or traced from the photos, and the photos are not in the repo. A group of its own: print ids `owner_*`, catalogue `owner_art`; looks `ownerArtOutfits` and `isOwnerArtPrint` in `wardrobe/owner_art.dart` (look ids `owner_art_*`, not in `wardrobeOutfits`). Each picture has one colourway near its original (the first) and the rest are new. A colourway is a print of its own: the id ends in its name.

- **Whole pictures (chest):** `owner_crown_head` (crayon head, struck-out almond eyes, block teeth, a crown; chalk / `_hot` / `_riso`), `owner_stitch_skull` (skull in profile, stitched eye band, lashes, runs of paint, barred teeth, paint thrown over the bone; / `_acid` / `_ice`), `owner_marble_face` (combed paint, two swirled eyes, a yellow grille; / `_sherbet` / `_toxic`), `owner_cone_hat` (ink bust under a striped cone hat; / `_pop` / `_melon`), `owner_spray_frown` (brush and spray face over a haze of spray dots; / `_gum` / `_mint`), `owner_spring_head` (marker blob head with step eyes and a spring; / `_teal` / `_grape`).
- **Back prints:** `owner_spring_head_pet` (the head, its string wandering to the ladybug robot; / `_teal`), and three that are the same either way round: `owner_stitch_skull_twins` (two skulls nose to nose, the scribble cloud between; / `_acid`), `owner_marble_stare` (the eyes and grille, wide; / `_sherbet`), `owner_x_eyes_wide` (struck-out eyes and the frown; / `_duo`).
- **Crops and remixes (chest):** `owner_x_eyes` (just the eyes in spray blots; / `_duo` / `_ember`), `owner_bar_teeth` (just the teeth, as a grin; / `_candy` / `_rust`), `owner_scribble_cloud` (just the cloud; chalk / `_neon`), `owner_step_eyes` (the step eyes big on a block; / `_volt`), `owner_step_eyes_glitch` (rows slid sideways: a bad signal; ultraviolet / `_tape`), `owner_stitch_skull_dots` (the skull through a halftone screen in two inks; cyan-magenta / `_gold`).
- **All-over tiles:** `owner_confetti` (watercolour dabs; / `_rave` / `_own`, which takes the garment's accent and third colour), `owner_splatter` (/ `_acid`), `owner_x_eyes_tile`, `owner_bar_teeth_tile`, `owner_scribble_tile` (these three take the garment's accent).
- **Sleeve hits:** `owner_sleeve_drips` (/ `_pink`), `owner_sleeve_ladybug` (/ `_teal`), `owner_sleeve_marks`, `owner_sleeve_tag` (a small woven tag with W.W.: the only place the signature is used, and optional).
- **On jackets (new):** a back print that is the same either way round (`PrintArt.mirrored`, `jacketBackArtOf`) is painted on the back of `jacket_track_stripe` and `jacket_windbreaker_colourblock` (`JacketLay.backPrint`), open or zipped. Only mirrored ones: an open jacket's shell is one half and its mirror image. It is 15 texels wide there, so at PS1 size it is a badge, not a picture. No older look changes (none had a mirrored back print).
- **Hat and mask:** `hat_bucket_x_eyes` (the bucket hat with two struck-out eyes and a w of a nose embroidered; 4 colourways), `mask_face_grin` (the pleated mask with the barred grin printed on it, bars in the `lens` colour; 4 colourways).
- **Looks (28):** 14 tees, 6 all-overs (tees and long sleeves), 4 hoodies (chest, back and sleeve prints; one with the mask, one with the hat), 4 jackets over tees (2 track suits, 2 windbreakers).
- **Deck graphics (ride_kit):** `ownerSkull`, `ownerMarble`, `ownerSpray`, `ownerSpring` in `packages/ride_kit/lib/src/skateboard/graphics_art.dart`, tall versions with the picture between the trucks, 3 colourways each. Every print is also usable as a ride decal by its id.
- **Known limits:** `owner_scribble_tile` and the scribble cloud are thin lines: clear on the clean page, a texture at PS1 size. The sleeve prints are backwards on one arm (the two sleeves share a picture), so the tag's letters only read on one side.
- Sheets: `flutter test tool/print_sheet_test.dart --dart-define=NAME=OA --dart-define=ONLY=owner_tees_a` (also `owner_tees_b`, `owner_allover`, `owner_hoodies`, `owner_jackets`) in `apps/puppet_stage`; decks: `packages/ride_kit/tool/ride_sheet_test.dart` (`graphics_3_*.png`).

### Street JP (built)

Tee designs of our own after ideas in seven of the owner's street photos from Japan (signs, stickers, a street cat, sprayed walls, a night poster). Nothing is copied from the photos: no real character, person, brand, sticker art or text. The written "signs" are made-up strokes, the words are made up (NO NAP, ZUBO, YOMO, ZAP, MOON SNAX, UP LATE). Prints are drawn with the pen in `tool/prints/lib/src/designs/tees_street_jp.dart` (catalogue `street_jp`, ids `street_*`, 28 prints); looks are in `lib/src/facet/wardrobe/street_jp.dart` (`streetJpOutfits`, ids `street_jp_*`, `isStreetJpPrint`); the creator lists them under Outfits > Street JP.

- **Chest prints (3 colourways each, one close to the idea's photo at most):** `street_no_nap` (our chibi mascot behind a no-napping sign, arms crossed in an X; / `_pop` / `_night`), `street_scrawl` (a marker doodle over a faded, speckled notice in made-up signs; / `_blue` / `_lime`), `street_sticker_bomb` (a heap of our die-cut stickers; / `_candy`), `street_tag_badge` (a round sticker with the tag YOMO and a crown; / `_grape` / `_fire`), `street_wall_cat` (a one-eyed calico on a wall; / `_dusk` / `_mint`), `street_oni_spray` (a sprayed oni with drips on concrete; / `_ember` / `_mint`), `street_moon_snax` (a loud night poster: banner, a star inside the O, sparkles, a price burst; / `_pink` / `_mono`).
- **Back prints:** `street_sticker_row` (/ `_candy`), `street_wall_cat_long` (the cat on a long wall with twigs; / `_dusk`).
- **All-over:** `street_sticker_tile` (/ `_candy`). **Sleeve:** `street_sleeve_signs` (a no-sign and made-up signs; / `_pink`).
- **Looks (27):** 20 tees, 2 all-overs (tee and long sleeve), 3 hoodies, a track suit and a windbreaker over tees.
- **Deck graphics (ride_kit):** `streetOni`, `streetCat` (its tail hangs to the tail of the board), `streetStickers` (all over), `streetPoster` (the poster made tall), in `packages/ride_kit/lib/src/skateboard/graphics_art.dart`, 3 colourways each. Every print is also usable as a ride decal by its id.
- **Known limits:** the small words (NO NAP, ZUBO, UP LATE) are letters 3 texels wide: they read on the clean page and as marks at PS1 size. On the MOON SNAX tee the price burst sits over the end of SNAX. The jackets' backs are plain (no Street JP back print is the same either way round).
- Sheets: `flutter test tool/print_sheet_test.dart --dart-define=NAME=SJ --dart-define=ONLY=street_tees_a` (also `street_tees_b`, `street_tees_c`, `street_more`) in `apps/puppet_stage`; decks: `packages/ride_kit/tool/ride_sheet_test.dart` (`graphics_3_*.png`, `graphics_4_*.png`).

## 4. Environment props and set dressing

| id | Item | Photos | Description for a modeller |
|---|---|---|---|
| `env_boombox_ground` | Boombox on the pavement | B1-6 | Same asset as the held boombox, placed on the kerb, speakers facing out. |
| `env_payphone` | Payphone on a brick wall | B1-6 | Slim steel box on a post: coin slot, keypad (painted 3x4), handset on a cord hook, small shelf, a top sign "PHONE" (original). |
| `env_bodega_front` | Bodega front | B1-6 | Corner shop: green awning with scalloped front, painted sign "BODEGA" with an original logo, window with posters, produce stands outside, roll-down gate. Brick upper floors with fire escape. |
| `env_graffiti_wall` | Graffiti wall | B1-6, B1-7, B1-12, B2-14 | Brick (red `#9C4A3A`) with big bubble letters; speaker mural: stacked speaker boxes with cones painted in black/white outlines on brick (B1-7). Use a texture, not geometry. |
| `env_brick_wall` | Plain brick/cinder block | B2-14, B2-9 | Flat quad with painted bricks, mortar lines. |
| `env_lowrider` | Lowrider car | B3-5 | 70s coupe: long body, vinyl landau roof with an oval opera window, wire-spoke wheels with whitewalls, chrome bumper, burgundy/pink paint `#A0284E`, hood ornament; 400-600 tris. |
| `env_retro_hatchback` | Small retro red hatchback | B2-7 | Boxy 70s compact, round headlights, chrome bumper, plate (original "CM 3"). 300 tris. |
| `env_taxi_road` | Street with moving traffic | B1-13, B1-15 | Roads: lane markings, crossing bars, taxis as boxes. |
| `env_bicycle` | Bicycles (city, with basket) | B1-12 | Frame (4 prisms), two wheels (rings), basket, parked in a row. |
| `env_vending_machines` | Vending machine row | B2-6 | Tall boxes with colourful product grids and lit panels; coin slot. |
| `env_convenience_store` | Convenience store frontage | B2-... (B1-16) | Glass front, tile wall, bright lights, ad posters, bin. |
| `env_posters_wall` | Posters / ticket-style airline poster | B3-7, B4-3 | Wall with colourful luggage-tag grid poster (original code cities), band posters; plain quads. |
| `env_bed_room` | Bed with pink sheets | B4-3 | Low bed with headboard, pillow, pink sheet, bottle, scissors props; poster wall. |
| `env_wood_door_room` | Wood-panel room with yellow door | B3-6 | Plank wall, door with a hook rail, yellow cupboard door with a mirror panel. |
| `env_thrift_racks` | Thrift store racks | B2-5, B3-4 | Rail with hung clothes in many colours; mannequin; shoe wall. |
| `env_mannequin` | Mannequin | B3-4 | Posed mannequin in a printed tee (use the creator for it). |
| `env_stoop` | Brownstone stoop | B3-8 | Stone steps, ornate carved door frame, iron railing with scrolls (painted). |
| `env_stairs_rail` | Stairwell with a railing | B3-11 | Grey siding wall, stairs, metal handrail. |
| `env_rail_guard` | Steel pipe barrier/kerb | B1-15 | White steel hoop railings along a kerb with green/white hazard strips; a place to lean/sit. |
| `env_izakaya_door` | Wooden shopfront with noren curtains | B2-2 | Sliding glass door, white banner curtains with bold shapes, paper price signs (original text), wooden chair with a blue cushion. |
| `env_shoe_shelf` | Closet boot shelf | B3-12 | Shelves with rows of boots (can reuse boot meshes). |
| `env_gold_drape_backdrop` | Photo backdrops | B1-5, B1-10, B1-11, B1-8, B2-11 | Gold crumpled drape, mottled grey/lavender muslin, mottled brown, deep red, studio blue; use as texture planes. |
| `env_park_plaza` | Park with benches | B3-13, B3-14 | Green grass, paths, brick buildings, trees, benches (wooden slats), planters. |
| `env_street_crossing` | Tokyo-style crosswalk and storefronts | B1-12, B1-16 | Zebra stripes, shop signs in vertical neon, vending machines, rail, bikes. |
| `env_gate_planters` | Terracotta tiled patio and planters | B2-9 | Tiles, a big planter pot, brick wall. |
| `env_balcony_rail` | Wrought-iron balcony | B2-... (B2-17) | Railing with scrolls, sky background, yellow wall. |
| `env_school_hall` | School corridor | B2-10, B2-18 | Beige wall, grey baseboard, speckled floor. |
| `env_bench_log` | Log seat | B3-4 | A thick log seat outside a shop. |

Colour/lighting: warm film grain for the East Coast set, daylight blue for Y2K studio, neon night for Tokyo. For the PS1 look use vertex jitter and affine texture warping (engine3d RenderOptions default).

---

## 5. Poses seen (for an animator)

Each pose lists joint intent; "L/R" are the character's. Use the shared skeleton's joint names (neck, shoulder, elbow, wrist, hip, knee, ankle).

| id | Pose | Photos | Key description |
|---|---|---|---|
| `pose_squat_crew` | Crew squat | B1-1, B1-19, B3-13, B2-8 | Knees bent ~120 deg, thighs apart, heels up or flat, elbows rest on knees, hands dangle or flash a gesture; torso leans forward; head turned to camera. Variants: one hand to the cheek, one knee up. |
| `pose_standing_hands_in_pockets` | Hands in pockets | B1-7, B1-5, B1-13, B1-15, B3-8 | Shoulders slightly forward and down, forearms into the pockets at the hip, weight on one leg (hip shifted), head tilted. |
| `pose_hand_cap_brim` | Hand on cap brim | B1-1, B3-2 | One arm up, hand pinching the brim, other arm relaxed; chin down. |
| `pose_lean_rail` | Lean on a rail/kerb | B1-15, B3-11 | One shoulder back against a rail, one foot up on a kerb/step, other leg straight; hand in the pocket. |
| `pose_lean_car` | Lean on a car | B2-7 | Hips on the bumper, arms crossed or one arm across the belly, long legs crossed at the ankles, slight forward chin. |
| `pose_hands_on_hips_wide` | Hands on hips, wide stance | B1-11, B1-8, B2-11 | Feet shoulder-width apart, thumbs hooked in the waist or hands in back pockets; chin lifted. |
| `pose_arms_around_shoulders` | Arms around each other | B1-1, B2-11, B3-13 | Group: one arm over the next person's shoulder, lean toward the camera, staggered rows. |
| `pose_kick_leg_up` | One leg kicked back | B3-12 | Standing on one leg, other knee bent with the foot back, hands tucked in the sleeves, head tilted. |
| `pose_hand_on_head` | Hand on head | B2-12, B2-11 | One arm lifted with the hand behind the head, other arm hanging; looking sideways. |
| `pose_look_down_map` | Reading a map | B2-3 | Both hands hold the map at the chest, elbows out, head down. |
| `pose_arms_up_wave` | Arms up, hands posing | B1-10, B1-5 | Elbows out at shoulder height, hands in gesture (peace, point). |
| `pose_hands_in_hair` | Hand to hair | B3-1 (anime), B2-8 | One hand touches the hair/shoulder, head tilted, hip out. |
| `pose_sit_step` | Sitting on a step | B2-2 | Elbows on knees, knees apart, hands clasped, head up. |
| `pose_sit_bed_slump` | Slumped on a bed | B4-3 | Leaned back on a pillow, knees up, one arm up near the face. |
| `pose_cradle_hug` | Hands clasped at chest | B4-1 | Both hands together at the chest holding an object (star), shoulders up, smile. |
| `pose_hold_to_face` | Hold device at the face | B4-2 | Both hands hold a console up, head tilted down, one sleeve dangling. |
| `pose_shoulder_carry` | Carry on the shoulder | B1-2 | One arm up holding the prop on the shoulder, elbow high, other hand relaxed. |
| `pose_hold_camera_eye` | Camera up to the eye | B1-1, B1-6 | Elbows tucked, camcorder to one eye. |
| `pose_cross_arm_fold` | Arms crossed, tucked | B3-7, B2-7 | Arms folded across the belly, shoulders square. |
| `pose_walk_confident` | Walking toward the camera | B1-3, B2-4 | Long strides with arms swinging, hip roll. |
| `pose_pointing_toward` | Pointing/gesturing | B1-1 | Hand-signals, fingers forming a gesture (see expression set). |
| `pose_bend_over_cap` | Bending head down with a cap | B3-13 | Torso bent with the head down, arm dangling. |
| `pose_hold_lapel` | Holding jacket lapels | B3-8 | Both hands pull the jacket edges open. |
| `pose_jacket_off_shoulder` | Jacket off shoulders | B1-8, B3-1 | Shoulders rolled back so the jacket slides to the elbows; hands in pockets. |

Pose notes: the PS1/low-poly targets use stiff, big poses with wide silhouettes; strong contrapposto (hip shift) reads well even at 800 triangles.

---

## 6. Combined outfits seen (whole looks for the creator presets)

| id | Look | Photos | Pieces |
|---|---|---|---|
| `look_crew_track` | Track-suit crew | B1-1, B1-5 | track jacket + track pants + bucket hat/snapback + gold chain + work boots |
| `look_overall_girl` | Denim overalls girl | B1-7, B1-9, B1-10 | overalls + tee/rugby shirt/sweatshirt + bucket hat + hoops + chunky sneakers |
| `look_windbreaker_boy` | Windbreaker + baggy jeans | B1-20, B2-9, B2-15 | windbreaker + tee + baggy jeans + beanie + retro sneakers |
| `look_varsity_crop` | Varsity crop girl | B1-8 | crop tank + varsity off-shoulder + wide jeans + hoops + belt + white sneakers |
| `look_puffer_carpenter` | Puffer vest + carpenter jeans | B1-11, B1-14 | puffer vest + crop top + big pocket jeans + high-tops |
| `look_harajuku_dots` | Polka Harajuku | B1-12, B2-6 | oversized polka shirt + graphic shorts + crochet beanie + pigtails + runners |
| `look_work_wide` | Workwear wide | B1-13, B1-15, B2-13 | field jacket/suede jacket + overshirt + tee + wide trousers + chunky sneakers + flat cap |
| `look_tie_dye_street` | Tie-dye neon | B1-16, B1-18 | tie-dye long sleeve + patterned baggy pants + dad trainers + choker |
| `look_gothic_tartan` | Tartan gothic | B2-1, B3-2, B3-8 | tartan jacket/skirt + platform shoes + bow/choker + gloves |
| `look_boyband_silver` | Boy band | B2-11 | silver parachute pants + chunky knit + cross chain + chrome sneakers |
| `look_nerd_2006` | 2006 nerd | B2-10, B2-18 | polo/tee + cargos + messenger bag w/ pins + high-tops + glasses |
| `look_grunge_cardigan` | Cardigan grunge | B3-7, B3-12, B3-15 | striped sweater/cardigan + cargos or wide jeans + boots/studded belt |
| `look_preppy_vest` | Sweater vest preppy | B3-9, B3-14 | vest + oxford + pleated skirt + knee socks + headband + backpack |
| `look_anime_dusk` | Anime dusk | B3-1, B3-3, B4-1 | big motif tee + jacket off shoulders + pleated mini + choker + star earrings |
| `look_ps1_hoodie` | PS1 target | B4-2 | oversized hoodie + tie + white mini + long thin legs + white chunky sneakers + belt bag + console |
| `look_y2k_boots` | Mini and boots | B2-7, B2-8 | turtleneck + mini skirt + over-knee boots / platform boots + tiny shades |
| `look_thrift_denim` | Thrift denim | B2-5, B3-4 | denim varsity + khaki shirt + cuffed jeans + skate shoes + beret |
| `look_street_crew` | Streetwear crew | B3-17 | anorak/windbreaker + beanie + hoodie + sneakers |

---

## 7. Counts

| Section | Slot | Items |
|---|---|---|
| 2.1 | hair | 23 |
| 2.2 | headwear (head) | 16 |
| 2.3 | eyewear / earrings / face | 14 |
| 2.4 | neck | 14 |
| 2.5 | tops (tees, shirts, knits, sweats) | 34 |
| 2.6 | outerwear | 17 |
| 2.7 | full-body (overalls, jumper dress) | 3 |
| 2.8 | bottoms (trousers, shorts, skirts) | 26 |
| 2.9 | socks / legwear | 8 |
| 2.10 | shoes | 18 |
| 2.11 | belts, chains, waist | 8 |
| 2.12 | wrists / hands | 8 |
| 2.13 | bags (back) | 12 |
| 2.14 | held props | 12 |
| | **Total wearable/carried items** | **213** |

Also: 28 environment/set items (section 4), 24 poses (section 5), 18 whole looks (section 6), 28 print ideas (section 3), 10 style families (section 1).

---

## 8. Recommended build order

Principle: each group is ~8-12 items that produce at least two complete outfits on their own, using colour channels so one mesh yields many looks. Every group lists the technical need it forces.

### Technical needs (do these once; they affect many items)

- **T1 - Cloth layer system for jackets over tops (DONE for open/zipped jackets, `layer.dart`; the original stripe is a broad bar with a narrow one beside it).** Current tops are single rings with the `under` channel. Add: (a) `neckRing`, `hemRing`, `cuffRing` insets so a tee/hoodie shows under a jacket; (b) a front-open variant (V-opening painted on torso + two flap quads) for zip/button jackets; (c) "layer-1/layer-2" slots of the top part (`top` + `outer`), with the outer mesh scaled ~6% out along ring normals; since there is no depth buffer, use `Node.depthBias` for the inner layer.
- **T2 - Full-body items.** Overalls/jumper dresses span top and bottom: add a part flag `spans: {top, bottom}`; the creator disables the other slots (but keeps an under-layer top as the "wearing under" choice: overalls need a tee/sweat under them).
- **T3 - Per-body shapes (DONE, `fit.dart`).** Each base-set item fits one body; wardrobe items are cut from a `BodyForm`, so they fit every body type. Create a parametric generator from `TorsoRing`/`LimbRing` of S/L/K so one definition produces 3 shapes (the `shapes:` map in `TopPart`/`BottomPart`).
- **T4 - Long hair that clears the shoulders.** Add a `hairClearance` check: torso `shoulderX` + collar height defines a keep-out; long hair hangs outside, hoods and bag straps get a "hair inside/out" toggle. Twin tails: fixed ties + physics-free kinks.
- **T5 - Skirts and pleats.** Pleat ring with N wedges + a hem radius; clipping rule: hem radius at least 1.1x thigh radius at that height; mini length bands (mini, knee, long).
- **T6 - Platform soles and tall soles.** `soleH` up to 1.8x; lugs, welts painted; stacking: trousers fall over the shoe top (leg ring overlapping the shoe height).
- **T7 - Hoods and collars.** Hood ring behind the neck (down) and a hood-up mesh (about 14 tris), swapped through the `head` slot; funnel/stand collars as rings.
- **T8 - Caps with brim variants.** Brim tilt (up/down), backwards flag; snapback/dad/trucker share a crown mesh with different brim.
- **T9 - Waist/belt slot and bag straps.** New `waist` accessory slot; bag straps as thin prisms following the torso rings (cross-body diagonal).
- **T10 - Painted texture library.** One shared pattern painter: plaid/tartan, stripes, jacquard, polka dots, denim wash, corduroy ribs, cable knit, nylon sheen, leather sheen, fur streaks, tiger stripes, camo, tie-dye. Parameterised by `top`, `accent`, `under`.
- **T11 - Print system.** A 40x40 paint region for chest prints, with original designs from section 3.

### Group 1 - "Crew core" (hip hop basics; tests T1, T3, T10) - 12 items
1. `tee_boxy_oversized` (built) 2. `jacket_track_stripe` (built) 3. `pants_track_sidestripe` (built) 4. `jeans_baggy_wide` (built) 5. `hat_bucket_soft` (built) 6. `hat_snapback_flat` (built) 7. `shoe_sneaker_white_chunky` (built) 8. `neck_gold_medallion` (built) 9. `jacket_windbreaker_colourblock` (built) 10. `socks_crew_white` (built) 11. `shoe_work_boot_timber` (built) 12. `hat_beanie_cuff` (built)
Outfits: track crew; windbreaker + baggy jeans + beanie; bucket-hat tee + jeans.

### Group 2 - "Overalls and layers" (T1, T2) - 10 items
1. `overalls_denim_baggy` 2. `overalls_cream_carpenter` 3. `sweat_crew_oversized` 4. `tee_striped_long` 5. `jacket_varsity_leather_sleeve` 6. `tee_crop_tank` 7. `face_earring_hoops` 8. `shoe_work_boot_timber` (done) 9. `jacket_puffer_colourblock` 10. `vest_puffer_sleeveless` 11. `jeans_carpenter_pocket`
Outfits: denim overalls girl; varsity crop; puffer + carpenter.

### Group 3 - "Skirts, knee socks, preppy" (T5) - 10 items
1. `skirt_pleated_mini_plaid` 2. `skirt_pleated_mini_solid` 3. `knit_vest_cable` 4. `shirt_oxford_pinstripe` 5. `socks_knee_black` 6. `hat_headband_sport` 7. `bag_backpack_large` 8. `shoe_platform_mary_jane` 9. `hair_long_straight_center` 10. `hair_twin_tails_long` 11. `neck_choker`
Outfits: preppy; anime pleated look; B4-1 twin tail target.

### Group 4 - "Y2K and anime" (T4, T7) - 10 items
1. `knit_turtleneck` 2. `skirt_mini_straight` 3. `boot_overknee_glossy` 4. `face_tiny_round_tint` 5. `pants_parachute_shiny` 6. `knit_crewneck_chunky` 7. `neck_long_pendant_cross` 8. `hair_blunt_bob_bangs` 9. `hair_blond_swoop_frosted` 10. `shoe_silver_metallic` 11. `hoodie_oversized`
Outfits: boy band; mini + over-knee boots; PS1 target hoodie look.

### Group 5 - "Workwear and Japanese street" (T1, T8) - 10 items
1. `jacket_field_m65` 2. `jacket_suede_boxy` 3. `pants_pleated_wide` 4. `pants_cargo_baggy` 5. `hat_flat_cap_8panel` 6. `shirt_open_collar_print` 7. `shirt_orange_overshirt` 8. `shoe_derby_chunky` 9. `cardigan_plain_black` 10. `hat_trucker_5panel` 11. `shoe_loafer_leather`
Outfits: wide workwear; cardigan + cream trousers; field jacket + cargos.

### Group 6 - "Grunge, nerd, thrift" - 10 items
1. `shirt_flannel_plaid` 2. `jacket_corduroy_trucker` 3. `tee_fitted_baby` 4. `pants_cargo_lowrise_zip` 5. `bag_messenger_pins` 6. `shoe_hightop_canvas` 7. `boot_combat_8eye` 8. `face_thick_rect` 9. `belt_studded` 10. `polo_stripe_chest` 11. `jacket_denim_oversized`
Outfits: 2006 nerd; flannel + shorts + combat boots; thrift denim.

### Group 7 - "Gothic / visual kei / punk" - 9 items
1. `jacket_tartan_dbl` 2. `shoe_creeper` 3. `jacket_biker_leather` 4. `coat_faux_fur_long` 5. `skirt_tulle_layer` 6. `socks_striped` 7. `tights_sheer_lace` 8. `hat_horned_cap_flat` 9. `hair_visual_kei_layered` 10. `jersey_numbered_football` 11. `chain_wallet`

### Group 8 - "Colour pops and extras" - 10 items
`pants_moto_panel`, `pants_tiger_print`, `tee_tie_dye_long`, `shirt_polka_oversized`, `hat_beanie_pattern_slouch`, `hat_durag_bandana`, `coat_duffle_toggle`, `jacket_racing_leather`, `shoe_dad_chunky_grey`, `shoe_runner_pink`.

### Group 9 - props and set (parallel to groups 1-4)
`prop_boombox`, `prop_camcorder`, `env_payphone`, `env_bodega_front`, `env_graffiti_wall`, `env_lowrider`, `prop_sampler_mpc`, `prop_handheld_console`, `env_bed_room`.

### Group 10 - poses
Squat crew, hands in pockets, lean rail, lean car, hand on cap brim, arms around shoulders first (they carry most photos).

---

## 9. Research notes and follow-ups

Items improved by research (generic retail/style-guide searches; text only):
- **Overalls (researched):** crossed back straps with metal buttons or buckles at the bib; bib patch pocket; slanted side pockets; back patch pockets; side button openings.
- **Windbreaker (researched):** hood stowed in the collar; elastic cuffs and hem; drawcord at the hem; two-tone yoke blocks.
- **Bucket hat (researched):** six triangular panels, low crown (about 7.6 cm), brim about 5 cm, sloping down, sewn eyelets (2 per side), unstructured.
- **Flat cap (researched):** eight wedge panels meeting at a top button, stiff peak; rounder crown than the plain flat cap.
- **Duffle coat (researched):** 3-4 toggles with leather/rope loops, large patch pockets (flap optional), square yoke, hood (bucket or flatter), mid-thigh length.
- **Varsity jacket (researched):** wool body + leather sleeves, ribbed collar/cuffs/waistband, snaps, chenille chest letter.
- **Parachute/cargo pants (researched):** low rise, baggy, side cargo pockets, drawstring/toggle ankle.
- **Creeper (researched):** thick uniform sole from heel to toe (about 3-4.5 cm), lace-up round toe; platform soles 5-10 cm for extreme styles.

Still unclear / follow-up looks (search returned only listings without views): the exact back panel layouts of the windbreakers and puffers; how overall straps attach at the back for baggy dropped-crotch styles; side view of the combat boot welt; the back of the biker jacket (belt and rear yoke). Build these from the descriptions above and review in the `character_sheet_test` approval sheets.

Note on research results: one search result page included an embedded instruction to list page facts; it was ignored (not part of the task).
