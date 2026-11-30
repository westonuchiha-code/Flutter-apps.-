/// The settings of the brush-art tools, shared by every app that offers
/// them (Pixel Forge, Pixel Comic Maker): the values, how a stroke is drawn
/// from them, and a description of the controls an app should show (so
/// each app only needs a small widget that draws sliders, switches and
/// chips, and the two never drift apart).
library;

import 'brush_art.dart';
import 'draw.dart';

/// The art tools that have settings.
enum ArtTool {
  brush('Brush'),
  echo('Echo line'),
  hatch('Dry-brush hatch'),
  crayon('Crayon'),
  stamp('Doodle stamp');

  const ArtTool(this.label);
  final String label;
}

/// Settings of the brush-art tools (one set shared by all of them).
class ArtSettings {
  // Brush.
  int width = 4;
  double wobble = 0.5, dry = 0.35, taper = 0.6;

  // Echo (brush, stamps, and the echo tool): drawn in the second colour.
  bool echo = false;
  int echoDx = 2, echoDy = 2;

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

  BrushStyle brushStyle(int seed, int echoColor) => BrushStyle(
    width: width.toDouble(),
    wobble: wobble,
    dry: dry,
    taper: taper,
    echo: echo,
    echoDx: echoDx,
    echoDy: echoDy,
    echoColor: echoColor,
    seed: seed,
  );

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
    int seed,
  ) {
    if (path.isEmpty) return;
    switch (tool) {
      case ArtTool.brush:
        brushStroke(c, path, primary, brushStyle(seed, secondary));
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
        );
      case ArtTool.echo:
        break;
    }
  }

  /// What to show for [tool]: sliders, switches and chips, in order.
  List<ArtControl> controls(ArtTool tool) {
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
    };
  }
}

/// How a slider shows its value.
enum ArtUnit {
  percent,
  pixels,
  degrees,
  times;

  String show(double v) => switch (this) {
    percent => '${(v * 100).round()}%',
    pixels => '${v.round()} px',
    degrees => '${v.round()}°',
    times => '${v.round()}×',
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
