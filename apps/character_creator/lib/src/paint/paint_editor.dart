/// The painting being made on the Paint page: pixel_kit's tools (the
/// ones Pixel Forge and Comic Maker drive) on one small picture, with
/// undo, a palette and a cursor for the controller.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;
import 'package:pixel_kit/pixel_kit.dart' as px;

/// A tool of the Paint page: the plain pixel tools, then the brush-art
/// ones ([art]: which of pixel_kit's it is).
enum PaintTool {
  pencil('Pencil', Icons.edit),
  eraser('Eraser', Icons.auto_fix_normal),
  fill('Fill', Icons.format_color_fill),
  line('Line', Icons.show_chart),
  picker('Eyedropper', Icons.colorize),
  brush('Brush', Icons.brush, px.ArtTool.brush),
  crayon('Crayon', Icons.draw, px.ArtTool.crayon),
  spray('Spray', Icons.grain, px.ArtTool.splatter),
  stamp('Stamp', Icons.star_border, px.ArtTool.stamp),
  echo('Echo line', Icons.copy_all, px.ArtTool.echo),
  hatch('Hatch', Icons.line_style, px.ArtTool.hatch),
  drips('Drips', Icons.water_drop_outlined, px.ArtTool.drips),
  wash('Wash', Icons.blur_on, px.ArtTool.wash),
  scribble('Scribble', Icons.gesture, px.ArtTool.scribble),
  knife('Knife', Icons.format_paint, px.ArtTool.knife),
  puffy('Puffy', Icons.bubble_chart_outlined, px.ArtTool.puffy);

  const PaintTool(this.label, this.icon, [this.art]);
  final String label;
  final IconData icon;
  final px.ArtTool? art;

  /// Whether the brush size (the triggers) means anything to it.
  bool get sized =>
      this == pencil || this == eraser || this == line || this == brush;
}

class PaintEditor extends ChangeNotifier {
  PaintEditor(this.width, this.height, {Uint32List? pixels})
    : pixels = pixels == null
          ? Uint32List(width * height)
          : Uint32List.fromList(pixels),
      cx = width ~/ 2,
      cy = height ~/ 2;

  final int width, height;

  /// ARGB, not premultiplied; 0 where nothing is painted.
  final Uint32List pixels;

  PaintTool _tool = PaintTool.pencil;
  PaintTool get tool => _tool;
  set tool(PaintTool t) {
    strokeEnd();
    _tool = t;
    notifyListeners();
  }

  /// The colour painted with, and the second one (echo lines, mixes).
  int color = 0xFFFF4FA3, secondary = 0xFF14132E;

  /// The pencil's, eraser's and line's width.
  int size = 1;
  static const maxSize = 8;

  final art = px.ArtSettings()
    ..width = 3
    ..splatSize = 10
    ..areaSize = 6
    ..knifeWidth = 6
    ..stampScale = 1;

  px.Palette palette = paintPalettes.first;

  /// Mirrors every stroke across the middle (left and right alike).
  bool mirror = false;

  /// The controller's cursor (a pixel).
  int cx, cy;

  /// Goes up each time the picture changes.
  int revision = 0;

  final _undo = <Uint32List>[];
  final _redo = <Uint32List>[];
  static const history = 60;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Whether anything was painted since it was opened or loaded.
  bool dirty = false;

  // ---- strokes

  bool _stroking = false;
  bool get stroking => _stroking;
  Uint32List? _before;
  int _sx = 0, _sy = 0, _lx = 0, _ly = 0;
  final _path = <px.BrushPoint>[];
  int _seed = 1;
  int _strokeSeed = 0;

  px.Canvas _canvas() => px.Canvas(pixels, width, height, mirrorX: mirror);

  bool _in(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  void _changed() {
    revision++;
    dirty = true;
    notifyListeners();
  }

  void strokeStart(int x, int y) {
    if (_stroking) strokeEnd();
    switch (_tool) {
      case PaintTool.picker:
        if (_in(x, y)) {
          final c = pixels[y * width + x];
          if (px.alphaOf(c) > 0) {
            color = c | 0xFF000000;
            notifyListeners();
          }
        }
        return;
      case PaintTool.fill:
        if (!_in(x, y)) return;
        final before = Uint32List.fromList(pixels);
        _canvas().fill(x, y, color);
        _commit(before);
        return;
      default:
        break;
    }
    _stroking = true;
    _before = Uint32List.fromList(pixels);
    _sx = _lx = x;
    _sy = _ly = y;
    _strokeSeed = _seed++;
    _path
      ..clear()
      ..add((x, y));
    switch (_tool) {
      case PaintTool.pencil:
        _canvas().brush(x, y, color, size: size);
      case PaintTool.eraser:
        _canvas().brush(x, y, 0, size: size);
      case PaintTool.line:
        _canvas().brush(x, y, color, size: size);
      case PaintTool.echo:
        break;
      default:
        _renderArt();
    }
    _changed();
  }

  void strokeMove(int x, int y) {
    if (!_stroking || (x == _lx && y == _ly)) return;
    switch (_tool) {
      case PaintTool.pencil:
        _canvas().line(_lx, _ly, x, y, color, size: size);
      case PaintTool.eraser:
        _canvas().line(_lx, _ly, x, y, 0, size: size);
      case PaintTool.line:
        pixels.setAll(0, _before!);
        _canvas().line(_sx, _sy, x, y, color, size: size);
      case PaintTool.echo:
        return;
      default:
        final at = _tool.art;
        if (at == null) return;
        if (at.isPoint) _path.clear();
        _path.add((x, y));
        _renderArt();
    }
    _lx = x;
    _ly = y;
    _changed();
  }

  void strokeEnd() {
    if (!_stroking) return;
    _stroking = false;
    final before = _before!;
    _before = null;
    if (_tool == PaintTool.echo) {
      // (An echo of what is under the tap, as Pixel Forge's does.)
      final under = _in(_sx, _sy) ? before[_sy * width + _sx] : 0;
      px.echoExisting(
        _canvas(),
        art.echoDx,
        art.echoDy,
        secondary,
        only: under != 0 ? under : null,
      );
    }
    _commit(before);
  }

  /// A second finger arrived: the stroke is taken back.
  void strokeCancel() {
    if (_stroking && _before != null) {
      pixels.setAll(0, _before!);
      revision++;
      notifyListeners();
    }
    _stroking = false;
    _before = null;
  }

  /// The art stroke so far, drawn again from the picture as it was (the
  /// same seed, so it does not shimmer while it grows).
  void _renderArt() {
    final at = _tool.art;
    if (at == null) return;
    pixels.setAll(0, _before!);
    art.stroke(
      _canvas(),
      at,
      _path,
      color,
      secondary,
      _strokeSeed,
      palette: palette.colors,
    );
  }

  void _commit(Uint32List before) {
    if (listEquals(before, pixels)) return;
    _undo.add(before);
    if (_undo.length > history) _undo.removeAt(0);
    _redo.clear();
    _changed();
  }

  /// Fills the whole picture with an area tool (hatch, crayon, wash,
  /// scribble).
  void fillAll() {
    final at = _tool.art;
    if (at == null || !at.fillsArea) return;
    final before = Uint32List.fromList(pixels);
    art.fillRegion(_canvas(), at, color, _seed++, palette: palette.colors);
    _commit(before);
  }

  void _step(List<Uint32List> from, List<Uint32List> to) {
    strokeCancel();
    if (from.isEmpty) return;
    to.add(Uint32List.fromList(pixels));
    pixels.setAll(0, from.removeLast());
    _changed();
  }

  void undo() => _step(_undo, _redo);
  void redo() => _step(_redo, _undo);

  /// Wipes the picture (one undo step).
  void clear() {
    final before = Uint32List.fromList(pixels);
    pixels.fillRange(0, pixels.length, 0);
    _commit(before);
  }

  /// Puts [art] on the page (fitted to it), as one undo step.
  void place(px.PaintedArt art) {
    final before = Uint32List.fromList(pixels);
    pixels.setAll(0, art.resized(width, height).pixels);
    _commit(before);
  }

  px.PaintedArt toArt() =>
      px.PaintedArt(width, height, Uint32List.fromList(pixels));

  // ---- settings

  void setColor(int c) {
    color = c | 0xFF000000;
    if (_tool == PaintTool.eraser || _tool == PaintTool.picker) {
      _tool = PaintTool.pencil;
    }
    notifyListeners();
  }

  void swapColors() {
    final was = color;
    color = secondary;
    secondary = was;
    notifyListeners();
  }

  /// The triggers: the brush a step thinner or wider.
  void bumpSize(int d) {
    if (_tool == PaintTool.brush) {
      art.width = (art.width + d).clamp(1, 12);
    } else if (_tool == PaintTool.knife) {
      art.knifeWidth = (art.knifeWidth + d).clamp(2, 24);
    } else if (_tool == PaintTool.spray) {
      art.splatSize = (art.splatSize + d * 2).clamp(4, 40);
    } else if (_tool == PaintTool.stamp) {
      art.stampScale = (art.stampScale + d).clamp(1, 4);
    } else if (_tool.art?.fillsArea ?? false) {
      art.areaSize = (art.areaSize + d).clamp(2, 24);
    } else {
      size = (size + d).clamp(1, maxSize);
    }
    notifyListeners();
  }

  /// What the triggers have set, for the readout.
  int get shownSize => switch (_tool) {
    PaintTool.brush => art.width,
    PaintTool.knife => art.knifeWidth,
    PaintTool.spray => art.splatSize,
    PaintTool.stamp => art.stampScale,
    _ => (_tool.art?.fillsArea ?? false) ? art.areaSize : size,
  };

  void setArt(VoidCallback change) {
    change();
    notifyListeners();
  }

  void setPalette(px.Palette p) {
    palette = p;
    notifyListeners();
  }

  void setMirror(bool on) {
    mirror = on;
    notifyListeners();
  }

  /// Moves the controller's cursor (painting on if a stroke is held).
  void moveCursor(int dx, int dy) {
    cx = (cx + dx).clamp(0, width - 1);
    cy = (cy + dy).clamp(0, height - 1);
    if (_stroking) {
      strokeMove(cx, cy);
    } else {
      notifyListeners();
    }
  }
}

/// A bold palette of our own to start from, then pixel_kit's classics.
final paintPalettes = <px.Palette>[
  const px.Palette('Creator', [
    0xFF14132E, 0xFFF2F0FF, 0xFFA9A7DA, 0xFF5B5AC8, //
    0xFFFF4FA3, 0xFFFF7A1A, 0xFFFFC23A, 0xFFF7F06A,
    0xFF7BE05A, 0xFF12B886, 0xFF3CE6FF, 0xFF2B6CFF,
    0xFF8E4BFF, 0xFFD13B3B, 0xFF7A4A2A, 0xFFF0B48C,
  ]),
  ...px.builtInPalettes,
];
