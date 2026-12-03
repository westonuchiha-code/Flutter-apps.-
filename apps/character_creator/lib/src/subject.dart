import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart' as cat;
import 'render.dart';

/// Something the creator edits: the character, or later an item it holds
/// or rides (a skateboard, a bike, a motor scooter). Each has its own
/// design type [D] (plain data, saved as JSON of its own [kind] in the
/// Asset Locker), its own categories and pages, colour channels, prints,
/// camera shots and pictures. The editor's screens (top bar, pages,
/// grids, swatches, preview, thumbnails, undo, save) only go through this.
///
/// See README.md, "Rides and other items".
abstract class EditSubject<D> {
  const EditSubject();

  /// The Asset Locker kind its designs are saved as ('character', 'ride').
  String get kind;

  /// What the switch in the title bar calls it, and its icon.
  String get label;
  IconData get icon;

  /// What a new one starts as.
  D get start;

  /// What is wrong with [d] in words (empty: it can be built).
  List<String> validate(D d);

  /// [d] made buildable after a change (parts that do not fit swapped).
  D repair(D d);

  /// [d] with the parts of [area] (a category id, or null: everything)
  /// picked at random (the same for the same [seed]).
  D shuffle(D d, String? area, int seed);

  Map<String, Object?> toJson(D d);
  D fromJson(Object? json);

  /// The name it is saved under.
  String nameOf(D d);

  /// Builds the model off the UI thread (meshes and painted pictures:
  /// plain data that can cross isolates).
  Future<Object> buildModel(D d, FacetLook look);

  /// Puts a built model in a scene (textures made on the UI thread).
  Future<SubjectView> show(Object model);
}

/// A subject in a scene: its root node, and where each named shot
/// ([Framing] for characters; a ride adds its own, such as 'deck top',
/// 'wheels', 'underside') looks from.
abstract class SubjectView {
  Node get root;
  ({double y, double span, double pitch, double yaw}) shot(String framing);

  /// Idle motion (a character breathing, wheels turning) at [time].
  void animate(double time, double dt) {}
  void dispose();
}

/// The character as an [EditSubject] (the pages themselves are in
/// tabs.dart; they still take [CharacterDesign] directly).
class CharacterSubject extends EditSubject<CharacterDesign> {
  const CharacterSubject(this.factory);
  final ModelFactory factory;

  @override
  String get kind => CharacterDesign.kind;
  @override
  String get label => 'Character';
  @override
  IconData get icon => Icons.person;
  @override
  CharacterDesign get start => junoDesign.copyWith(name: 'Juno');
  @override
  List<String> validate(CharacterDesign d) => d.validate();
  @override
  CharacterDesign repair(CharacterDesign d) => cat.repair(d);
  @override
  CharacterDesign shuffle(CharacterDesign d, String? area, int seed) =>
      cat.shuffle(
        d,
        cat.Shuffle.values.firstWhere(
          (s) => s.name == area,
          orElse: () => cat.Shuffle.all,
        ),
        seed,
      );
  @override
  Map<String, Object?> toJson(CharacterDesign d) => d.toJson();
  @override
  CharacterDesign fromJson(Object? json) => CharacterDesign.fromJson(json);
  @override
  String nameOf(CharacterDesign d) => d.name;
  @override
  Future<Object> buildModel(CharacterDesign d, FacetLook look) =>
      factory.build(d, look);
  @override
  Future<SubjectView> show(Object model) async =>
      _CharacterView(await instantiateFacet(model as FacetModel));
}

class _CharacterView extends SubjectView {
  _CharacterView(this.c);
  final FacetCharacter c;

  @override
  Node get root => c.root;

  @override
  ({double y, double span, double pitch, double yaw}) shot(String framing) =>
      shotOf(
        c.model.spec,
        Framing.values.firstWhere(
          (f) => f.name == framing,
          orElse: () => Framing.full,
        ),
      );

  @override
  void animate(double time, double dt) => c.animate(time);

  @override
  void dispose() => c.dispose();
}

/// What the title bar's switch offers; rides are planned (README.md).
enum SubjectKind { character, rides }

/// A decal or sticker placed on an item: a print ([art]: a `PrintArt` id,
/// a word print, or a Locker picture's id) on a [part], where ([u], [v],
/// 0..1 across the part's surface), how big, turned and mirrored.
class ItemDecal {
  const ItemDecal({
    required this.part,
    required this.art,
    this.u = 0.5,
    this.v = 0.5,
    this.size = 0.3,
    this.turn = 0,
    this.mirror = false,
  });
  final String part, art;
  final double u, v, size, turn;
  final bool mirror;

  Map<String, Object?> toJson() => {
    'part': part,
    'art': art,
    'u': u,
    'v': v,
    'size': size,
    'turn': turn,
    if (mirror) 'mirror': true,
  };

  factory ItemDecal.fromJson(Map j) => ItemDecal(
    part: j['part'] as String? ?? '',
    art: j['art'] as String? ?? '',
    u: (j['u'] as num?)?.toDouble() ?? 0.5,
    v: (j['v'] as num?)?.toDouble() ?? 0.5,
    size: (j['size'] as num?)?.toDouble() ?? 0.3,
    turn: (j['turn'] as num?)?.toDouble() ?? 0,
    mirror: j['mirror'] == true,
  );
}

/// An item as the creator will make one (a ride: skateboard, bike, motor
/// scooter; later more): plain data saved as its own Locker [kind]. The
/// part kit (planned: packages/ride_kit) registers, per item [type], its
/// slots, and per slot the parts with their styles, materials, colour
/// channels, decal surfaces and camera shot.
///
/// - [parts]: the part in each slot by id (skateboard: 'shape', 'deck',
///   'grip', 'trucks', 'wheels', 'bearings', 'risers'; bike: 'frame',
///   'wheels', 'spokes', 'tyres', 'bars', 'grips', 'seat'; scooter:
///   'body', 'seat', 'mirrors', 'windscreen', 'tyres').
/// - [styles]: a style within a part (spokes: 'straight', 'radial';
///   mirror shape: 'round', 'square', 'teardrop'; paint job: 'twoTone',
///   'stripes').
/// - [materials]: what a slot is made of or finished as (deck 'maple'
///   'bamboo' 'painted'; seat 'vinyl' 'leather' 'sparkle'; trucks
///   'raw' 'polished' 'painted'; any `FabricFinish` name too).
/// - [colors]: by channel name, as the character's (frame, frame2,
///   wheel, spoke, beads, tassel, grip, seat, body, body2, stripe,
///   mirror, deck, griptape, truck, tyre...).
/// - [decals]: graphics, decals, pinstripes and stickers, placed.
/// - [addOns]: optional extras by slot, any number (bike: 'pegs', 'pads',
///   'basket', 'tassels', 'beads'; scooter: 'topBox', 'rack', 'flag',
///   'charm', 'stickers'; skateboard: 'risers', 'rails').
class ItemDesign {
  const ItemDesign({
    required this.type,
    this.name = 'Ride',
    this.parts = const {},
    this.styles = const {},
    this.materials = const {},
    this.colors = const {},
    this.decals = const [],
    this.addOns = const {},
  });

  static const kind = 'ride';
  static const version = 1;

  /// 'skateboard', 'bike', 'scooter' (later more).
  final String type;
  final String name;
  final Map<String, String> parts, styles, materials;
  final Map<String, int> colors;
  final List<ItemDecal> decals;
  final Map<String, List<String>> addOns;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'version': version,
    'type': type,
    'name': name,
    'parts': parts,
    if (styles.isNotEmpty) 'styles': styles,
    if (materials.isNotEmpty) 'materials': materials,
    'colors': colors,
    if (decals.isNotEmpty) 'decals': [for (final d in decals) d.toJson()],
    if (addOns.isNotEmpty) 'addOns': addOns,
  };

  factory ItemDesign.fromJson(Object? j) {
    if (j is! Map || j['kind'] != kind) {
      throw const FormatException('Not a ride');
    }
    Map<String, String> strings(Object? m) => {
      if (m is Map)
        for (final e in m.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
    };
    return ItemDesign(
      type: j['type'] as String? ?? 'skateboard',
      name: j['name'] as String? ?? 'Ride',
      parts: strings(j['parts']),
      styles: strings(j['styles']),
      materials: strings(j['materials']),
      colors: {
        if (j['colors'] case final Map m)
          for (final e in m.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toInt(),
      },
      decals: [
        if (j['decals'] case final List l)
          for (final d in l)
            if (d is Map) ItemDecal.fromJson(d),
      ],
      addOns: {
        if (j['addOns'] case final Map m)
          for (final e in m.entries)
            if (e.key is String && e.value is List)
              e.key as String: [
                for (final x in e.value as List)
                  if (x is String) x,
              ],
      },
    );
  }
}
