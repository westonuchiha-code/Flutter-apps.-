import 'dart:convert';
import 'dart:math' as math;

import 'package:character_kit/facet.dart';

import 'catalog_wear.dart';

/// The shades worked out from each base colour: when a base colour is
/// changed its shades are dropped, so they are worked out again.
const shadesOf = <String, List<String>>{
  ColorChannel.skin: [ColorChannel.skinShade],
  ColorChannel.hair: [ColorChannel.hairShade, ColorChannel.hairLight],
  ColorChannel.top: [ColorChannel.topShade],
  ColorChannel.accent: [ColorChannel.accentShade],
  ColorChannel.bottom: [ColorChannel.bottomShade],
  ColorChannel.shoe: [ColorChannel.shoeShade],
  ColorChannel.sock: [ColorChannel.sockShade],
  ColorChannel.outer: [ColorChannel.outerShade],
  ColorChannel.trim: [ColorChannel.trimShade],
  ColorChannel.hat: [ColorChannel.hatShade],
  ColorChannel.metal: [ColorChannel.metalShade],
  ColorChannel.hatAccent: [ColorChannel.hatAccentShade],
};

/// What each colour channel is called in the creator.
const channelLabels = <String, String>{
  ColorChannel.skin: 'Skin',
  ColorChannel.hair: 'Hair',
  ColorChannel.hairRoots: 'Roots',
  ColorChannel.eye: 'Eyes',
  ColorChannel.blush: 'Blush',
  ColorChannel.top: 'Main',
  ColorChannel.accent: 'Accent',
  ColorChannel.under: 'Second',
  ColorChannel.bottom: 'Main',
  ColorChannel.shoe: 'Main',
  ColorChannel.sole: 'Sole',
  ColorChannel.sock: 'Socks',
  ColorChannel.outer: 'Jacket',
  ColorChannel.trim: 'Trim',
  ColorChannel.hat: 'Main',
  ColorChannel.hatAccent: 'Accent',
  ColorChannel.hatTrim: 'Trim',
  ColorChannel.metal: 'Metal',
  ColorChannel.line: 'Outline',
  ColorChannel.frame: 'Frame',
  ColorChannel.frame2: 'Frame 2',
  ColorChannel.lens: 'Lens',
  ColorChannel.lens2: 'Lens 2',
  ColorChannel.frameMetal: 'Frame metal',
  ColorChannel.necklace: 'Necklace',
  ColorChannel.pendant: 'Pendant',
};

String channelLabel(String ch) => channelLabels[ch] ?? wearChannelLabel(ch);

/// A swatch palette for clothes: bold era colours first, then the quiet
/// ones (the owner likes inventive colour over muted copies).
const clothSwatches = <int>[
  0xFFFF7A1A, 0xFFFFC23A, 0xFFF2E82C, 0xFF8CE02C, 0xFF24C8A0, //
  0xFF3CE6FF, 0xFF2E6CF0, 0xFF1F2B8A, 0xFF7A3CD8, 0xFFFF4FA3,
  0xFFE8304A, 0xFF8C1430, 0xFF1F8F8F, 0xFF5A7A2C, 0xFFC8A8F0,
  0xFFFFB0C8, 0xFFF1E6CF, 0xFFF4F4F0, 0xFFB4B8C4, 0xFF6E6E78,
  0xFF2A2A34, 0xFF14141C, 0xFF7A4A2C, 0xFFD9A441,
];

/// The names of [clothSwatches], in the same order.
const clothSwatchNames = <String>[
  'Orange', 'Marigold', 'Lemon', 'Lime', 'Jade', //
  'Cyan', 'Cobalt', 'Navy', 'Violet', 'Hot pink',
  'Red', 'Wine', 'Teal', 'Olive', 'Lilac',
  'Blush', 'Cream', 'White', 'Silver', 'Slate',
  'Charcoal', 'Black', 'Brown', 'Mustard',
];

/// [clothSwatches] with their names.
final clothPalette = <(String, int)>[
  for (var i = 0; i < clothSwatches.length; i++)
    (clothSwatchNames[i], clothSwatches[i]),
];

/// [d] with the colours [set] (ARGB by channel), and the shades of every
/// base colour it changes dropped, plus the channels in [clear].
CharacterDesign withColors(
  CharacterDesign d,
  Map<String, int> set, {
  Iterable<String> clear = const [],
}) {
  final drop = <String>{...clear, for (final ch in set.keys) ...?shadesOf[ch]}
    ..removeAll(set.keys);
  // (Set for the whole character: the slots' own copies go.)
  final all = {...set.keys, ...drop};
  return d.copyWith(
    colors: {
      for (final e in d.colors.entries)
        if (!drop.contains(e.key) && !all.contains(ColorScope.split(e.key)?.$2))
          e.key: e.value,
      ...set,
    },
  );
}

/// [d] with colours set for the clothes of [scope] alone (a null: that
/// slot's part paints its own): the other slots keep theirs, even where
/// they share the channel (see `ColorScope`).
CharacterDesign withScopedColors(
  CharacterDesign d,
  String scope,
  Map<String, int?> set,
) => d.copyWith(
  colors: {
    ...d.colors,
    for (final e in set.entries) ...{
      ColorScope.key(scope, e.key): e.value ?? 0,
      // (Its shade follows it again.)
      for (final sh in shadesOf[e.key] ?? const <String>[])
        if (!set.containsKey(sh)) ColorScope.key(scope, sh): 0,
    },
  },
);

/// [d] without the colours [channels].
CharacterDesign withoutColors(CharacterDesign d, Iterable<String> channels) {
  final drop = channels.toSet();
  return d.copyWith(
    colors: {
      for (final e in d.colors.entries)
        if (!drop.contains(e.key)) e.key: e.value,
    },
  );
}

/// [d] in the colourway [c]: its colours set, and for hair, the light and
/// roots it does not give dropped (they belong to the last colourway).
CharacterDesign withColorway(CharacterDesign d, Colorway c) {
  final hair = c.colors.containsKey(ColorChannel.hair);
  return withColors(
    d,
    c.colors,
    clear: hair ? const [ColorChannel.hairRoots, ColorChannel.hairLight] : [],
  );
}

/// The parts of [slot] that fit [d]'s body type.
List<FacetPart> partsFor(CharacterDesign d, PartSlot slot) =>
    FacetParts.fitting(slot, d.body);

/// Tops that can be worn over another top.
List<TopPart> outerwearFor(CharacterDesign d) => [
  for (final p in partsFor(d, PartSlot.top))
    if (p is TopPart && p.isOuter) p,
];

/// Whether the top [d] wears takes big prints.
bool takesPrints(CharacterDesign d) => FacetParts.top(d.top)?.prints != null;

/// Whether the top [d] wears takes a treatment (the tees so far).
bool takesTreatment(CharacterDesign d) => d.top.startsWith('tee_');

/// Whether the top [d] wears is a jersey (a name and number on its back).
bool isJersey(CharacterDesign d) =>
    FacetParts.top(d.top)?.prints?.defaultBack == jerseyBack ||
    d.backPrint == jerseyBack;

/// The chest prints a top offers: the small painted ones (tees), then the
/// big panel prints and crests.
List<String> frontPrintsFor(CharacterDesign d) => [
  if (takesTreatment(d))
    for (final c in chestPrints) c.id,
  for (final id in printArtIds)
    if (printArt(id)!.kind != 'back') id,
];

List<String> backPrintIds() => [
  jerseyBack,
  for (final id in printArtIds)
    if (printArt(id)!.kind == 'back') id,
];

String printLabel(String id) {
  if (id == jerseyBack) return 'Name and number';
  return chestPrint(id)?.label ?? printArt(id)?.label ?? id;
}

/// [d] made wearable again after a change: parts that do not fit its body
/// swapped for ones that do, prints and treatments the top cannot take
/// dropped, outerwear that cannot go over the top taken off.
CharacterDesign repair(CharacterDesign d) {
  String fit(PartSlot slot, String id) {
    final p = FacetParts.find(slot, id);
    if (p != null && p.fitsBody(d.body)) return id;
    final l = partsFor(d, slot);
    return l.isEmpty ? id : l.first.id;
  }

  var out = d.copyWith(
    hair: fit(PartSlot.hair, d.hair),
    top: fit(PartSlot.top, d.top),
    bottom: fit(PartSlot.bottom, d.bottom),
    shoes: fit(PartSlot.shoes, d.shoes),
    socks: fit(PartSlot.socks, d.socks),
    face: FaceDesign.fromJson({
      ...d.face.toJson(),
      'eyes': fit(PartSlot.eyes, d.face.eyes),
    }),
    accessories: {
      for (final e in d.accessories.entries)
        if (FacetParts.find(e.key, e.value)?.fitsBody(d.body) ?? false)
          e.key: e.value,
    },
  );
  out = withPrints(
    out,
    print:
        takesPrints(out) || chestPrint(out.print) != null && takesTreatment(out)
        ? out.print
        : null,
    backPrint: takesPrints(out) ? out.backPrint : null,
    allOver: takesPrints(out) ? out.allOver : null,
    treatment: takesTreatment(out) ? out.treatment : null,
  );
  final outer = FacetParts.top(out.outer);
  if (out.outer != null &&
      (outer == null || !outer.isOuter || !outer.fitsBody(out.body))) {
    out = out.withoutOuter;
  }
  return out;
}

/// [d] with its prints and treatment set as given (null takes one off:
/// copyWith cannot).
CharacterDesign withPrints(
  CharacterDesign d, {
  required String? print,
  required String? backPrint,
  required String? allOver,
  required String? treatment,
}) {
  final j = d.toJson();
  void put(String k, String? v) => v == null ? j.remove(k) : j[k] = v;
  put('print', print);
  put('backPrint', backPrint);
  put('allOver', allOver);
  put('treatment', treatment);
  return CharacterDesign.fromJson(j);
}

/// [d] with one optional field set or cleared (null) through its JSON.
CharacterDesign withField(CharacterDesign d, String key, Object? value) {
  final j = d.toJson();
  if (value == null) {
    j.remove(key);
  } else {
    j[key] = value;
  }
  return CharacterDesign.fromJson(j);
}

/// [d] with a face field set or cleared (null).
CharacterDesign withFaceField(CharacterDesign d, String key, Object? value) {
  final f = d.face.toJson();
  if (value == null) {
    f.remove(key);
  } else {
    f[key] = value;
  }
  return d.copyWith(face: FaceDesign.fromJson(f));
}

/// [d] with its accessory in [slot] set, or taken off (null).
CharacterDesign withAccessory(CharacterDesign d, PartSlot slot, String? id) =>
    d.copyWith(
      accessories: {
        for (final e in d.accessories.entries)
          if (e.key != slot) e.key: e.value,
        slot: ?id,
      },
    );

/// [d] with outerwear [id] (null: none).
CharacterDesign withOuter(CharacterDesign d, String? id) =>
    id == null ? d.withoutOuter : d.copyWith(outer: id);

/// Small part by part changes for a shuffled body: about half the
/// sliders move, never more than a third of the way.
BodyTweaks _shuffledTweaks(math.Random rnd) {
  var t = const BodyTweaks();
  for (final id in BodyTweaks.ids) {
    if (rnd.nextBool()) {
      t = t.withValue(id, (rnd.nextInt(7) - 3) / 10);
    }
  }
  return t;
}

/// What the randomiser can change: everything, or one tab's worth.
enum Shuffle { all, body, face, hair, clothes, extras, jewels, prints }

CharacterDesign? _shuffleOnce(CharacterDesign d, Shuffle what, int seed) {
  var r = CharacterDesign.random(seed);
  // (A random body must fit the clothes the character keeps.)
  if (what != Shuffle.all && what != Shuffle.body) {
    r = CharacterDesign.random(seed).copyWith(body: d.body);
  }
  Map<String, int> pick(List<String> chs) => {
    for (final ch in chs)
      if (r.colors[ch] != null) ch: r.colors[ch]!,
  };
  final rnd = math.Random(seed);
  final CharacterDesign out = switch (what) {
    Shuffle.all => r.copyWith(name: d.name, tweaks: _shuffledTweaks(rnd)),
    Shuffle.extras => shuffleWear(d, seed),
    Shuffle.prints => shufflePrints(d, seed),
    Shuffle.jewels => shuffleWear(d, seed, slots: shuffledJewels),
    Shuffle.body => withColors(
      d.copyWith(
        body: r.body,
        proportions: r.proportions,
        tweaks: _shuffledTweaks(rnd),
      ),
      pick([ColorChannel.skin]),
    ),
    Shuffle.face => withColors(
      d.copyWith(
        face: FaceDesign.fromJson({
          ...r.face.toJson(),
          // (The ears go with the hair.)
          'ears': d.face.ears,
          if (d.face.beard != null) 'beard': d.face.beard,
        }),
      ),
      pick([ColorChannel.eye]),
    ),
    Shuffle.hair => withColors(
      d.copyWith(
        hair: r.hair,
        face: FaceDesign.fromJson({
          ...d.face.toJson(),
          'ears': FacetParts.hair(r.hair)?.sidePaint ?? d.face.ears,
        }),
      ),
      hairColorways[rnd.nextInt(hairColorways.length)].colors,
      clear: const [ColorChannel.hairRoots, ColorChannel.hairLight],
    ),
    Shuffle.clothes =>
      rnd.nextInt(3) == 0
          ? _randomOutfit(d, rnd)
          : withColors(
              d.withoutOuter.copyWith(
                top: r.top,
                bottom: r.bottom,
                shoes: r.shoes,
                socks: r.socks,
              ),
              pick(const [
                ColorChannel.top,
                ColorChannel.accent,
                ColorChannel.under,
                ColorChannel.bottom,
                ColorChannel.shoe,
                ColorChannel.sole,
              ]),
            ),
  };
  final fixed = repair(out);
  return fixed.validate().isEmpty ? fixed : null;
}

/// [d] with the parts of [what] taken from a random character (the same
/// for the same [seed]); repaired so it can be built, and always valid:
/// a pick that comes out too detailed (over the triangle budget) is
/// thrown away and the next seed tried, and [d] itself is kept if none
/// work.
CharacterDesign shuffle(CharacterDesign d, Shuffle what, int seed) {
  for (var i = 0; i < 40; i++) {
    final out = _shuffleOnce(d, what, seed + i * 7919);
    // (What the character carries is not shuffled.)
    if (out != null) {
      return out
          .withWeapon(WeaponCarry.rightHand, d.rightHand)
          .withWeapon(WeaponCarry.leftForearm, d.leftArm);
    }
  }
  return d.validate().isEmpty ? d : repair(d);
}

CharacterDesign _randomOutfit(CharacterDesign d, math.Random r) {
  final fits = [
    for (final o in wardrobeOutfits)
      if (o.on(d).validate().isEmpty) o,
  ];
  if (fits.isEmpty) return d;
  return fits[r.nextInt(fits.length)].on(d);
}

/// Turns a colour into its HSV parts (hue 0..360, saturation and value
/// 0..1) and back.
(double, double, double) toHsv(int argb) {
  final r = ((argb >> 16) & 255) / 255,
      g = ((argb >> 8) & 255) / 255,
      b = (argb & 255) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  final d = mx - mn;
  var h = 0.0;
  if (d > 0) {
    if (mx == r) {
      h = 60 * (((g - b) / d) % 6);
    } else if (mx == g) {
      h = 60 * ((b - r) / d + 2);
    } else {
      h = 60 * ((r - g) / d + 4);
    }
  }
  if (h < 0) h += 360;
  return (h, mx == 0 ? 0 : d / mx, mx);
}

int fromHsv(double h, double s, double v) {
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

final _notes = <String, String?>{};

/// Why [next] cannot be worn, in plain words, or null when it can (the
/// pickers grey such a choice out and show this under it). [now] is the
/// design as it is, to say what it clashes with.
String? blockedNote(CharacterDesign now, CharacterDesign next) {
  final key = jsonEncode(next.toJson());
  if (_notes.containsKey(key)) {
    final v = _notes.remove(key);
    _notes[key] = v;
    return v;
  }
  var d = next;
  if (d.validate().isNotEmpty) d = repair(d);
  final errors = d.validate();
  final String? note;
  if (errors.isEmpty) {
    note = null;
  } else if (!errors.any((e) => e.contains('triangles'))) {
    note = "Doesn't fit this body";
  } else if (next.outer != null && next.outer == now.outer) {
    note = 'Too bulky with this jacket';
  } else if (next.outer != null) {
    note = 'Too bulky over this top';
  } else {
    note = 'Too much with everything else on';
  }
  _notes[key] = note;
  if (_notes.length > 600) _notes.remove(_notes.keys.first);
  return note;
}

final _ownLashes = <String, bool>{};

/// Whether the eye shape [eyes] draws lashes of its own (with no lash
/// style chosen): some shapes have none, and the Lashes switch alone
/// changes nothing on them.
bool eyesHaveOwnLashes(String eyes) => _ownLashes[eyes] ??= () {
  Object face(bool on) => FacetModel.build(
    junoDesign
        .copyWith(
          face: FaceDesign.fromJson(
            {...junoDesign.face.toJson(), 'eyes': eyes, 'lashes': on}
              ..remove('lashStyle'),
          ),
        )
        .toSpec(),
  ).faces.values.first.join(',');
  return face(true) != face(false);
}();
