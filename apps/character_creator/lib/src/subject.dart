import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart' as cat;
import 'render.dart';

export 'package:ride_kit/ride_kit.dart' show ItemDecal, ItemDesign;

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

/// The creators of the suite, reached from the Start menu. A ride's
/// design is ride_kit's `ItemDesign` (exported here); its [EditSubject]
/// is `RideSubject` in rides/ride_subject.dart. A weapon's is
/// character_kit's `WeaponDesign` (weapons/).
enum SubjectKind { character, rides, weapons }
