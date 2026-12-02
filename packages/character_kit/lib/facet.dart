/// The base set: faceted, texture-painted low-poly people in the style of
/// the best PS1 character models. Hard planes instead of smooth tubes,
/// shading and detail painted into small texture pages (pixel_kit), big
/// painted eyes on a simple pointed face, hair in a few angular chunks,
/// bold proportions (long legs, mitt hands, chunky shoes). One mesh serves
/// both looks: PS1 (small 15-bit pages, drawn with the wobble) and clean
/// (the same pictures drawn finer, steady). Joints match Puppet Stage's
/// people, so every one of its moves plays. They carry their own light
/// (painted shading, and light baked into the facets) unless asked to take
/// the scene's.
library;

export 'src/facet/body.dart' show Tex, facetBindJoints, headOutline;
export 'src/facet/character.dart';
export 'src/facet/mesh.dart'
    show FacetMesh, facetJoints, facetShade, facetShadeFloor;
export 'src/facet/presets.dart';
export 'src/facet/spec.dart';
