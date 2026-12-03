/// Customisable PS1-style rides for the Character Creator, built with
/// engine3d and painted with pixel_kit: the skateboard first (bike and
/// motor scooter to follow). A registry per ride type lists what can be
/// chosen ([RideKit]); [buildRideModel] turns an [ItemDesign] into plain
/// data off the UI thread and [instantiateRide] puts it in a scene.
library;

export 'src/design.dart';
export 'src/glb_export.dart';
export 'src/model.dart'
    show
        Ride,
        RideAttach,
        RideModel,
        RidePiece,
        RideShot,
        buildRide,
        buildRideModel,
        instantiateRide;
export 'src/registry.dart';
export 'src/skateboard/graphics.dart'
    show DeckGraphic, GraphicInk, deckGraphic, deckGraphics, graphicWords;
export 'src/skateboard/parts.dart' show skateboardPresets, skateboardType;
export 'src/stickers.dart'
    show
        DrawnSticker,
        RidePicture,
        StickerArt,
        rideStickers,
        stickerArt,
        wordSticker;
export 'src/skateboard/shapes.dart';
export 'src/skateboard/spec.dart';
export 'src/skateboard/template.dart';
