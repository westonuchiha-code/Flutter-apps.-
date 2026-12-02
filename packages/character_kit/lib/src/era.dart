import 'package:engine3d/engine3d.dart';

/// The console generation a character is built and drawn for.
enum Era {
  ps1('PS1'),
  n64('N64'),
  ps2('PS2 / GameCube');

  const Era(this.label);
  final String label;

  EraStyle get style => switch (this) {
    Era.ps1 => EraStyle.ps1,
    Era.n64 => EraStyle.n64,
    Era.ps2 => EraStyle.ps2,
  };
}

/// How much detail an era gets and how it is drawn: plain data, so apps
/// can show or tweak it.
class EraStyle {
  const EraStyle({
    required this.limbSides,
    required this.torsoSides,
    required this.headSides,
    required this.detail,
    required this.atlasSize,
    required this.faceSize,
    required this.fingers,
    required this.render,
    required this.triangleBudget,
    this.rimLight = false,
    this.hairSides = 4,
    this.handSides = 6,
    this.shoeSides = 6,
  });

  /// Which body rings are kept: N64 uses PS1's rings with more sides
  /// (rounder, not longer), PS2 adds the in-between ones.
  int get rings => detail >= 2 ? 2 : 0;

  /// Sides of the hand and shoe rings.
  final int handSides, shoeSides;

  /// Sides of the arm and leg rings.
  final int limbSides;

  /// Sides of the torso and neck rings.
  final int torsoSides;

  /// Sides of the head rings.
  final int headSides;

  /// Sides of spikes, braids and small tubes.
  final int hairSides;

  /// 0 (PS1) .. 2 (PS2): rings and parts marked for a higher level are left
  /// out below it.
  final int detail;

  /// Body texture page, pixels square (clothes, hands, shoes, swatches).
  final int atlasSize;

  /// Head texture (face and hairline), pixels square.
  final int faceSize;

  /// Separate fingers instead of a mitten and thumb.
  final bool fingers;

  /// The renderer's settings for this era.
  final RenderOptions render;

  /// Most triangles a normal outfit should use (tests check it).
  final int triangleBudget;

  /// A back light that outlines the silhouette (the PS2 / GameCube shine).
  final bool rimLight;

  /// PS1: point-sampled 128² texture page, wobbling vertices, 240 lines,
  /// hexagonal limbs (about 550-900 triangles dressed; the bare body is
  /// about 500).
  static const ps1 = EraStyle(
    limbSides: 6,
    torsoSides: 8,
    headSides: 8,
    detail: 0,
    atlasSize: 128,
    faceSize: 64,
    fingers: false,
    hairSides: 3,
    handSides: 4,
    shoeSides: 6,
    render: RenderOptions(),
    triangleBudget: 900,
  );

  /// N64: rounder (8-sided limbs), Gouraud-smooth, small textures filtered
  /// soft, fog, 240 lines without wobble (about 850-1400 triangles dressed).
  static const n64 = EraStyle(
    limbSides: 8,
    torsoSides: 8,
    headSides: 10,
    detail: 1,
    atlasSize: 64,
    faceSize: 32,
    fingers: false,
    hairSides: 4,
    handSides: 6,
    shoeSides: 6,
    render: RenderOptions(wobble: false, smoothTextures: true),
    triangleBudget: 1450,
  );

  /// PS2 / GameCube: smooth 12-sided limbs, fingers, 256² textures, 448
  /// lines, rim light (about 2000-4000 triangles).
  static const ps2 = EraStyle(
    limbSides: 12,
    torsoSides: 16,
    headSides: 16,
    detail: 2,
    atlasSize: 256,
    faceSize: 128,
    fingers: true,
    hairSides: 5,
    handSides: 8,
    shoeSides: 10,
    render: RenderOptions(
      lowRes: 448,
      wobble: false,
      smoothTextures: true,
      drawDistance: 120,
    ),
    triangleBudget: 4200,
    rimLight: true,
  );
}
