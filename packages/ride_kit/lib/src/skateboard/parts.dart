/// The skateboard's slots, colours and ready-made boards.
library;

import '../design.dart';
import '../registry.dart';
import '../stickers.dart';
import 'graphics.dart';
import 'shapes.dart';

/// Bold colours offered first on any channel.
const _bold = <int>[
  0xFFFF3B6B, // raspberry
  0xFFFF7A1A, // orange
  0xFFFFD21F, // sunflower
  0xFFB6F032, // lime
  0xFF1FCB8B, // jade
  0xFF19B5C8, // turquoise
  0xFF2447D6, // cobalt
  0xFF7A3FE0, // violet
  0xFFFF7ACB, // bubblegum
  0xFFFF5A4F, // coral
  0xFFF4EFE2, // cream
  0xFF17171B, // black
];

const _wheelColors = <int>[
  0xFFFF9A1F, // amber
  0xFFE2261C, // red
  0xFF9BE22D, // lime
  0xFFFF4FD0, // magenta
  0xFF39D5E8, // aqua
  0xFFF5F0DE, // bone
  0xFFE8F216, // neon yellow
  0xFF8A4FFF, // grape
  0xFF5FF2C0, // mint
  0xFF2A2A30, // black
];

bool _woodDeck(ItemDesign d) => const {
  'maple',
  'bamboo',
  'walnut',
  'stained',
  'painted',
}.contains(_material(d, 'deck'));
bool _tinted(ItemDesign d) =>
    _hasGraphic(d) ||
    !const {'maple', 'bamboo', 'walnut'}.contains(_material(d, 'deck'));
bool _hasGraphic(ItemDesign d) => (d.parts['graphic'] ?? 'none') != 'none';
bool _typeGraphic(ItemDesign d) => d.parts['graphic'] == 'type';
bool _has(ItemDesign d, String slot, String addOn) =>
    d.addOns[slot]?.contains(addOn) ?? false;
bool _hasRails(ItemDesign d) => _has(d, 'deck', 'rails');
bool _hasGuards(ItemDesign d) =>
    _has(d, 'deck', 'skid') || _has(d, 'deck', 'noseGuard');
bool _hasCopers(ItemDesign d) => _has(d, 'trucks', 'copers');
bool _laminate(ItemDesign d) => _material(d, 'deck') == 'laminate';
bool _dyed(ItemDesign d) =>
    _woodDeck(d) && (d.styles['edge'] ?? 'natural') != 'natural';
bool _hasGrip(ItemDesign d) => (d.parts['grip'] ?? 'full') != 'none';
bool _twoGrips(ItemDesign d) =>
    const {'split', 'splitLong', 'checker', 'zigzag'}.contains(d.parts['grip']);
bool _tintedTruck(ItemDesign d) =>
    const {'anodized', 'painted'}.contains(_material(d, 'trucks'));
bool _hasRisers(ItemDesign d) => (d.parts['risers'] ?? 'none') != 'none';
bool _marked(ItemDesign d) => d.styles['bolts'] == 'marked';
String _material(ItemDesign d, String slot) =>
    d.materials[slot] ??
    skateboardType.slot(RideSlotKind.material, slot)!.start;

/// The skateboard.
final skateboardType = RideType(
  id: 'skateboard',
  label: 'Skateboard',
  areas: const [
    RideArea('deck', 'Deck', 'underside'),
    RideArea('graphic', 'Graphic', 'underside'),
    RideArea('grip', 'Grip', 'deck top'),
    RideArea('trucks', 'Trucks', 'trucks'),
    RideArea('wheels', 'Wheels', 'wheels'),
  ],
  shots: const ['full', 'deck top', 'underside', 'side', 'trucks', 'wheels'],
  surfaces: const [
    RideSurface('deckTop', 'Deck top', 'deck top'),
    RideSurface('deckBottom', 'Deck underside', 'underside'),
  ],
  stickers: [for (final s in rideStickers) (s.id, s.label)],
  slots: [
    RideSlot(RideSlotKind.part, 'graphic', 'Graphic', [
      const RideOption('none', 'None'),
      for (final g in deckGraphics)
        RideOption(
          g.id,
          g.label,
          note: g.note,
          colorways: [
            for (final (name, k) in g.ways)
              RideColorway(name, {
                'deck': k.deck,
                'art1': k.a,
                'art2': k.b,
                'art3': k.c,
              }),
          ],
        ),
      const RideOption(
        ownArt,
        'Paint your own',
        note: 'Your own painting, 40 by 128, on the deck\'s colour.',
      ),
    ], area: 'graphic'),
    const RideSlot(
      RideSlotKind.style,
      'graphicTop',
      'Graphic on top too',
      [
        RideOption('off', 'Underside only'),
        RideOption('on', 'Top too', note: 'Shows where there is no grip.'),
      ],
      area: 'graphic',
      when: _hasGraphic,
    ),
    RideSlot(
      RideSlotKind.style,
      'word',
      'Word',
      [for (final w in graphicWords) RideOption(w, w)],
      area: 'graphic',
      when: _typeGraphic,
    ),
    const RideSlot(RideSlotKind.style, 'wear', 'Wear', [
      RideOption('new', 'New'),
      RideOption('scuffed', 'Scuffed'),
      RideOption(
        'thrashed',
        'Thrashed',
        note: 'Scratched graphic, chipped ends, worn grip.',
      ),
    ], area: 'deck'),
    const RideSlot(RideSlotKind.addOn, 'deck', 'Deck extras', [
      RideOption('rails', 'Rails', era: '80s'),
      RideOption('skid', 'Tail skid plate', era: '80s'),
      RideOption('noseGuard', 'Nose guard', era: '80s'),
    ], area: 'deck'),
    const RideSlot(RideSlotKind.addOn, 'trucks', 'Truck extras', [
      RideOption('copers', 'Copers', era: '80s', note: 'Sleeves to grind on.'),
    ], area: 'trucks'),
    RideSlot(RideSlotKind.part, 'shape', 'Deck shape', [
      for (final s in deckShapes)
        RideOption(s.id, s.label, era: s.era, note: s.note),
    ], area: 'deck'),
    const RideSlot(RideSlotKind.material, 'deck', 'Deck material', [
      RideOption('maple', 'Maple', note: 'Bare wood, its plies on the edge.'),
      RideOption('bamboo', 'Bamboo'),
      RideOption('walnut', 'Walnut'),
      RideOption('stained', 'Stained wood', note: 'The grain shows through.'),
      RideOption('painted', 'Painted'),
      RideOption(
        'laminate',
        'Striped laminate',
        era: '70s',
        note: 'Strips of two woods side by side.',
      ),
      RideOption('plastic', 'Solid plastic', era: '70s'),
      RideOption('clear', 'Clear plastic', era: '70s'),
    ], area: 'deck'),
    const RideSlot(
      RideSlotKind.style,
      'edge',
      'Plies',
      [
        RideOption('natural', 'Natural'),
        RideOption('dyed', 'Dyed stripes'),
        RideOption('solid', 'All dyed'),
      ],
      area: 'deck',
      when: _woodDeck,
    ),
    const RideSlot(RideSlotKind.part, 'grip', 'Grip tape', [
      RideOption('full', 'Full sheet'),
      RideOption('none', 'None'),
      RideOption('split', 'Two-tone, split across'),
      RideOption('splitLong', 'Two-tone, split down the middle'),
      RideOption('checker', 'Two-tone checks'),
      RideOption('zigzag', 'Zigzag cut'),
      RideOption('stripe', 'Cut line down the middle'),
      RideOption('bars', 'Cut bars'),
      RideOption('strips', 'Three strips', era: '70s'),
      RideOption('pads', 'Two pads', era: '70s'),
    ], area: 'grip'),
    const RideSlot(RideSlotKind.style, 'bolts', 'Bolts', [
      RideOption('plain', 'All the same'),
      RideOption('marked', 'One marks the nose'),
    ], area: 'grip'),
    const RideSlot(RideSlotKind.part, 'trucks', 'Trucks', [
      RideOption('modern', 'Standard kingpin'),
      RideOption(
        'vintage',
        'Roller-skate',
        era: '70s',
        note: 'Chunky plate, fat cushions.',
      ),
      RideOption(
        'longboard',
        'Reverse kingpin',
        era: '90s+',
        note: 'Cushions facing out, for carving.',
      ),
    ], area: 'trucks'),
    const RideSlot(RideSlotKind.style, 'trucks', 'Truck width', [
      RideOption('regular', 'As wide as the deck'),
      RideOption('narrow', 'Narrow'),
      RideOption('wide', 'Wide'),
    ], area: 'trucks'),
    const RideSlot(RideSlotKind.material, 'trucks', 'Truck finish', [
      RideOption('raw', 'Raw cast'),
      RideOption('polished', 'Polished'),
      RideOption('gold', 'Gold'),
      RideOption('roseGold', 'Rose gold'),
      RideOption('black', 'Black'),
      RideOption('anodized', 'Anodised'),
      RideOption('painted', 'Painted'),
    ], area: 'trucks'),
    const RideSlot(RideSlotKind.part, 'risers', 'Riser pads', [
      RideOption('none', 'None'),
      RideOption('thin', 'Thin'),
      RideOption('thick', 'Thick'),
    ], area: 'trucks'),
    const RideSlot(RideSlotKind.part, 'wheels', 'Wheels', [
      RideOption('street', 'Street', era: '90s+', note: 'Small and narrow.'),
      RideOption('cruiser', 'Cruiser', note: 'Wider and taller.'),
      RideOption('vintage', 'Wide urethane', era: '70s'),
      RideOption(
        'rollerSkate',
        'Roller-skate',
        era: '60s',
        note: 'Small, narrow, loud.',
      ),
      RideOption('conical', 'Conical', era: '80s', note: 'A dished side.'),
      RideOption('longboard', 'Longboard', era: '90s+', note: 'Big core.'),
    ], area: 'wheels'),
    const RideSlot(RideSlotKind.style, 'wheels', 'Wheel size', [
      RideOption('medium', 'Medium'),
      RideOption('small', 'Small'),
      RideOption('large', 'Large'),
    ], area: 'wheels'),
    const RideSlot(RideSlotKind.material, 'wheels', 'Wheel compound', [
      RideOption('hard', 'Hard', note: 'Glossy, one sharp glint.'),
      RideOption('soft', 'Soft', note: 'Satin and gummy.'),
      RideOption('translucent', 'Translucent urethane'),
      RideOption('clay', 'Clay', era: '60s', note: 'Chalky and speckled.'),
      RideOption('steel', 'Steel', era: '60s'),
    ], area: 'wheels'),
  ],
  channels: const [
    RideChannel('deck', 'Deck', 0xFF2447D6, _bold, area: 'deck', when: _tinted),
    RideChannel(
      'deck2',
      'Second strip',
      0xFFFFD21F,
      _bold,
      area: 'deck',
      when: _laminate,
    ),
    RideChannel(
      'art1',
      'Graphic colour 1',
      0xFFFF3B6B,
      _bold,
      area: 'graphic',
      when: _hasGraphic,
    ),
    RideChannel(
      'art2',
      'Graphic colour 2',
      0xFFFFD21F,
      _bold,
      area: 'graphic',
      when: _hasGraphic,
    ),
    RideChannel(
      'art3',
      'Graphic colour 3',
      0xFF19B5C8,
      _bold,
      area: 'graphic',
      when: _hasGraphic,
    ),
    RideChannel(
      'rail',
      'Rails',
      0xFFFF3B6B,
      _bold,
      area: 'deck',
      when: _hasRails,
    ),
    RideChannel(
      'guard',
      'Skid plate and nose guard',
      0xFFFFD21F,
      _bold,
      area: 'deck',
      when: _hasGuards,
    ),
    RideChannel(
      'coper',
      'Copers',
      0xFFB6F032,
      _bold,
      area: 'trucks',
      when: _hasCopers,
    ),
    RideChannel(
      'ply',
      'Dyed plies',
      0xFFFF3B6B,
      _bold,
      area: 'deck',
      when: _dyed,
    ),
    RideChannel(
      'griptape',
      'Grip tape',
      0xFF1B1B1F,
      [0xFF1B1B1F, ..._bold],
      area: 'grip',
      when: _hasGrip,
    ),
    RideChannel(
      'griptape2',
      'Second grip tape',
      0xFFFF7ACB,
      _bold,
      area: 'grip',
      when: _twoGrips,
    ),
    RideChannel('bolt', 'Bolts', 0xFFC0C4CC, [
      0xFFC0C4CC,
      0xFF2E2E34,
      0xFFD8A83A,
      ..._bold,
    ], area: 'grip'),
    RideChannel(
      'boltMark',
      'Nose bolt',
      0xFFFF3B6B,
      _bold,
      area: 'grip',
      when: _marked,
    ),
    RideChannel(
      'truck',
      'Trucks',
      0xFF7A3FE0,
      _bold,
      area: 'trucks',
      when: _tintedTruck,
    ),
    RideChannel('bushing', 'Bushings', 0xFFFF7A1A, _bold, area: 'trucks'),
    RideChannel(
      'riser',
      'Riser pads',
      0xFF17171B,
      _bold,
      area: 'trucks',
      when: _hasRisers,
    ),
    RideChannel('wheel', 'Wheels', 0xFFFF9A1F, _wheelColors, area: 'wheels'),
    RideChannel('core', 'Wheel cores', 0xFFF4EFE2, _bold, area: 'wheels'),
    RideChannel('bearing', 'Bearing shields', 0xFF2E2E34, [
      0xFF2E2E34,
      0xFFC0C4CC,
      ..._bold,
    ], area: 'wheels'),
  ],
  start: skateboardPresets.first,
  presets: skateboardPresets,
);

ItemDesign _board(
  String name, {
  required String shape,
  required String deck,
  String edge = 'natural',
  String grip = 'full',
  String bolts = 'plain',
  String trucks = 'modern',
  String width = 'regular',
  String finish = 'raw',
  String risers = 'none',
  required String wheels,
  String size = 'medium',
  String compound = 'hard',
  String graphic = 'none',
  String graphicTop = 'off',
  String word = 'ZORBO',
  String wear = 'new',
  List<String> deckExtras = const [],
  bool copers = false,
  List<ItemDecal> decals = const [],
  Map<String, int> colors = const {},
}) => ItemDesign(
  type: 'skateboard',
  name: name,
  decals: decals,
  addOns: {
    if (deckExtras.isNotEmpty) 'deck': deckExtras,
    if (copers) 'trucks': ['copers'],
  },
  parts: {
    'graphic': graphic,
    'shape': shape,
    'grip': grip,
    'trucks': trucks,
    'risers': risers,
    'wheels': wheels,
  },
  styles: {
    'graphicTop': graphicTop,
    'word': word,
    'wear': wear,
    'edge': edge,
    'bolts': bolts,
    'trucks': width,
    'wheels': size,
  },
  materials: {'deck': deck, 'trucks': finish, 'wheels': compound},
  colors: colors,
);

/// Ready-made boards, one for most shapes, each in its own bold
/// colourway.
final skateboardPresets = <ItemDesign>[
  _board(
    'Bubblegum Pop',
    shape: 'popsicle',
    deck: 'painted',
    edge: 'dyed',
    grip: 'checker',
    bolts: 'marked',
    finish: 'polished',
    wheels: 'street',
    graphic: 'kawaii',
    decals: [
      ItemDecal(
        part: 'deckBottom',
        art: 'star',
        u: 0.3,
        v: 0.9,
        size: 0.34,
        turn: 0.4,
      ),
      ItemDecal(
        part: 'deckTop',
        art: 'word:GLOMP',
        u: 0.5,
        v: 0.5,
        size: 1.5,
        turn: -1.5708,
      ),
    ],
    colors: {
      'art1': 0xFFF4EFE2,
      'art2': 0xFFFF3B6B,
      'art3': 0xFFFFD21F,
      'deck': 0xFFFF7ACB,
      'ply': 0xFF19B5C8,
      'griptape': 0xFF17171B,
      'griptape2': 0xFF7A3FE0,
      'boltMark': 0xFFFFD21F,
      'bushing': 0xFFFFD21F,
      'wheel': 0xFFF5F0DE,
      'core': 0xFF19B5C8,
      'bearing': 0xFFFF3B6B,
    },
  ),
  _board(
    'Sidewalk Plank',
    shape: 'plank',
    deck: 'stained',
    grip: 'strips',
    trucks: 'vintage',
    width: 'narrow',
    wheels: 'rollerSkate',
    compound: 'clay',
    wear: 'scuffed',
    colors: {
      'deck': 0xFF19B5C8,
      'griptape': 0xFFFF3B6B,
      'bushing': 0xFFFFD21F,
      'wheel': 0xFFE8663A,
      'core': 0xFFF4EFE2,
      'bearing': 0xFFC0C4CC,
    },
  ),
  _board(
    'Honey Stripe',
    shape: 'kicktail',
    deck: 'laminate',
    grip: 'none',
    trucks: 'vintage',
    finish: 'polished',
    wheels: 'vintage',
    compound: 'translucent',
    colors: {
      'deck': 0xFF7A3FE0,
      'deck2': 0xFFFFD21F,
      'bushing': 0xFFE2261C,
      'wheel': 0xFFFF9A1F,
      'core': 0xFFF4EFE2,
      'bearing': 0xFFC0C4CC,
    },
  ),
  _board(
    'Coral Fish',
    shape: 'fishtail',
    deck: 'plastic',
    grip: 'none',
    trucks: 'vintage',
    width: 'narrow',
    finish: 'painted',
    wheels: 'vintage',
    compound: 'translucent',
    colors: {
      'deck': 0xFFFF5A4F,
      'truck': 0xFFF4EFE2,
      'bushing': 0xFF19B5C8,
      'wheel': 0xFF9BE22D,
      'core': 0xFFF4EFE2,
      'bearing': 0xFFC0C4CC,
    },
  ),
  _board(
    'Glass Swallow',
    shape: 'swallowtail',
    deck: 'clear',
    grip: 'strips',
    finish: 'gold',
    risers: 'thin',
    wheels: 'vintage',
    size: 'small',
    compound: 'translucent',
    colors: {
      'deck': 0xFF39D5E8,
      'griptape': 0xFF17171B,
      'bolt': 0xFFD8A83A,
      'bushing': 0xFFFF4FD0,
      'riser': 0xFFFF4FD0,
      'wheel': 0xFFFF4FD0,
      'core': 0xFFF4EFE2,
      'bearing': 0xFFD8A83A,
    },
  ),
  _board(
    'Cobalt Pig',
    shape: 'pig',
    deck: 'painted',
    edge: 'dyed',
    grip: 'split',
    finish: 'anodized',
    risers: 'thick',
    wheels: 'conical',
    graphic: 'skull',
    deckExtras: ['rails', 'skid', 'noseGuard'],
    copers: true,
    colors: {
      'art1': 0xFFFFD21F,
      'art2': 0xFFFF7ACB,
      'art3': 0xFF19B5C8,
      'rail': 0xFFFF7ACB,
      'guard': 0xFFE8F216,
      'coper': 0xFFFF7A1A,
      'deck': 0xFF2447D6,
      'ply': 0xFFFFD21F,
      'griptape': 0xFFFF7A1A,
      'griptape2': 0xFFFF7ACB,
      'truck': 0xFF7A3FE0,
      'bushing': 0xFFFFD21F,
      'riser': 0xFFE2261C,
      'wheel': 0xFFE8F216,
      'core': 0xFFFF4FD0,
      'bearing': 0xFF2E2E34,
    },
  ),
  _board(
    'Night Hammer',
    shape: 'hammerhead',
    deck: 'walnut',
    edge: 'dyed',
    grip: 'zigzag',
    finish: 'black',
    risers: 'thin',
    wheels: 'conical',
    size: 'large',
    graphic: 'flames',
    wear: 'thrashed',
    deckExtras: ['rails'],
    colors: {
      'art1': 0xFFE2261C,
      'art2': 0xFFFF7A1A,
      'art3': 0xFFFFD21F,
      'rail': 0xFF5FF2C0,
      'ply': 0xFFE2261C,
      'griptape': 0xFF17171B,
      'griptape2': 0xFF1FCB8B,
      'bolt': 0xFF2E2E34,
      'bushing': 0xFFFF7A1A,
      'riser': 0xFF5FF2C0,
      'wheel': 0xFF5FF2C0,
      'core': 0xFF17171B,
      'bearing': 0xFFFF7A1A,
    },
  ),
  _board(
    'Tide Runner',
    shape: 'longboard',
    deck: 'bamboo',
    grip: 'stripe',
    trucks: 'longboard',
    width: 'wide',
    finish: 'anodized',
    wheels: 'longboard',
    compound: 'translucent',
    graphic: 'sakura',
    colors: {
      'art1': 0xFFFF7ACB,
      'art2': 0xFFE2261C,
      'art3': 0xFF0E5A6A,
      'griptape': 0xFF0E8F9A,
      'truck': 0xFFE2261C,
      'bushing': 0xFFFFD21F,
      'wheel': 0xFFFF7A1A,
      'core': 0xFF2447D6,
      'bearing': 0xFFC0C4CC,
    },
  ),
  _board(
    'Sunny Mini',
    shape: 'cruiser',
    deck: 'plastic',
    grip: 'none',
    bolts: 'marked',
    finish: 'painted',
    wheels: 'cruiser',
    compound: 'soft',
    colors: {
      'deck': 0xFFFFD21F,
      'truck': 0xFF19B5C8,
      'bolt': 0xFF19B5C8,
      'boltMark': 0xFFFF3B6B,
      'bushing': 0xFFFF3B6B,
      'wheel': 0xFF8A4FFF,
      'core': 0xFFF4EFE2,
      'bearing': 0xFF19B5C8,
    },
  ),
  _board(
    'Jade Pin',
    shape: 'pintail',
    deck: 'stained',
    edge: 'solid',
    grip: 'splitLong',
    trucks: 'longboard',
    finish: 'roseGold',
    wheels: 'cruiser',
    size: 'large',
    compound: 'soft',
    graphic: 'floral',
    colors: {
      'art1': 0xFFFF3B6B,
      'art2': 0xFFFFD21F,
      'art3': 0xFF2447D6,
      'deck': 0xFF1FCB8B,
      'ply': 0xFFFF7A1A,
      'griptape': 0xFF2447D6,
      'griptape2': 0xFFF4EFE2,
      'bushing': 0xFF7A3FE0,
      'wheel': 0xFFFF5A4F,
      'core': 0xFFFFD21F,
      'bearing': 0xFF2E2E34,
    },
  ),
  _board(
    'Zorbo Loud',
    shape: 'popsicle',
    deck: 'painted',
    graphic: 'type',
    graphicTop: 'on',
    grip: 'bars',
    finish: 'gold',
    wheels: 'street',
    wear: 'scuffed',
    colors: {
      'deck': 0xFFFFD21F,
      'art1': 0xFFFF3B6B,
      'art2': 0xFF17171B,
      'art3': 0xFF2447D6,
      'griptape': 0xFF2447D6,
      'bushing': 0xFFFF3B6B,
      'wheel': 0xFFFF3B6B,
      'core': 0xFFFFD21F,
      'bearing': 0xFF2447D6,
    },
  ),
  _board(
    'Hypno Wing',
    shape: 'wingtail',
    deck: 'painted',
    edge: 'solid',
    graphic: 'spiral',
    grip: 'stripe',
    finish: 'painted',
    risers: 'thin',
    wheels: 'conical',
    deckExtras: ['rails', 'noseGuard', 'skid'],
    copers: true,
    colors: {
      'deck': 0xFF19B5C8,
      'art1': 0xFFFF5A4F,
      'art2': 0xFFB6F032,
      'art3': 0xFF2447D6,
      'ply': 0xFFFF5A4F,
      'griptape': 0xFF2447D6,
      'truck': 0xFFF4EFE2,
      'bushing': 0xFFB6F032,
      'riser': 0xFFFF5A4F,
      'rail': 0xFFB6F032,
      'guard': 0xFFFF5A4F,
      'coper': 0xFF2447D6,
      'wheel': 0xFFFF5A4F,
      'core': 0xFFB6F032,
      'bearing': 0xFF2447D6,
    },
  ),
  _board(
    'Nebula Coffin',
    shape: 'coffin',
    deck: 'painted',
    edge: 'dyed',
    graphic: 'galaxy',
    grip: 'splitLong',
    finish: 'anodized',
    wheels: 'cruiser',
    compound: 'translucent',
    colors: {
      'deck': 0xFFFF7A1A,
      'art1': 0xFFFF3BB0,
      'art2': 0xFF19B5C8,
      'art3': 0xFF1A1440,
      'ply': 0xFFFF3BB0,
      'griptape': 0xFF1A1440,
      'griptape2': 0xFF19B5C8,
      'truck': 0xFF19B5C8,
      'bushing': 0xFFFF7A1A,
      'wheel': 0xFFFF3BB0,
      'core': 0xFFF4EFE2,
      'bearing': 0xFF19B5C8,
    },
  ),
];
