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

export 'src/facet/body.dart'
    show
        Tex,
        faceCorners,
        faceSurface,
        facetBindJoints,
        fistGrip,
        headOutline,
        headSection,
        headSurfaceToward;
export 'src/facet/character.dart';
export 'src/facet/design.dart';
export 'src/facet/emotion.dart';
export 'src/facet/face.dart' show faceStateOf;
export 'src/facet/face_parts.dart'
    show
        SkinTone,
        skinTones,
        unnaturalSkinColors,
        FaceFeature,
        beardColors,
        beardStyle,
        beardStyles,
        blushStyle,
        hairColorways,
        blushStyles,
        faceMark,
        faceMarks,
        maxFaceMarks,
        browPiercing,
        mouthPiercing,
        nosePiercing,
        plainBrowStyles,
        plainMouthStyles,
        plainNoseStyles,
        browStyle,
        browStyles,
        noseStyle,
        noseStyles,
        faceEyeParts,
        highlightStyle,
        highlightStyles,
        irisColors,
        lipColors,
        lipStyle,
        lipStyles,
        mouthStyle,
        mouthStyles,
        underEyeStyle,
        underEyeStyles;
export 'src/facet/fit.dart';
export 'src/facet/gltf_export.dart';
export 'src/facet/hair.dart' show buildBobHair, buildHatHair, buildSpikesHair;
export 'src/facet/mesh.dart'
    show
        FJ,
        FacetBuilder,
        FacetMesh,
        TexRect,
        Wt,
        facetJoints,
        facetShade,
        facetShadeFloor;
export 'src/facet/painter.dart' show Painter, mixColor, shadeColor;
export 'src/facet/parts.dart';
export 'src/facet/presets.dart';
export 'src/facet/spec.dart';
export 'src/facet/wardrobe/print_panel.dart'
    show
        PrintArt,
        PrintPlacement,
        backArtOf,
        frontArtOf,
        jerseyBack,
        printArt,
        printArtIds,
        jacketBackArtOf,
        allOverIds,
        sleeveArtOf,
        sleevePrintIds,
        allOverArtOf,
        printPanels,
        wordPrint,
        ownPrint,
        ownChestArt,
        ownBackArt,
        ownPrintColors,
        chestPrintSize,
        backPrintSize;
export 'src/facet/wardrobe/pixel_font.dart' show pixelText;
export 'src/facet/wardrobe/prints.dart'
    show ChestPrint, chestPrint, chestPrints;
export 'src/facet/wardrobe/fabric.dart'
    show FabricFinish, MetalLook, fabricMaterials, finishOf, metalLike;
export 'src/facet/accessories.dart' show takesClear;
export 'src/facet/clear.dart';
export 'src/facet/jewel.dart';
export 'src/facet/lashes.dart'
    show lashStyle, lashStyleId, lashStyles, lashColors, EyeLids, eyeLidsOf;
export 'src/facet/necklace.dart';
export 'src/facet/weapons.dart';
export 'src/facet/wardrobe/materials.dart'
    show jewelShine, materialHasTile, materialShine, materialTexel;
export 'src/facet/wardrobe/bags.dart' show bagParts, waistParts;
export 'src/facet/wardrobe/earrings.dart' show earLobe, earringParts;
export 'src/facet/wardrobe/clips.dart' show hairClipParts;
export 'src/facet/wardrobe/wrists.dart' show ringParts, wristParts;
export 'src/facet/wardrobe/face_mask.dart' show faceMaskParts;
export 'src/facet/wardrobe/skate_shoes.dart' show skateShoes;
export 'src/facet/wardrobe/glasses.dart' show glassesParts, tortoiseshell;
export 'src/facet/wardrobe/necklaces.dart'
    show
        NecklacePendant,
        buildNecklaces,
        kanjiStrokes,
        necklaceHalfWidth,
        necklaceLowY,
        necklaceParts,
        necklacePendants,
        necklacesPartId,
        paintNecklaces,
        validateNecklaces;
export 'src/facet/wardrobe/outfits.dart';
export 'src/facet/wardrobe/treatments.dart' show Treatment;
export 'src/facet/wardrobe/owner_art.dart';
export 'src/facet/wardrobe/street_jp.dart';
export 'src/facet/wardrobe/parody_pack.dart';
export 'src/facet/wardrobe/wardrobe.dart';
