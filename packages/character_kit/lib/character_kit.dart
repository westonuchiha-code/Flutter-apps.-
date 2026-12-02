/// Low-poly game characters for engine3d: bodies lofted along a skeleton
/// and skinned, painted pixel faces with expressions and painted clothes
/// (pixel_kit), hair, outfits, accessories, creatures and robots, built in
/// PS1 / N64 / PS2-GameCube detail. Joints match Puppet Stage's people.
library;

export 'src/atlas.dart' show Atlas;
export 'src/character.dart';
export 'src/era.dart';
export 'src/geometry.dart' show SkinnedMesh, Slot, Weights;
export 'src/presets.dart';
export 'src/rig.dart' show jointNames, Proportions;
export 'src/spec.dart';
