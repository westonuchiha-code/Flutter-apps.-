/// The settings of the brush-art tools, shared by every app that offers
/// them (Pixel Forge, Pixel Comic Maker): the values, how a stroke is drawn
/// from them, and a description of the controls an app should show (so
/// each app only needs a small widget that draws sliders, switches and
/// chips, and the two never drift apart).
library;

import 'dart:math' as math;

import 'brush_art.dart';
import 'color.dart';
import 'draw.dart';
import 'palette.dart';
import 'paint_art.dart';

/// The art tools that have settings.
enum ArtTool {
  brush('Brush'),
  echo('Echo line'),
  hatch('Dry-brush hatch'),
  crayon('Crayon'),
  stamp('Doodle stamp'),
  splatter('Splatter'),
  drips('Drips'),
  wash('Watercolour wash'),
  scribble('Ink scribble'),
  knife('Palette knife'),
  puffy('Puffy paint');

  const ArtTool(this.label);
  final String label;

  /// Tools that act on one spot (the last point of the drag).
  bool get isPoint => this == stamp || this == splatter;

  /// Tools that fill an area, and so can fill the whole selection.
  bool get fillsArea =>
      this == hatch || this == crayon || this == wash || this == scribble;

  /// Tools that take their colours from the palette (shades, mix colours).
  bool get usesPalette =>
      this == splatter ||
      this == wash ||
      this == puffy ||
      this == stamp ||
      this == brush;
}

/// Settings of the brush-art tools (one set shared by all of them).
class ArtSettings {
  // Brush.
  int width = 4;
  double wobble = 0.5, dry = 0.35, taper = 0.6;

  // Echo (brush, stamps, and the echo tool): drawn in the second colour.
  bool echo = false;
  int echoDx = 2, echoDy = 2;

  // A second echo line, further out (brush and stamps). [echoColor2] is an
  // ARGB colour, or 0 to use a lighter shade of the echo colour.
  bool echo2 = false;
  int echo2Dx = 4, echo2Dy = 4;
  int echoColor2 = 0;

  // Drips: on brush strokes ([drips]) and the drips tool.
  bool drips = false;
  int dripCount = 3, dripLength = 14, dripThick = 2;

  // Splatter: [splatMix] throws a random mix of [mixColors] (2-4).
  int splatSize = 16;
  double splatSpecks = 0.5;
  bool splatMix = false;
  List<int> mixColors = [];

  // Watercolour wash.
  double washRough = 0.5, washBlooms = 0.5, washMottle = 0.5;
  int washDither = 0; // 0 ordered, 1 noise
  bool washPaperOnly = false;

  // Ink scribble.
  double scribbleAngle = 35, scribbleDensity = 0.5;
  int scribbleStyle = 0; // 0 back and forth, 1 loops

  // Palette knife.
  int knifeWidth = 10;
  double knifeStreaks = 0.5, knifeRagged = 0.5;

  // Puffy paint.
  int puffyLoop = 6, puffyTube = 3, puffyShine = 0; // 0 soft, 1 white

  // Hatch and crayon.
  int areaSize = 8;
  double hatchAngle = 45, hatchDensity = 0.5, hatchRough = 0.5;
  int hatchThick = 1;
  double crayonDensity = 0.6, crayonGrain = 0.5;
  bool onFilled = false;

  // Stamps. [stampTurn] 0-3 = 0/90/180/270 degrees, 4 = a random one each time.
  DoodleKind stamp = DoodleKind.star;
  int stampScale = 2, stampTurn = 0;
  double stampLoose = 0.5;

  /// Back to the starting values.
  void reset() => copyFrom(ArtSettings());

  void copyFrom(ArtSettings d) {
    width = d.width;
    wobble = d.wobble;
    dry = d.dry;
    taper = d.taper;
    echo = d.echo;
    echoDx = d.echoDx;
    echoDy = d.echoDy;
    echo2 = d.echo2;
    echo2Dx = d.echo2Dx;
    echo2Dy = d.echo2Dy;
    echoColor2 = d.echoColor2;
    drips = d.drips;
    dripCount = d.dripCount;
    dripLength = d.dripLength;
    dripThick = d.dripThick;
    splatSize = d.splatSize;
    splatSpecks = d.splatSpecks;
    splatMix = d.splatMix;
    mixColors = [...d.mixColors];
    washRough = d.washRough;
    washBlooms = d.washBlooms;
    washMottle = d.washMottle;
    washDither = d.washDither;
    washPaperOnly = d.washPaperOnly;
    scribbleAngle = d.scribbleAngle;
    scribbleDensity = d.scribbleDensity;
    scribbleStyle = d.scribbleStyle;
    knifeWidth = d.knifeWidth;
    knifeStreaks = d.knifeStreaks;
    knifeRagged = d.knifeRagged;
    puffyLoop = d.puffyLoop;
    puffyTube = d.puffyTube;
    puffyShine = d.puffyShine;
    areaSize = d.areaSize;
    hatchAngle = d.hatchAngle;
    hatchDensity = d.hatchDensity;
    hatchRough = d.hatchRough;
    hatchThick = d.hatchThick;
    crayonDensity = d.crayonDensity;
    crayonGrain = d.crayonGrain;
    onFilled = d.onFilled;
    stamp = d.stamp;
    stampScale = d.stampScale;
    stampTurn = d.stampTurn;
    stampLoose = d.stampLoose;
  }

  HatchStyle hatchStyle(int seed) => HatchStyle(
    angle: hatchAngle,
    density: hatchDensity,
    thick: hatchThick.toDouble(),
    roughness: hatchRough,
    seed: seed,
  );

  CrayonStyle crayonStyle(int seed) =>
      CrayonStyle(density: crayonDensity, grain: crayonGrain, seed: seed);

  BrushStyle brushStyle(int seed, int echoColor, {int? echoColor2Resolved}) =>
      BrushStyle(
        width: width.toDouble(),
        wobble: wobble,
        dry: dry,
        taper: taper,
        echo: echo,
        echoDx: echoDx,
        echoDy: echoDy,
        echoColor: echoColor,
        echo2: echo && echo2,
        echo2Dx: echo2Dx,
        echo2Dy: echo2Dy,
        echo2Color: echoColor2Resolved ?? echoColor,
        drips: drips ? dripCount : 0,
        dripLength: dripLength,
        dripThick: math.min(dripThick, math.max(1, width ~/ 2)),
        seed: seed,
      );

  /// The second echo's colour: the one chosen, else a lighter shade of
  /// [echoColor] (passed through [snap], e.g. a palette lock).
  int resolveEchoColor2(int echoColor, List<int> palette, Snap? snap) {
    if (echoColor2 != 0) {
      final c = echoColor2 | 0xFF000000;
      return snap == null ? c : snap(c);
    }
    final t = paintTones(echoColor, palette: palette, snap: snap);
    return t.light != echoColor ? t.light : t.dark;
  }

  /// The colours a splat is thrown in: the current colour, or the chosen
  /// mix (the current colour joins when fewer than two are chosen).
  List<int> splatColors(int primary, Snap? snap) {
    if (!splatMix) return [primary];
    final l = [
      for (final c in mixColors)
        snap == null ? c | 0xFF000000 : snap(c | 0xFF000000),
    ];
    if (l.length < 2 && !l.contains(primary)) l.add(primary);
    return l.isEmpty ? [primary] : l;
  }

  WashStyle washStyle(int seed) => WashStyle(
    rough: washRough,
    blooms: washBlooms,
    mottle: washMottle,
    ordered: washDither == 0,
    paperOnly: washPaperOnly,
    seed: seed,
  );

  ScribbleStyle scribbleStyleFor(int seed) => ScribbleStyle(
    angle: scribbleAngle,
    density: scribbleDensity,
    loops: scribbleStyle == 1,
    seed: seed,
  );

  KnifeStyle knifeStyle(int seed) => KnifeStyle(
    width: knifeWidth,
    streaks: knifeStreaks,
    ragged: knifeRagged,
    seed: seed,
  );

  PuffyStyle puffyStyle(int seed) => PuffyStyle(
    loop: puffyLoop,
    tube: puffyTube,
    white: puffyShine == 1,
    seed: seed,
  );

  /// Fills the whole selection (or canvas) with [tool] ([ArtTool.fillsArea]
  /// ones only); false when [tool] cannot. [palette] / [snap] give the
  /// shades for the wash.
  bool fillRegion(
    Canvas c,
    ArtTool tool,
    int primary,
    int seed, {
    List<int> palette = const [],
    Snap? snap,
  }) {
    switch (tool) {
      case ArtTool.hatch:
        hatchArea(c, primary, hatchStyle(seed), onFilled: onFilled);
      case ArtTool.crayon:
        crayonArea(c, primary, crayonStyle(seed), onFilled: onFilled);
      case ArtTool.wash:
        washArea(c, primary, washStyle(seed), palette: palette, snap: snap);
      case ArtTool.scribble:
        scribbleArea(c, primary, scribbleStyleFor(seed), onFilled: onFilled);
      default:
        return false;
    }
    return true;
  }

  /// Draws one stroke of [tool] along [path] on [c]: [primary] is the
  /// colour, [secondary] the echo colour. Re-drawing the same path with the
  /// same [seed] gives the same pixels, so a live drag can be re-rendered
  /// from the pixels it started on. Does nothing for [ArtTool.echo] (that
  /// one copies existing pixels, see [echoExisting]).
  void stroke(
    Canvas c,
    ArtTool tool,
    List<BrushPoint> path,
    int primary,
    int secondary,
    int seed, {
    List<int> palette = const [],
    Snap? snap,
  }) {
    if (path.isEmpty) return;
    final echo2Color = resolveEchoColor2(secondary, palette, snap);
    switch (tool) {
      case ArtTool.brush:
        brushStroke(
          c,
          path,
          primary,
          brushStyle(seed, secondary, echoColor2Resolved: echo2Color),
        );
      case ArtTool.hatch:
        hatchArea(
          c,
          primary,
          hatchStyle(seed),
          area: dragArea(c.w, c.h, path, areaSize.toDouble(), seed),
          onFilled: onFilled,
        );
      case ArtTool.crayon:
        crayonArea(
          c,
          primary,
          crayonStyle(seed),
          area: dragArea(c.w, c.h, path, areaSize.toDouble(), seed),
          onFilled: onFilled,
        );
      case ArtTool.stamp:
        final (x, y) = path.last;
        stampDoodle(
          c,
          stamp,
          x,
          y,
          primary,
          scale: stampScale,
          rotation: stampTurn >= 4 ? doodleTurnFor(seed) : stampTurn,
          jitter: stampLoose,
          seed: seed,
          echo: echo,
          echoDx: echoDx,
          echoDy: echoDy,
          echoColor: secondary,
          echo2: echo && echo2,
          echo2Dx: echo2Dx,
          echo2Dy: echo2Dy,
          echo2Color: echo2Color,
        );
      case ArtTool.splatter:
        final (x, y) = path.last;
        splatter(
          c,
          x,
          y,
          splatColors(primary, snap),
          size: splatSize,
          specks: splatSpecks,
          seed: seed,
        );
      case ArtTool.drips:
        dripsFrom(
          c,
          path,
          primary,
          count: dripCount,
          length: dripLength,
          thick: dripThick,
          seed: seed,
        );
      case ArtTool.wash:
        washArea(
          c,
          primary,
          washStyle(seed),
          area: dragArea(c.w, c.h, path, areaSize.toDouble(), seed),
          palette: palette,
          snap: snap,
        );
      case ArtTool.scribble:
        scribbleArea(
          c,
          primary,
          scribbleStyleFor(seed),
          area: dragArea(c.w, c.h, path, areaSize.toDouble(), seed),
          onFilled: onFilled,
        );
      case ArtTool.knife:
        knifeStroke(c, path, primary, knifeStyle(seed));
      case ArtTool.puffy:
        final tones = paintTones(primary, palette: palette, snap: snap);
        puffyStroke(
          c,
          path,
          primary,
          puffyStyle(seed),
          dark: tones.dark,
          light: tones.light,
          shine: puffyShine == 1
              ? (snap == null ? 0xFFFFFFFF : snap(0xFFFFFFFF))
              : null,
        );
      case ArtTool.echo:
        break;
    }
  }

  /// What to show for [tool]: sliders, switches and chips, in order.
  ///
  /// [palette] is the colours the swatch pickers offer (an app's palette or
  /// palette lock); empty gives a default set.
  List<ArtControl> controls(ArtTool tool, {List<int> palette = const []}) {
    final swatches = _swatchColors(palette);
    ArtControl pct(
      String label,
      double Function() get,
      void Function(double) set,
    ) => ArtSlider(label, get, set, 0, 1, ArtUnit.percent);

    ArtControl px(
      String label,
      int Function() get,
      void Function(int) set,
      int min,
      int max, [
      ArtUnit unit = ArtUnit.pixels,
    ]) => ArtSlider(
      label,
      () => get().toDouble(),
      (v) => set(v.round()),
      min.toDouble(),
      max.toDouble(),
      unit,
      divisions: max - min,
    );

    final echoControls = <ArtControl>[
      ArtSwitch(
        'Echo line',
        () => echo,
        (v) => echo = v,
        subtitle: 'A second line beside it, in the second colour',
      ),
      if (echo || tool == ArtTool.echo) ...[
        px('Echo across', () => echoDx, (v) => echoDx = v, -8, 8),
        px('Echo down', () => echoDy, (v) => echoDy = v, -8, 8),
      ],
      if (echo && tool != ArtTool.echo) ...[
        ArtSwitch(
          'Second echo',
          () => echo2,
          (v) => echo2 = v,
          subtitle: 'Another line further out (yellow, then red...)',
        ),
        if (echo2) ...[
          px('Echo 2 across', () => echo2Dx, (v) => echo2Dx = v, -12, 12),
          px('Echo 2 down', () => echo2Dy, (v) => echo2Dy = v, -12, 12),
          ArtSwatches(
            'Echo 2 colour',
            swatches,
            () => [if (echoColor2 != 0) echoColor2],
            (c) => echoColor2 = echoColor2 == c ? 0 : c,
            note: 'None picked: a lighter shade of the echo colour',
          ),
        ],
      ],
    ];
    final dripControls = <ArtControl>[
      px('Drips', () => dripCount, (v) => dripCount = v, 1, 8, ArtUnit.count),
      px('Drip length', () => dripLength, (v) => dripLength = v, 3, 48),
      px('Drip width', () => dripThick, (v) => dripThick = v, 1, 4),
    ];
    final onFilledSwitch = ArtSwitch(
      'Only on coloured pixels',
      () => onFilled,
      (v) => onFilled = v,
    );
    return switch (tool) {
      ArtTool.brush => [
        px('Width', () => width, (v) => width = v, 1, 24),
        pct('Wobble', () => wobble, (v) => wobble = v),
        pct('Dry edge', () => dry, (v) => dry = v),
        pct('Taper', () => taper, (v) => taper = v),
        ArtSwitch(
          'Drips',
          () => drips,
          (v) => drips = v,
          subtitle: 'Paint runs down from the stroke, a bead at each end',
        ),
        if (drips) ...dripControls,
        ...echoControls,
      ],
      ArtTool.echo => [
        const ArtNote(
          'Tap a line to copy it beside itself in the second colour '
          '(under the art). Tap empty paper to echo everything on the layer '
          '(or in the selection).',
        ),
        px('Echo across', () => echoDx, (v) => echoDx = v, -8, 8),
        px('Echo down', () => echoDy, (v) => echoDy = v, -8, 8),
      ],
      ArtTool.hatch => [
        ArtSlider(
          'Angle',
          () => hatchAngle,
          (v) => hatchAngle = v.roundToDouble(),
          0,
          180,
          ArtUnit.degrees,
          divisions: 36,
        ),
        pct('Density', () => hatchDensity, (v) => hatchDensity = v),
        pct('Roughness', () => hatchRough, (v) => hatchRough = v),
        px('Line width', () => hatchThick, (v) => hatchThick = v, 1, 4),
        px('Brush size', () => areaSize, (v) => areaSize = v, 2, 32),
        onFilledSwitch,
      ],
      ArtTool.crayon => [
        pct('Density', () => crayonDensity, (v) => crayonDensity = v),
        pct('Grain', () => crayonGrain, (v) => crayonGrain = v),
        px('Brush size', () => areaSize, (v) => areaSize = v, 2, 32),
        onFilledSwitch,
      ],
      ArtTool.stamp => [
        ArtChoice(
          null,
          [for (final k in DoodleKind.values) k.label],
          () => stamp.index,
          (i) => stamp = DoodleKind.values[i],
        ),
        px(
          'Size',
          () => stampScale,
          (v) => stampScale = v,
          1,
          8,
          ArtUnit.times,
        ),
        pct('Loose hand', () => stampLoose, (v) => stampLoose = v),
        ArtChoice(
          'Turn',
          const ['0°', '90°', '180°', '270°', 'Random'],
          () => stampTurn,
          (i) => stampTurn = i,
        ),
        ...echoControls,
      ],
      ArtTool.splatter => [
        px('Size', () => splatSize, (v) => splatSize = v, 4, 64),
        pct('Fine specks', () => splatSpecks, (v) => splatSpecks = v),
        ArtChoice(
          'Colours',
          const ['Current colour', 'Random mix'],
          () => splatMix ? 1 : 0,
          (i) => splatMix = i == 1,
        ),
        if (splatMix)
          ArtSwatches('Mix (pick 2-4)', swatches, () => mixColors, (c) {
            if (mixColors.contains(c)) {
              mixColors.remove(c);
            } else {
              if (mixColors.length >= 4) mixColors.removeAt(0);
              mixColors.add(c);
            }
          }),
      ],
      ArtTool.drips => [
        const ArtNote(
          'Tap for a little pool with paint running down from it. Drag '
          'along the underside of a stroke to hang drips from it.',
        ),
        ...dripControls,
      ],
      ArtTool.wash => [
        px('Brush size', () => areaSize, (v) => areaSize = v, 2, 48),
        pct('Edges', () => washRough, (v) => washRough = v),
        pct('Blooms', () => washBlooms, (v) => washBlooms = v),
        pct('Mottling', () => washMottle, (v) => washMottle = v),
        ArtChoice(
          'Dither',
          const ['Ordered', 'Noise'],
          () => washDither,
          (i) => washDither = i,
        ),
        ArtSwitch(
          'Paper only',
          () => washPaperOnly,
          (v) => washPaperOnly = v,
          subtitle: 'Off: washes over colour too, dark ink shows through',
        ),
      ],
      ArtTool.scribble => [
        ArtSlider(
          'Direction',
          () => scribbleAngle,
          (v) => scribbleAngle = v.roundToDouble(),
          0,
          180,
          ArtUnit.degrees,
          divisions: 36,
        ),
        pct('Density', () => scribbleDensity, (v) => scribbleDensity = v),
        px('Brush size', () => areaSize, (v) => areaSize = v, 2, 48),
        ArtChoice(
          'Pen',
          const ['Back and forth', 'Loops'],
          () => scribbleStyle,
          (i) => scribbleStyle = i,
        ),
        onFilledSwitch,
      ],
      ArtTool.knife => [
        px('Blade width', () => knifeWidth, (v) => knifeWidth = v, 3, 32),
        pct('Streaks', () => knifeStreaks, (v) => knifeStreaks = v),
        pct('Ragged end', () => knifeRagged, (v) => knifeRagged = v),
      ],
      ArtTool.puffy => [
        px('Loop size', () => puffyLoop, (v) => puffyLoop = v, 3, 20),
        px('Thickness', () => puffyTube, (v) => puffyTube = v, 2, 6),
        ArtChoice(
          'Shine',
          const ['Soft', 'White'],
          () => puffyShine,
          (i) => puffyShine = i,
        ),
      ],
    };
  }
}

List<int> _swatchColors(List<int> palette) {
  final src = palette.where((c) => alphaOf(c) >= 128).toList();
  final l = src.isEmpty ? builtInPalettes[2].colors : src;
  return l.length > 32 ? l.sublist(0, 32) : l;
}

/// How a slider shows its value.
enum ArtUnit {
  percent,
  pixels,
  degrees,
  times,
  count;

  String show(double v) => switch (this) {
    percent => '${(v * 100).round()}%',
    pixels => '${v.round()} px',
    degrees => '${v.round()}°',
    times => '${v.round()}×',
    count => '${v.round()}',
  };
}

/// One control of a settings panel. The app draws it and calls [set] with
/// the new value, then redraws.
sealed class ArtControl {
  const ArtControl();

  /// Takes a whole row (chips, notes) rather than half a row.
  bool get full => false;
}

class ArtSlider extends ArtControl {
  const ArtSlider(
    this.label,
    this.get,
    this.set,
    this.min,
    this.max,
    this.unit, {
    this.divisions,
  });
  final String label;
  final double Function() get;
  final void Function(double) set;
  final double min, max;
  final int? divisions;
  final ArtUnit unit;
}

class ArtSwitch extends ArtControl {
  const ArtSwitch(this.label, this.get, this.set, {this.subtitle});
  final String label;
  final String? subtitle;
  final bool Function() get;
  final void Function(bool) set;
}

/// A row of single-choice chips.
class ArtChoice extends ArtControl {
  const ArtChoice(this.label, this.options, this.get, this.set);
  final String? label;
  final List<String> options;
  final int Function() get;
  final void Function(int) set;

  @override
  bool get full => true;
}

class ArtNote extends ArtControl {
  const ArtNote(this.text);
  final String text;

  @override
  bool get full => true;
}

/// A row of colour swatches to pick from. [selected] says which are picked
/// (compare with the ARGB values in [colors]); [pick] is called with the
/// tapped colour and updates the settings.
class ArtSwatches extends ArtControl {
  const ArtSwatches(
    this.label,
    this.colors,
    this.selected,
    this.pick, {
    this.note,
  });
  final String label;
  final List<int> colors;
  final List<int> Function() selected;
  final void Function(int) pick;
  final String? note;

  @override
  bool get full => true;
}
