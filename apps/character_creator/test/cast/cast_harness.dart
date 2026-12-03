// Builds characters the way the owner does, with controller presses
// alone, and checks every press against pictures of the character.
//
// A [CastBuilder] follows a [Persona]'s plan: it goes to each page of
// the creator with LT/RT and LB/RB, walks down every row with the d-pad
// and changes it the way the persona would (left/right, A and a grid,
// the colour swatches, the colour mixer, switches, buttons), and for
// every press it records where the cursor was, what the design (or the
// preview on the model) became, and how many pixels of a front, a back
// and a face picture of the character changed. The pictures come from
// the thumbnails' off-screen path (engine3d's Renderer into a
// PictureRecorder, then toImage), from fixed cameras that never refit.
//
// A press is BROKEN when it changed an option or a colour and no picture
// changed, when a colour was picked and it is nowhere in the changed
// pixels (allowing for the PS1 look's shading and 15-bit colour), when
// the row then shows something else than what was picked, when going
// back to the previous choice (or undo, or a save loaded back) does not
// give back exactly the same character.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/controller.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/row_panel.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/saves.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

// ------------------------------------------------------------ pictures

/// The pictures of one look of the character: front, back (both the
/// whole body from a camera that never moves) and the face (framed on
/// the character as it was before the press, the same for both).
class Views {
  Views(this.px, this.frameKey);
  final List<Uint8List> px;
  final String frameKey;

  static const names = ['front', 'back', 'face', 'bust'];
  static const sizes = [(170, 320), (170, 320), (150, 150), (150, 150)];
}

final _renderer = Renderer();

Camera _camera(int view, FacetSpec frame) {
  if (view == 2) return frameCamera(frame, Framing.face);
  if (view == 3) {
    // Chin to chest, a little turned: necklaces, collars, earrings.
    const fov = 26.0;
    final torso = frame.neckY - frame.hipsY;
    final cam = Camera(yaw: 0.3, pitch: -0.04, fov: fov);
    cam.position =
        Vector3(0, frame.neckY - torso * 0.1, 0) -
        cam.forward * (torso * 1.15 / 2 / math.tan(fov / 2 * math.pi / 180));
    return cam;
  }
  const fov = 26.0;
  final cam = Camera(yaw: view == 0 ? 0.0 : math.pi, pitch: -0.05, fov: fov);
  // (Fixed: the tallest body fits, and a change of height shows.)
  const span = 2.5;
  cam.position =
      Vector3(0, 1.05, 0) -
      cam.forward * (span / 2 / math.tan(fov / 2 * math.pi / 180));
  return cam;
}

/// Close-ups of [d] (each of [framings] on [frame], 150 square): for
/// what is too small for the main pictures (a ring, a band, a sole).
Future<List<Uint8List>> renderClose(
  WidgetTester t,
  CharacterDesign d,
  FacetSpec frame,
  List<Framing> framings,
) async {
  return (await t.runAsync(() async {
    final model = FacetModel.build(d.toSpec(), FacetLook.ps1);
    final c = await instantiateFacet(model);
    try {
      relaxArms(c);
      final out = <Uint8List>[];
      for (final f in framings) {
        final scene = Scene(sky: 0xFF3A3F47, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        final rec = ui.PictureRecorder();
        _renderer.paint(
          ui.Canvas(rec),
          const ui.Size(150, 150),
          scene,
          frameCamera(frame, f),
          FacetLook.ps1.render.copyWith(fog: false),
        );
        _renderer.clearCache();
        scene.root.children.remove(c.root);
        final pic = rec.endRecording();
        final img = await pic.toImage(150, 150);
        final bd = await img.toByteData();
        img.dispose();
        pic.dispose();
        out.add(bd!.buffer.asUint8List());
      }
      return out;
    } finally {
      c.dispose();
    }
  }))!;
}

/// Where [close] looks.
const closeUps = [
  Framing.hands,
  Framing.wrist,
  Framing.ears,
  Framing.feet,
  Framing.neck,
  Framing.backTorso,
];

String frameKeyOf(FacetSpec s) {
  final f = shotOf(s, Framing.face);
  return '${f.y.toStringAsFixed(4)} ${f.span.toStringAsFixed(4)}';
}

/// Renders [d] (with the mood or held face the preview shows).
Future<Views> renderViews(
  WidgetTester t,
  CharacterDesign d, {
  required FacetSpec frame,
  Mood? mood,
  double strength = 1,
  FacetFace? expression,
}) async {
  return (await t.runAsync(() async {
    final model = FacetModel.build(d.toSpec(), FacetLook.ps1);
    final c = await instantiateFacet(model);
    try {
      relaxArms(c);
      if (mood != null) {
        await c.setFaceState(FaceState.mood(mood, strength));
      } else if (expression != null) {
        c.setFace(expression);
      }
      final out = <Uint8List>[];
      for (var v = 0; v < Views.names.length; v++) {
        final (w, h) = Views.sizes[v];
        final scene = Scene(sky: 0xFF3A3F47, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        final rec = ui.PictureRecorder();
        _renderer.paint(
          ui.Canvas(rec),
          ui.Size(w.toDouble(), h.toDouble()),
          scene,
          _camera(v, frame),
          FacetLook.ps1.render.copyWith(fog: false),
        );
        _renderer.clearCache();
        scene.root.children.remove(c.root);
        final pic = rec.endRecording();
        final img = await pic.toImage(w, h);
        final bd = await img.toByteData();
        img.dispose();
        pic.dispose();
        out.add(bd!.buffer.asUint8List());
      }
      return Views(out, frameKeyOf(frame));
    } finally {
      c.dispose();
    }
  }))!;
}

/// Pixels that differ between [a] and [b] (by more than a hair).
int changedPixels(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    if ((a[i] - b[i]).abs() > 6 ||
        (a[i + 1] - b[i + 1]).abs() > 6 ||
        (a[i + 2] - b[i + 2]).abs() > 6) {
      n++;
    }
  }
  return n;
}

/// How far pixel (r,g,b) is from colour [c] shaded (the PS1 look paints
/// shade and light into the cloth, and the facets carry baked light):
/// the distance to the nearest k·c, k from 0.4 to 1.3.
double shadeDistance(int r, int g, int b, int c) {
  final cr0 = (c >> 16 & 255).toDouble(),
      cg0 = (c >> 8 & 255).toDouble(),
      cb0 = (c & 255).toDouble();
  if (cr0 * cr0 + cg0 * cg0 + cb0 * cb0 < 40 * 40) {
    // (Black: anything that dark.)
    return math.max(0, math.max(r, math.max(g, b)) - 45.0);
  }
  var best = double.infinity;
  // The colour lit or shaded, and its lights (painters mix a colour up
  // to half way to white for an edge or a shine).
  for (final t in const [0.0, 0.15, 0.3, 0.5]) {
    final cr = cr0 + (255 - cr0) * t,
        cg = cg0 + (255 - cg0) * t,
        cb = cb0 + (255 - cb0) * t;
    final cc = cr * cr + cg * cg + cb * cb;
    final k = ((r * cr + g * cg + b * cb) / cc).clamp(0.4, 1.3);
    final dr = r - k * cr, dg = g - k * cg, db = b - k * cb;
    best = math.min(best, math.sqrt(dr * dr + dg * dg + db * db));
  }
  return best;
}

/// The nearest a changed pixel comes to [c] (and that pixel).
(double, int) nearestChanged(Views before, Views after, int c) {
  var best = double.infinity;
  var at = 0;
  for (var v = 0; v < Views.names.length; v++) {
    final a = before.px[v], b = after.px[v];
    for (var i = 0; i < a.length; i += 4) {
      if ((a[i] - b[i]).abs() <= 6 &&
          (a[i + 1] - b[i + 1]).abs() <= 6 &&
          (a[i + 2] - b[i + 2]).abs() <= 6) {
        continue;
      }
      final d = shadeDistance(b[i], b[i + 1], b[i + 2], c);
      if (d < best) {
        best = d;
        at = 0xFF000000 | b[i] << 16 | b[i + 1] << 8 | b[i + 2];
      }
    }
  }
  return (best, at);
}

/// Most common colours among the changed pixels (for the report).
List<int> commonChanged(Views before, Views after, {int top = 3}) {
  final count = <int, int>{};
  for (var v = 0; v < Views.names.length; v++) {
    final a = before.px[v], b = after.px[v];
    for (var i = 0; i < a.length; i += 4) {
      if (a[i] == b[i] && a[i + 1] == b[i + 1] && a[i + 2] == b[i + 2]) {
        continue;
      }
      // (Grouped by 5 bits a channel, as the PS1 page has them.)
      final k = (b[i] >> 3) << 10 | (b[i + 1] >> 3) << 5 | b[i + 2] >> 3;
      count[k] = (count[k] ?? 0) + 1;
    }
  }
  final keys = count.keys.toList()
    ..sort((x, y) => count[y]!.compareTo(count[x]!));
  return [
    for (final k in keys.take(top))
      0xFF000000 |
          ((k >> 10 & 31) << 3) << 16 |
          ((k >> 5 & 31) << 3) << 8 |
          (k & 31) << 3,
  ];
}

/// A PNG of [shots] side by side (each: its three views).
Future<Uint8List> pngOf(WidgetTester t, List<Views> shots) async {
  return (await t.runAsync(() async {
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    var x = 0.0;
    var hMax = 0;
    for (final s in shots) {
      for (var v = 0; v < Views.names.length; v++) {
        final (w, h) = Views.sizes[v];
        final img = await _decode(s.px[v], w, h);
        canvas.drawImage(img, ui.Offset(x, 0), ui.Paint());
        x += w + 2;
        if (v == 2) {
          // (The bust goes under the face.)
          final (w3, h3) = Views.sizes[3];
          final b = await _decode(s.px[3], w3, h3);
          canvas.drawImage(b, ui.Offset(x - w - 2, h + 2.0), ui.Paint());
          hMax = math.max(hMax, h + 2 + h3);
          break;
        }
        hMax = math.max(hMax, h);
      }
      x += 10;
    }
    final img = await rec.endRecording().toImage(x.ceil(), hMax);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd!.buffer.asUint8List();
  }))!;
}

Future<ui.Image> _decode(Uint8List rgba, int w, int h) async {
  final buf = await ui.ImmutableBuffer.fromUint8List(rgba);
  final desc = ui.ImageDescriptor.raw(
    buf,
    width: w,
    height: h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await desc.instantiateCodec();
  return (await codec.getNextFrame()).image;
}

/// A sheet of the cast: each one's front picture, [cols] across.
Future<Uint8List> contactSheet(
  WidgetTester t,
  List<(String, CharacterDesign)> cast, {
  int cols = 6,
}) async {
  final shots = <Views>[
    for (final (_, d) in cast) await renderViews(t, d, frame: d.toSpec()),
  ];
  return (await t.runAsync(() async {
    final (w, h) = Views.sizes[0];
    final rows = (cast.length + cols - 1) ~/ cols;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    for (var i = 0; i < cast.length; i++) {
      final img = await _decode(shots[i].px[0], w, h);
      canvas.drawImage(
        img,
        ui.Offset((i % cols) * (w + 4.0), (i ~/ cols) * (h + 4.0)),
        ui.Paint(),
      );
    }
    final img = await rec.endRecording().toImage(
      cols * (w + 4),
      rows * (h + 4),
    );
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd!.buffer.asUint8List();
  }))!;
}

// ------------------------------------------------------------ the log

/// What became of one press.
class Step {
  Step(this.n, this.input, this.where, this.kind, this.diff, this.px);
  final int n;
  final String input, where;

  /// 'nav' (moved, nothing else), 'noop' (meant to change something,
  /// nothing changed), 'change' (the design), 'preview' (only what the
  /// model shows: a grid's cursor, the mixer, a mood).
  final String kind;
  final String diff;

  /// Changed pixels: front, back, face, bust.
  final List<int> px;
  String? note;
  String? broken;

  /// Why a BROKEN-looking press is all right after all.
  String? justified;
  String? png;

  /// Set when a face change painted nothing because other parts of this
  /// face are drawn over it, while the same change shows on a plain face.
  String? covered;

  Map<String, Object?> toJson() => {
    'n': n,
    'input': input,
    'where': where,
    'kind': kind,
    'diff': diff,
    'px': px,
    'note': ?note,
    'broken': ?broken,
    'justified': ?justified,
    'png': ?png,
  };

  static Step fromJson(Map<String, Object?> j) =>
      Step(
          j['n']! as int,
          j['input']! as String,
          j['where']! as String,
          j['kind']! as String,
          j['diff']! as String,
          [for (final x in j['px']! as List) x as int],
        )
        ..note = j['note'] as String?
        ..broken = j['broken'] as String?
        ..justified = j['justified'] as String?
        ..png = j['png'] as String?;

  @override
  String toString() {
    final p = px.isEmpty ? '' : ' px=${px.join('/')}';
    final b = broken == null
        ? ''
        : justified == null
        ? '  ** BROKEN: $broken${png == null ? '' : ' [$png]'}'
        : '  (ok: $broken: $justified)';
    final nt = note == null ? '' : '  ($note)';
    final df = diff.isEmpty ? '' : '  $diff';
    return '${n.toString().padLeft(4)} ${input.padRight(6)} $kind$p  '
        '@ $where$df$nt$b';
  }
}

/// The keys of two JSON maps that differ, with their new values.
String jsonDiff(Map<String, Object?> a, Map<String, Object?> b) {
  final out = <String>[];
  void walk(String path, Object? x, Object? y) {
    if (jsonEncode(x) == jsonEncode(y)) return;
    if (x is Map && y is Map) {
      for (final k in {...x.keys, ...y.keys}) {
        walk(path.isEmpty ? '$k' : '$path.$k', x[k], y[k]);
      }
      return;
    }
    String show(Object? v) {
      if (v is int && v > 0xFFFFFF) return hexOf(v);
      final s = jsonEncode(v);
      return s.length > 40 ? '${s.substring(0, 37)}...' : s;
    }

    out.add('$path: ${show(x)} -> ${show(y)}');
  }

  walk('', a, b);
  return out.join('; ');
}

String buttonName(PadButton b) => switch (b) {
  PadButton.up => 'Up',
  PadButton.down => 'Down',
  PadButton.left => 'Left',
  PadButton.right => 'Right',
  PadButton.south => 'A',
  PadButton.east => 'B',
  PadButton.west => 'X',
  PadButton.north => 'Y',
  PadButton.l1 => 'LB',
  PadButton.r1 => 'RB',
  PadButton.l2 => 'LT',
  PadButton.r2 => 'RT',
  PadButton.start => 'Start',
  PadButton.select => 'Select',
  PadButton.l3 => 'L3',
  PadButton.r3 => 'R3',
};

// ------------------------------------------------------------ personas

/// One character's plan: where it starts, what it goes for, and how it
/// gets there.
class Persona {
  const Persona(
    this.name,
    this.origin, {
    this.prefs = const {},
    this.seed = 1,
    this.bias = 0,
    this.steps = 4,
    this.outfit = 0,
    this.hue = 0,
    this.flags = const {},
  });
  final String name;

  /// The Origin to start from ('Juno', 'Kei', 'Bo', 'Random 4'...).
  final String origin;

  /// Row label -> what to pick there (a word in the choice's label).
  final Map<String, String> prefs;
  final int seed;

  /// Numbers: +1 to the top, -1 to the bottom, 0 either way.
  final int bias;

  /// Presses on a number row.
  final int steps;

  /// Which Outfits page to pick a look on (0..3; -1: none).
  final int outfit;

  /// The hue the colour mixer goes for (degrees).
  final double hue;

  /// 'random' (Randomise everything first), 'revisit' (pick another,
  /// then back), 'backforth' (colours: there and back), 'undo' (shuffle
  /// pages, then undo and redo), 'twice' (the clothes pages again after
  /// changing the top), 'mychars' (load back through Start's My
  /// characters, not the Locker), 'reset' (press Reset buttons),
  /// 'jacketoff', 'nomixer', 'words' (type a word).
  final Set<String> flags;

  bool has(String f) => flags.contains(f);
}

/// A stable number from strings.
int hashOf(List<Object> parts) {
  var h = 0x811C9DC5;
  for (final c in parts.join('|').codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
  }
  return h;
}

// ------------------------------------------------------------ the app

/// The creator, as on a TV, with storage in a temporary folder.
Future<CreatorHomeState> pumpCast(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // (The app's pictures are made in the test's fake time; the cast's
  // pictures in real time must not wait on an upload made there.)
  TextureCache.instance.enabled = false;
  addTearDown(() => TextureCache.instance.enabled = true);
  final dir = Directory.systemTemp.createTempSync('cast_build');
  addTearDown(() => dir.deleteSync(recursive: true));
  final services = (await tester.runAsync(
    () => ShellServices.create(appConfig, root: dir),
  ))!;
  final factory = ModelFactory(inline: true);
  await tester.pumpWidget(
    ShellApp(
      services: services,
      home: (_) => CreatorApp(
        factory: factory,
        thumbs: ThumbCache(factory, enabled: false),
        home: CreatorHome(
          sfx: Sfx(enabled: false),
          library: CharacterLibrary(services.storage)..loaded = true,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
  home.setInputMode(InputMode.pad);
  return home;
}

/// Rows a persona never presses, and why.
const skippedRows = <String, String>{
  'Name':
      'the name is typed on the keyboard; it is not drawn on the '
      'model (the cast is named directly)',
  'Paint your chest print': 'opens the paint editor (paint_test covers it)',
  'Paint your back print': 'opens the paint editor (paint_test covers it)',
  'Edit your painting': 'opens the paint editor (paint_test covers it)',
};

/// Pages a persona does not build on, and why.
const skippedPages = <String, String>{
  'Moves › Moves':
      'moves only play in the preview; they are not part of '
      'the character',
  'Moves › Pose':
      'the pose of the saved picture, not part of the '
      'character',
};

/// The pages in the order a persona works through them.
List<(String, String)> planPages(Persona p) => [
  ('presets', 'Origins'),
  if (p.outfit >= 0)
    (
      'outfits',
      categories.firstWhere((c) => c.id == 'outfits').subs[p.outfit % 4].label,
    ),
  for (final c in categories)
    if (c.id != 'presets' && c.id != 'outfits' && c.id != 'moves')
      for (final s in c.subs) (c.id, s.label),
];

class CastBuilder {
  CastBuilder(this.t, this.home, this.p, {this.fast = false, this.shotsDir});
  final WidgetTester t;
  final CreatorHomeState home;
  final Persona p;
  final bool fast;

  /// Where the before/after pictures of BROKEN presses go (null: none).
  final Directory? shotsDir;

  final steps = <Step>[];

  /// Page -> rows seen there, and the rows used.
  final seen = <String, Set<String>>{};
  final touched = <String, Set<String>>{};

  final _shots = <String, Views>{};
  int renderMs = 0, renders = 0, pumpMs = 0;
  int _visit = 0;

  PanelNav get nav => home.nav;
  CreatorController get ctl => home.ctl;
  String get page => '${home.category.label} › ${home.sub.label}';

  (Mood?, double, FacetFace?) get _face =>
      (ctl.mood, ctl.moodStrength, ctl.expression);

  String get _shownKey =>
      '${jsonEncode(ctl.shown.toJson())}|${ctl.mood}|'
      '${ctl.moodStrength}|${ctl.expression}';

  /// Pictures of [d] with the face [face], the face view framed on
  /// [frame] (kept: the same look is not rendered twice).
  Future<Views> shotOf(
    CharacterDesign d,
    (Mood?, double, FacetFace?) face,
    FacetSpec frame,
  ) async {
    final key = '${jsonEncode(d.toJson())}|$face|${frameKeyOf(frame)}';
    final have = _shots.remove(key);
    if (have != null) return _shots[key] = have;
    final sw = Stopwatch()..start();
    final v = await renderViews(
      t,
      d,
      frame: frame,
      mood: face.$1,
      strength: face.$2,
      expression: face.$3,
    );
    renderMs += sw.elapsedMilliseconds;
    renders++;
    _shots[key] = v;
    while (_shots.length > 8) {
      _shots.remove(_shots.keys.first);
    }
    return v;
  }

  /// Pictures of what the model shows now.
  Future<Views> shotOfNow([FacetSpec? frame]) =>
      shotOf(ctl.shown, _face, frame ?? ctl.shown.toSpec());

  PageRow? get row => nav.current;

  PageRow? _byId(String id) =>
      nav.rows().where((x) => rowKey(x) == id).firstOrNull;

  String where() {
    final l = nav.layer;
    final rows = nav.rows();
    if (padScopes.isNotEmpty) return '$page › (menu/keyboard)';
    if (l is GridLayer) {
      final r = nav.rowOf(rows, l);
      final cell = r is ChoiceRow && l.at < r.choices.length
          ? r.choices[l.at].label
          : r is ColourRow
          ? (r.custom && l.at == 0
                ? 'Custom'
                : () {
                    final k = l.at - (r.custom ? 1 : 0);
                    final c = k >= 0 && k < r.cells.length ? r.cells[k] : null;
                    return c == null ? r.noneLabel : hexOf(c);
                  }())
          : '${l.at}';
      return '$page › ${r?.label} [grid: $cell]';
    }
    if (l is PickerLayer) {
      final r = nav.rowOf(rows, l);
      return '$page › ${r?.label} [mixer ${hexOf(l.color)}]';
    }
    return '$page › ${row?.label ?? '-'}';
  }

  Future<void> idle([int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 40));
    }
  }

  /// Presses [b] and records it. [colour]: the colour this press picks
  /// (checked in the pixels and on the row); [label]: the choice it
  /// picks (checked on the row [rowId]); [meant]: it is meant to change
  /// something (otherwise a press that changes nothing is navigation).
  Future<Step> press(
    PadButton b, {
    int? colour,
    String? label,
    String? rowId,
    bool meant = false,
    bool settle = false,
    String? note,
  }) async {
    final where = this.where();
    final design0 = ctl.design, shownD0 = ctl.shown, face0 = _face;
    final d0 = design0.toJson();
    final s0 = _shownKey;
    final shown0 = shownD0.toJson();
    final mood0 = '${ctl.mood}|${ctl.moodStrength}|${ctl.expression}';
    final sw = Stopwatch()..start();
    home.handlePad(b);
    if (b == PadButton.l2 || b == PadButton.r2) home.onPadRelease(b);
    await t.pump();
    await t.pump(const Duration(milliseconds: 20));
    if (settle) await idle();
    pumpMs += sw.elapsedMilliseconds;
    final d1 = ctl.design.toJson();
    final s1 = _shownKey;
    final designChanged = jsonEncode(d0) != jsonEncode(d1);
    final shownChanged = s0 != s1;
    final kind = designChanged
        ? 'change'
        : shownChanged
        ? 'preview'
        : meant
        ? 'noop'
        : 'nav';
    var diff = '';
    if (designChanged) {
      diff = jsonDiff(d0, d1);
    } else if (shownChanged) {
      final mood1 = '${ctl.mood}|${ctl.moodStrength}|${ctl.expression}';
      diff = mood1 != mood0
          ? 'mood: $mood0 -> $mood1'
          : 'preview ${jsonDiff(shown0, ctl.shown.toJson())}';
    }
    final px = <int>[];
    final step = Step(steps.length + 1, buttonName(b), where, kind, diff, px)
      ..note = note;
    steps.add(step);
    if (verbose) {
      // ignore: avoid_print
      print(
        '${p.name} ${step.n} ${step.input} ${step.where} '
        '(render $renders: ${renderMs}ms, pump ${pumpMs}ms)',
      );
    }
    if (!shownChanged && !designChanged) {
      if (meant) {
        step.broken = 'the press changed nothing';
        // (Refused, and the page says why: not broken.)
        final why =
            ctl.problem ??
            nav
                .rows()
                .whereType<NoteRow>()
                .where((r) => r.warn)
                .firstOrNull
                ?.label;
        final l = nav.layer;
        final r = l is GridLayer ? nav.rowOf(nav.rows(), l) : null;
        final greyed =
            r is ChoiceRow && l is GridLayer && l.at < r.choices.length
            ? r.choices[l.at].note
            : null;
        if (greyed != null) {
          step.covered = 'a greyed-out cell, which says why: $greyed';
        } else if (why != null) {
          step.covered = 'refused, and the page says why: $why';
        }
        step.justified = justify(step);
      }
      return step;
    }
    // A change of the design is seen against the design before it (a
    // grid's pick against what was chosen, not the preview of the same
    // cell); a preview against what was shown.
    final from = designChanged ? design0 : shownD0;
    final frame = from.toSpec();
    final before = await shotOf(from, face0, frame);
    final after = await shotOf(
      designChanged ? ctl.design : ctl.shown,
      _face,
      frame,
    );
    _lastPair = (before, after);
    _lastDesigns = (
      from.toJson(),
      (designChanged ? ctl.design : ctl.shown).toJson(),
    );
    for (var v = 0; v < Views.names.length; v++) {
      px.add(changedPixels(before.px[v], after.px[v]));
    }
    final problems = <String>[];
    if (px.every((n) => n < 2)) {
      // (Too small for the main pictures? Then close up.)
      final a = await renderClose(t, from, frame, closeUps);
      final b = await renderClose(
        t,
        designChanged ? ctl.design : ctl.shown,
        frame,
        closeUps,
      );
      final seen = [
        for (var i = 0; i < closeUps.length; i++)
          if (changedPixels(a[i], b[i]) >= 2)
            '${closeUps[i].name} ${changedPixels(a[i], b[i])}',
      ];
      if (seen.isEmpty) {
        problems.add('no visible change');
      } else {
        step.note = '${step.note ?? ''} (close up: ${seen.join(', ')})'.trim();
      }
    }
    if (colour != null && px.any((n) => n >= 2)) {
      final (dist, at) = nearestChanged(before, after, colour);
      if (dist > 34) {
        final common = commonChanged(before, after).map(hexOf).join(' ');
        problems.add(
          'picked ${hexOf(colour)} (${colourWords(colour)}) but the model '
          'got $common (nearest ${hexOf(at)})',
        );
      }
    }
    if (rowId != null && (label != null || colour != null)) {
      final r = nav.rows().where((x) => rowKey(x) == rowId).firstOrNull;
      if (r is ChoiceRow && label != null && r.kind == ChoiceKind.one) {
        if (r.value != label) {
          problems.add('picked "$label" but the row shows "${r.value}"');
        }
      } else if (r is ColourRow && colour != null && r.value != colour) {
        problems.add(
          'picked ${hexOf(colour)} but the row shows '
          '${r.value == null ? r.noneLabel : hexOf(r.value!)}',
        );
      }
    }
    if (problems.length == 1 && px.every((n) => n < 6)) {
      step.covered = coveredOnFace(_lastDesigns!.$1, _lastDesigns!.$2);
      if (step.covered == null && problems.first == 'no visible change') {
        step.covered = await _coveredBy(
          from,
          designChanged ? ctl.design : ctl.shown,
          _face,
        );
      }
    }
    if (problems.isNotEmpty) {
      await flag(step, problems.join('; '), [before, after]);
    }
    return step;
  }

  /// Why a change shows nothing: the hair (or a hat) covers it, as the
  /// same change with a buzz cut and no hat shows. Null if not.
  Future<String?> _coveredBy(
    CharacterDesign a,
    CharacterDesign b,
    (Mood?, double, FacetFace?) face,
  ) async {
    // What may cover it, and the design without it.
    final ways = <(String, CharacterDesign Function(CharacterDesign))>[
      if (a.hair != 'buzzCut' || a.accessories[PartSlot.head] != null)
        (
          a.accessories[PartSlot.head] != null ? 'the hair or hat' : 'the hair',
          (d) => d.copyWith(
            hair: 'buzzCut',
            accessories: {...d.accessories}..remove(PartSlot.head),
          ),
        ),
      if ((a.socks != b.socks ||
              jsonDiff(a.toJson(), b.toJson()).contains('sock')) &&
          a.bottom != 'shorts_short')
        (
          'the bottoms (with short shorts it shows)',
          (d) => d.copyWith(bottom: 'shorts_short'),
        ),
      if (a.outer != null && !a.outerOpen)
        (
          'the zipped jacket (the Top page says so)',
          (d) => CharacterDesign.fromJson(d.toJson()..remove('outer')),
        ),
    ];
    for (final (what, bare) in ways) {
      final frame = bare(a).toSpec();
      final x = await shotOf(bare(a), face, frame);
      final y = await shotOf(bare(b), face, frame);
      final px = [
        for (var v = 0; v < Views.names.length; v++)
          changedPixels(x.px[v], y.px[v]),
      ];
      if (px.any((n) => n >= 2)) {
        return 'covered by $what (without it, it shows: px=${px.join('/')})';
      }
    }
    return null;
  }

  void _dropPng(Step x) {
    final png = x.png;
    x.png = null;
    if (png == null || shotsDir == null) return;
    for (final ext in ['.png', '.json']) {
      final f = File(
        '${shotsDir!.path}/${png.split('/').last.replaceAll('.png', ext)}',
      );
      if (f.existsSync()) f.deleteSync();
    }
  }

  Future<void> flag(Step s, String why, List<Views> shots) async {
    s.broken = why;
    s.justified = justify(s);
    if (s.justified == null && shotsDir != null) {
      final name =
          '${p.name.toLowerCase()}_${s.n.toString().padLeft(4, '0')}.png';
      final png = await pngOf(t, shots);
      File('${shotsDir!.path}/$name')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png);
      final ds = _lastDesigns;
      if (ds != null && debugDesigns) {
        File('${shotsDir!.path}/${name.replaceAll('.png', '.json')}')
            .writeAsStringSync(jsonEncode({'before': ds.$1, 'after': ds.$2}));
      }
      s.png = 'broken/$name';
    }
  }

  /// Renders what is shown now, so the next press has its before.
  Future<void> prime() async {
    await shotOfNow();
  }

  /// [press], with the before picture made first.
  Future<Step> go(
    PadButton b, {
    int? colour,
    String? label,
    String? rowId,
    bool meant = false,
    bool settle = false,
    String? note,
  }) async {
    await prime();
    return press(
      b,
      colour: colour,
      label: label,
      rowId: rowId,
      meant: meant,
      settle: settle,
      note: note,
    );
  }

  void touch([String? label]) {
    final l = label ?? row?.label;
    if (l == null) return;
    (touched[page] ??= {}).add(l);
  }

  // ------------------------------------------------------------ moving

  Future<void> closeLayers() async {
    for (var i = 0; i < 4 && (nav.layer != null || padScopes.isNotEmpty); i++) {
      await go(PadButton.east, settle: padScopes.isNotEmpty);
    }
  }

  Future<void> toPage(String catId, String subLabel) async {
    await closeLayers();
    final target = categories.indexWhere((c) => c.id == catId);
    for (var i = 0; i < 20 && home.cat != target; i++) {
      final fwd = (target - home.cat) % categories.length;
      await go(fwd <= categories.length ~/ 2 ? PadButton.r2 : PadButton.l2);
    }
    for (var i = 0; i < 12 && home.sub.label != subLabel; i++) {
      await go(PadButton.r1);
    }
    expect(home.sub.label, subLabel, reason: 'reached $catId › $subLabel');
  }

  String? get _cursorKey {
    final rows = nav.rows();
    final i = nav.cursorIn(rows);
    return i < 0 ? null : rowKey(rows[i]);
  }

  void _see() {
    for (final r in nav.rows()) {
      if (r.selectable) (seen[page] ??= {}).add(r.label);
    }
  }

  /// Walks the page from its top row to its bottom one, changing each.
  Future<void> walkPage() async {
    for (var i = 0; i < 60; i++) {
      final k = _cursorKey;
      await go(PadButton.up);
      if (_cursorKey == k) break;
    }
    final done = <String>{};
    for (var guard = 0; guard < 90; guard++) {
      _see();
      final key = _cursorKey;
      if (key == null) break;
      if (done.add(key)) {
        await act();
        await closeLayers();
      }
      final k = _cursorKey;
      await go(PadButton.down);
      if (_cursorKey == k) break;
    }
    _see();
  }

  int _h(String what) => hashOf([p.seed, page, row?.label ?? '', what, _visit]);

  /// Changes the row under the cursor, as the persona would.
  Future<void> act() async {
    _visit++;
    final r = row;
    if (r == null) return;
    if (skippedRows.containsKey(r.label)) return;
    switch (r) {
      case ChoiceRow():
        await _choice(r);
      case ColourRow():
        await _colour(r);
      case NumberRow():
        await _number(r);
      case SwitchRow():
        await _switch(r);
      case ActionRow():
        await _action(r);
      default:
        break;
    }
  }

  // ------------------------------------------------------------ choices

  int? _target(ChoiceRow r) {
    final cand = [
      for (var i = 0; i < r.choices.length; i++)
        if (!r.choices[i].selected && r.choices[i].note == null) i,
    ];
    if (cand.isEmpty) return null;
    final want = p.prefs[r.label]?.toLowerCase();
    if (want != null) {
      for (final i in cand) {
        if (r.choices[i].label.toLowerCase().contains(want)) return i;
      }
    }
    return cand[_h('choice') % cand.length];
  }

  Future<void> _choice(ChoiceRow r) async {
    final id = rowKey(r);
    if (r.kind == ChoiceKind.add) return;
    if (r.kind == ChoiceKind.many) {
      touch();
      await go(PadButton.south);
      final n = r.choices.length;
      for (var k = 0; k < 2; k++) {
        await _gridTo(id, (_h('many$k') % n));
        await go(PadButton.south, meant: true);
      }
      await go(PadButton.east);
      return;
    }
    final target = _target(r);
    if (target == null) return;
    touch();
    final was = r.at;
    final wasLabel = was < 0 ? null : r.choices[was].label;
    final wasDesign = ctl.design.toJson();
    final wasShot = await shotOfNow();
    await _pick(id, target, r.choices[target].label);
    // Back to what it was, and it must be the same again.
    final revisit =
        p.has('revisit') && wasLabel != null && _h('revisit') % 3 == 0;
    if (!revisit) return;
    final now = nav.rows().where((x) => rowKey(x) == id).firstOrNull;
    if (now is! ChoiceRow) return;
    final back = now.choices.indexWhere((c) => c.label == wasLabel);
    final step = steps.last;
    if (back < 0) {
      await flag(step, 'can\'t go back: "$wasLabel" is no longer offered', [
        wasShot,
        await shotOfNow(),
      ]);
      return;
    }
    if (now.choices[back].note != null) {
      await flag(
        step,
        'can\'t go back to "$wasLabel": ${now.choices[back].note}',
        [wasShot, await shotOfNow()],
      );
      return;
    }
    await _pick(id, back, wasLabel, note: 'back to "$wasLabel"');
    final again = ctl.design.toJson();
    if (jsonEncode(again) != jsonEncode(wasDesign)) {
      final now = await shotOf(
        ctl.design,
        _face,
        CharacterDesign.fromJson(wasDesign).toSpec(),
      );
      final px = [
        for (var v = 0; v < Views.names.length; v++)
          changedPixels(wasShot.px[v], now.px[v]),
      ];
      final diff = jsonDiff(wasDesign, again);
      if (px.any((n) => n > 0)) {
        await flag(
          steps.last,
          'going back to "$wasLabel" is not the same: $diff px=$px',
          [wasShot, now],
        );
      } else {
        steps.last.note = 'back: looks the same ($diff)';
      }
    }
  }

  /// Picks choice [k] of row [id]: by the grid or the d-pad.
  Future<void> _pick(String id, int k, String label, {String? note}) async {
    var r = _byId(id);
    if (r is! ChoiceRow) return;
    final viaGrid = r.opensGrid && (_h('grid$k') % 3 != 0 || fast);
    if (viaGrid) {
      await go(PadButton.south);
      if (nav.layer is! GridLayer) return;
      await _gridTo(id, k);
      await go(
        PadButton.south,
        label: label,
        rowId: id,
        meant: true,
        note: note,
      );
      return;
    }
    // The d-pad: right (or left, if nearer) until it is there.
    final n = r.choices.length;
    final dir = ((k - r.at) % n) <= n ~/ 2 ? 1 : -1;
    for (var i = 0; i < 8; i++) {
      final now = _byId(id);
      if (now is! ChoiceRow) return;
      r = now;
      if (r.at == k) break;
      // (The last press is the one that lands: checked against the row.)
      final next = _stepFrom(r, dir);
      await go(
        dir > 0 ? PadButton.right : PadButton.left,
        meant: true,
        label: next == null ? null : r.choices[next].label,
        rowId: id,
        note: note,
      );
    }
  }

  int? _stepFrom(ChoiceRow r, int dir) {
    final n = r.choices.length, i = r.at;
    for (var k = 1; k <= n; k++) {
      final j = i < 0 ? (dir > 0 ? k - 1 : n - k) : ((i + dir * k) % n + n) % n;
      if (j == i) return null;
      if (r.choices[j].note == null) return j;
    }
    return null;
  }

  /// Moves an open grid's cursor to cell [k].
  Future<void> _gridTo(String id, int k) async {
    for (var guard = 0; guard < 60; guard++) {
      final l = nav.layer;
      if (l is! GridLayer || l.at == k) return;
      final cols = math.max(1, l.cols);
      final lines = k ~/ cols - l.at ~/ cols;
      final b = lines >= 3
          ? PadButton.r1
          : lines <= -3
          ? PadButton.l1
          : lines > 0
          ? PadButton.down
          : lines < 0
          ? PadButton.up
          : k > l.at
          ? PadButton.right
          : PadButton.left;
      final at = l.at;
      await go(b);
      if ((nav.layer as GridLayer?)?.at == at) {
        // (Stuck: along the line instead.)
        await go(k > at ? PadButton.right : PadButton.left);
        if ((nav.layer as GridLayer?)?.at == at) return;
      }
    }
  }

  // ------------------------------------------------------------ colours

  /// A palette colour far from [now] (and from [not]).
  int? _farColour(ColourRow r, int? now, {int? not}) {
    final cells = [
      for (var i = 0; i < r.cells.length; i++)
        if (r.cells[i] != null) i,
    ];
    if (cells.isEmpty) return null;
    double dist(int? a, int b) {
      if (a == null) return 999;
      final dr = (a >> 16 & 255) - (b >> 16 & 255);
      final dg = (a >> 8 & 255) - (b >> 8 & 255);
      final db = (a & 255) - (b & 255);
      return math.sqrt((dr * dr + dg * dg + db * db).toDouble());
    }

    final looks = now ?? r.noneShows;
    final ranked = [...cells]
      ..sort(
        (a, b) => (math.min(dist(looks, r.cells[b]!), dist(not, r.cells[b]!)))
            .compareTo(
              math.min(dist(looks, r.cells[a]!), dist(not, r.cells[a]!)),
            ),
      );
    final top = ranked.take(math.max(1, ranked.length ~/ 3)).toList();
    return top[_h('far') % top.length];
  }

  Future<void> _colour(ColourRow r) async {
    final id = rowKey(r);
    touch();
    final mode = fast || p.has('nomixer') || !r.custom
        ? (_h('cmode') % 3 == 0 ? 'step' : 'swatch')
        : switch (_h('cmode') % 4) {
            0 => 'step',
            1 => 'mixer',
            _ => 'swatch',
          };
    switch (mode) {
      case 'step':
        final n = 1 + _h('n') % 2;
        for (var i = 0; i < n; i++) {
          final cur = _byId(id);
          if (cur is! ColourRow) return;
          final before = cur.value;
          await go(PadButton.right, meant: true, rowId: id);
          final after = _byId(id);
          if (after is! ColourRow) return;
          final v = after.value;
          // (Checked once it is known what the row shows now.)
          final s = steps.last;
          if (v != null && v != before && s.kind == 'change') {
            await _checkColour(s, v);
          }
        }
      case 'mixer':
        await _mixer(id);
      default:
        final k = _farColour(r, r.value);
        if (k == null) return;
        await _swatch(id, k);
        if (p.has('backforth') && _h('bf') % 2 == 0) {
          final first = r.cells[k]!;
          final firstShot = await shotOfNow();
          final firstDesign = ctl.design.toJson();
          final cur = _byId(id);
          if (cur is! ColourRow) return;
          final k2 = _farColour(cur, first, not: r.value);
          if (k2 == null || k2 == k) return;
          await _swatch(id, k2);
          await _swatch(id, k, note: 'back to ${hexOf(first)}');
          final again = await shotOfNow();
          final same =
              jsonEncode(ctl.design.toJson()) == jsonEncode(firstDesign);
          final px = [
            for (var v = 0; v < Views.names.length; v++)
              changedPixels(firstShot.px[v], again.px[v]),
          ];
          if (!same || px.any((n) => n > 0)) {
            await flag(
              steps.last,
              'colour there and back is not the same: '
              '${jsonDiff(firstDesign, ctl.design.toJson())} px=$px',
              [firstShot, again],
            );
          }
        }
    }
  }

  /// The colour check on a press already made ([v]: what it picked).
  Future<void> _checkColour(Step s, int v) async {
    // (The pictures of the press are the last two.)
    if (s.broken != null || s.px.every((n) => n < 2)) return;
    final pair = _lastPair;
    if (pair == null) return;
    final (before, after) = pair;
    final (dist, at) = nearestChanged(before, after, v);
    if (dist > 34) {
      await flag(
        s,
        'stepped to ${hexOf(v)} (${colourWords(v)}) but the model got '
        '${commonChanged(before, after).map(hexOf).join(' ')} '
        '(nearest ${hexOf(at)})',
        [before, after],
      );
    }
  }

  (Views, Views)? _lastPair;
  (Map<String, Object?>, Map<String, Object?>)? _lastDesigns;

  Future<void> _swatch(String id, int cell, {String? note}) async {
    await go(PadButton.south);
    final l = nav.layer;
    if (l is! GridLayer) return;
    final r = _byId(id);
    if (r is! ColourRow) return;
    final k = cell + (r.custom ? 1 : 0);
    await _gridTo(id, k);
    await go(
      PadButton.south,
      colour: r.cells[cell],
      rowId: id,
      meant: true,
      note: note,
    );
  }

  Future<void> _mixer(String id) async {
    await go(PadButton.south);
    if (nav.layer is! GridLayer) return;
    await _gridTo(id, 0);
    await go(PadButton.south);
    final l = nav.layer;
    if (l is! PickerLayer) return;
    // Hue toward the persona's (10° a press), colour and light up.
    final dh = ((p.hue - l.h + 540) % 360) - 180;
    final hueSteps = (dh / 10).round().clamp(-12, 12);
    for (var i = 0; i < hueSteps.abs(); i++) {
      await go(hueSteps > 0 ? PadButton.right : PadButton.left);
    }
    await go(PadButton.down);
    final sat = ((0.95 - l.s) / 0.05).round().clamp(0, 10);
    for (var i = 0; i < sat; i++) {
      await go(PadButton.right);
    }
    await go(PadButton.down);
    final val = ((0.9 - l.v) / 0.05).round().clamp(-6, 10);
    for (var i = 0; i < val.abs(); i++) {
      await go(val > 0 ? PadButton.right : PadButton.left);
    }
    await go(PadButton.down);
    final c = l.color;
    await go(PadButton.south, colour: c, rowId: id, meant: true);
  }

  // ------------------------------------------------------------ the rest

  Future<void> _number(NumberRow r) async {
    touch();
    final dir = p.bias != 0 ? p.bias : (_h('dir') % 2 == 0 ? 1 : -1);
    final n = fast ? 1 : p.steps;
    final first = steps.length;
    for (var i = 0; i < n; i++) {
      final cur = _byId(rowKey(r));
      final atEnd =
          cur is NumberRow &&
          (dir > 0
              ? cur.shownValue >= cur.max - 1e-9
              : cur.shownValue <= cur.min + 1e-9);
      if (atEnd) break;
      await go(dir > 0 ? PadButton.right : PadButton.left, meant: true);
    }
    // A step can be finer than a texel: fine if the row's other presses
    // show (a row none of whose presses shows stays BROKEN).
    final made = steps
        .sublist(first)
        .where((x) => x.kind == 'change' || x.kind == 'preview');
    if (made.any((x) => x.px.any((n) => n >= 2))) {
      for (final x in made) {
        if (x.broken == 'no visible change' && x.justified == null) {
          x.justified =
              'a step finer than a texel; the row\'s next presses show';
          _dropPng(x);
        }
      }
    }
  }

  Future<void> _switch(SwitchRow r) async {
    touch();
    final before = ctl.design.toJson();
    final shot = await shotOfNow();
    await go(PadButton.south, meant: true);
    if (p.has('revisit') && _h('sw') % 2 == 0) {
      await go(PadButton.south, meant: true, note: 'and back');
      if (jsonEncode(ctl.design.toJson()) != jsonEncode(before)) {
        await flag(steps.last, 'switching back is not the same', [
          shot,
          await shotOfNow(),
        ]);
      }
    }
  }

  Future<void> _action(ActionRow r) async {
    final l = r.label;
    final text =
        r.key == const Key('ownWord') ||
        r.key == const Key('backName') ||
        r.key == const Key('number');
    final ok = text
        ? p.has('words')
        : l.startsWith('Reset') || l == 'As measured'
        ? p.has('reset')
        : l == 'Take the jacket off'
        ? p.has('jacketoff')
        : l == '+ Add a necklace'
        ? true
        : l == 'Take this one off'
        ? ctl.design.necklaces.length > 1
        : l == 'Open the jacket' ||
              l == 'Use these on the whole outfit' ||
              l == 'Reset colours'
        ? _h('act') % 2 == 0
        : l == 'Randomise everything'
        ? p.has('random')
        : false;
    if (!ok || !r.enabled) return;
    touch();
    if (!text) {
      await go(PadButton.south, meant: true, settle: true);
      return;
    }
    // The on-screen keyboard: rub out, two letters, Start is done.
    await go(PadButton.south, settle: true);
    if (padScopes.isEmpty) return;
    for (var i = 0; i < 3; i++) {
      await go(PadButton.west);
    }
    await go(PadButton.up);
    await go(PadButton.south);
    await go(PadButton.right);
    await go(PadButton.south);
    await go(PadButton.start, meant: true, settle: true);
  }

  // ------------------------------------------------------------ menu

  String? focusedText() {
    final c = FocusManager.instance.primaryFocus?.context;
    if (c == null) return null;
    String? found;
    void look(Element e) {
      if (found != null) return;
      if (e.widget is Text) found = (e.widget as Text).data;
      e.visitChildren(look);
    }

    (c as Element).visitChildren(look);
    return found;
  }

  /// Start, down to the entry that starts with [label], A.
  Future<void> menu(String label, {bool meant = false}) async {
    await closeLayers();
    await go(PadButton.start, settle: true);
    for (
      var i = 0;
      i < 20 && !(focusedText()?.startsWith(label) ?? false);
      i++
    ) {
      await go(PadButton.down);
    }
    expect(focusedText(), startsWith(label));
    await go(PadButton.south, settle: true, meant: meant, note: 'menu: $label');
  }

  /// X on the page (shuffle it), then undo and redo from the menu: each
  /// must give back exactly what was.
  Future<void> shuffleUndoRedo() async {
    await closeLayers();
    final before = ctl.design.toJson();
    // (The design alone, as [_same] renders it: a mood is not part of
    // it.)
    final beforeShot = await renderViews(
      t,
      ctl.design,
      frame: ctl.design.toSpec(),
    );
    await go(PadButton.west, meant: true, note: 'shuffle this page');
    final shuffled = ctl.design.toJson();
    if (jsonEncode(shuffled) == jsonEncode(before)) return;
    final shuffledShot = await renderViews(
      t,
      ctl.design,
      frame: ctl.design.toSpec(),
    );
    await menu('Undo', meant: true);
    await _same(before, beforeShot, 'undo after a shuffle');
    await menu('Redo', meant: true);
    await _same(shuffled, shuffledShot, 'redo of the shuffle');
  }

  Future<void> _same(
    Map<String, Object?> want,
    Views wantShot,
    String what,
  ) async {
    final got = ctl.design.toJson();
    final shot = await renderViews(t, ctl.design, frame: ctl.design.toSpec());
    final ref = wantShot.frameKey == shot.frameKey
        ? wantShot
        : await renderViews(
            t,
            CharacterDesign.fromJson(want),
            frame: ctl.design.toSpec(),
          );
    final px = [
      for (var v = 0; v < Views.names.length; v++)
        changedPixels(ref.px[v], shot.px[v]),
    ];
    if (jsonEncode(got) != jsonEncode(want) || px.any((n) => n > 0)) {
      await flag(
        steps.last,
        '$what does not give back the same character: '
        '${jsonDiff(want, got)} px=$px',
        [ref, shot],
      );
    } else {
      steps.last.note = '${steps.last.note ?? ''} ($what: same)'.trim();
    }
  }

  /// Saves from the menu, then loads it back (from the Asset Locker or
  /// Start's My characters): the same character, to the pixel.
  Future<void> saveAndLoad() async {
    final want = ctl.design.toJson();
    final wantShot = await renderViews(
      t,
      ctl.design,
      frame: ctl.design.toSpec(),
    );
    await menu('Save');
    final locker = Shell.of(home.context).locker;
    var inLocker = false;
    for (var i = 0; i < 150 && !inLocker; i++) {
      await idle(1);
      final list = await t.runAsync(() => locker.list(type: AssetType.preset));
      inLocker = list?.any((a) => a.name == p.name) ?? false;
    }
    expect(inLocker, isTrue, reason: '${p.name} saved in the Locker');
    // Something else in its place, then back.
    ctl.load(CharacterDesign.random(p.seed + 99));
    await t.pump();
    if (p.has('mychars')) {
      await toPage('presets', 'Origins');
      final rows = nav.rows();
      final at = rows.indexWhere((r) => r.label == 'My characters');
      while (nav.cursorIn(nav.rows()) > at) {
        await go(PadButton.up);
      }
      while (nav.cursorIn(nav.rows()) < at) {
        await go(PadButton.down);
      }
      final r = nav.current! as ChoiceRow;
      final k = r.choices.indexWhere((c) => c.label == p.name);
      touch();
      await _pick(rowKey(r), k, p.name, note: 'load from My characters');
    } else {
      await menu('Load from');
      for (var i = 0; i < 150 && focusedText() != p.name; i++) {
        await idle(1);
      }
      // (The load finishes later, off this press: checked below.)
      await go(PadButton.south, settle: true, note: 'load');
      for (
        var i = 0;
        i < 100 && find.byType(LockerPickDialog).evaluate().isNotEmpty;
        i++
      ) {
        await idle(1);
      }
      await idle();
    }
    await _same(want, wantShot, 'saving and loading back');
  }

  // ------------------------------------------------------------ the plan

  /// The whole character, as the persona makes it.
  Future<void> build() async {
    await prime();
    for (final (cat, sub) in planPages(p)) {
      if (fast && !fastPages.contains('$cat/$sub')) continue;
      await toPage(cat, sub);
      await walkPage();
      if (cat == 'presets' && p.has('random')) {
        // Randomise everything, then the edits go on from there.
        await menu('Randomise', meant: true);
      }
      if (p.has('undo') && _h('undo') % 4 == 0 && home.canShuffle) {
        await shuffleUndoRedo();
      }
      if (p.has('twice') && cat == 'clothes' && sub == 'Socks') {
        // The clothes again, with another top and bottoms on.
        _visit += 1000;
        for (final s in ['Top', 'Jacket', 'Bottoms', 'Shoes', 'Socks']) {
          await toPage('clothes', s);
          await walkPage();
        }
      }
    }
    await closeLayers();
    ctl.rename(p.name);
    await t.pump();
    await saveAndLoad();
  }
}

/// Writes the designs before and after each BROKEN press (DESIGNS=1).
final debugDesigns = Platform.environment['DESIGNS'] == '1';

/// Prints every press as it is made (VERBOSE=1).
final verbose = Platform.environment['VERBOSE'] == '1';

/// The pages the fast test builds on.
const fastPages = {
  'presets/Origins',
  'body/Type',
  'face/Eyes',
  'face/Mouth',
  'hair/Style',
  'clothes/Top',
  'clothes/Jacket',
  'clothes/Bottoms',
  'clothes/Shoes',
  'clothes/Socks',
  'extras/Hats',
  'jewels/Ears',
  'prints/Chest',
};

/// Presses that look broken but are not, and why (null: broken).
String? justify(Step s) {
  final quiet = s.broken == 'no visible change';
  if (s.where.contains('Face › Mood')) {
    if (s.where.contains('Talk') || s.where.contains('Blink')) {
      return 'Talk and Blink animate the face over time: a still picture '
          'cannot show them';
    }
    if (s.kind == 'noop') {
      return 'a mood is only shown, not saved: picking the one the grid '
          'already shows changes nothing more';
    }
  }
  if (quiet && s.where.contains('[mixer')) {
    final hex = RegExp('#([0-9A-F]{6})').allMatches(s.diff).toList();
    if (hex.length == 2) {
      final a = int.parse(hex[0].group(1)!, radix: 16);
      final b = int.parse(hex[1].group(1)!, radix: 16);
      var most = 0;
      for (final sh in [16, 8, 0]) {
        most = math.max(most, ((a >> sh & 255) - (b >> sh & 255)).abs());
      }
      if (most < 8) {
        return 'one press of the mixer, finer than the PS1 look\'s 15-bit '
            'colour';
      }
    }
  }
  if (s.covered != null) return s.covered;
  if (quiet &&
      s.kind == 'preview' &&
      s.where.contains('[grid') &&
      RegExp(r'-> null(;|$)').hasMatch(s.diff) &&
      !s.diff.contains('; ')) {
    return 'the grid cursor on "its own colour", which is the colour on '
        'show already';
  }
  if (s.where.contains('› Piercing') &&
      (s.broken ?? '').startsWith('going back to "None"')) {
    return 'a piercing is a style of its own, drawn on one set plain '
        'style: "None" gives that one back, not the style worn before it '
        '(the face keeps one style id for both)';
  }
  if (quiet &&
      s.input == 'A' &&
      s.kind == 'preview' &&
      !s.where.contains('[')) {
    return 'opening the grid shows the cell under the cursor, which looks '
        'the same as what is worn (${s.diff})';
  }
  if (quiet && s.diff.contains('-> "own"')) {
    return '"Paint your own" is blank until it is painted';
  }
  return null;
}

/// The face parts drawn over others ([coveredOnFace] takes them off).
const _overFace = [
  'lips',
  'lipColor',
  'mouthStyle',
  'mouthJewel',
  'mouthY',
  'mouthSize',
  'beard',
  'marks',
  'blushStyle',
  'under',
  'noseY',
];

/// Why a face change from [a] to [b] shows nothing: its face picture is
/// the same because other parts of this face are drawn over it, while
/// on the same face without those parts it does change. Null if the
/// change is not on the face, its picture did change, or it shows on
/// no face at all (then it is broken).
String? coveredOnFace(Map<String, Object?> a, Map<String, Object?> b) {
  final fa = (a['face'] as Map?) ?? const {},
      fb = (b['face'] as Map?) ?? const {};
  // (The face, and the colours only the face page uses.)
  Map<String, Object?> rest(Map<String, Object?> d) => {
    ...d,
    'face': null,
    'colors': {
      for (final e in ((d['colors'] as Map?) ?? const {}).entries)
        if (e.key != ColorChannel.blush) e.key: e.value,
    },
  };
  if (jsonEncode(rest(a)) != jsonEncode(rest(b))) return null;
  Uint32List page(Map<String, Object?> d, Map f) {
    final m = FacetModel.build(
      CharacterDesign.fromJson({...d, 'face': f}).toSpec(),
    );
    return m.faces.values.first;
  }

  int changed(Uint32List x, Uint32List y) {
    var n = 0;
    for (var i = 0; i < x.length; i++) {
      if (x[i] != y[i]) n++;
    }
    return n;
  }

  // (All of it, or all but a few texels, under other parts.)
  final here = changed(page(a, fa), page(b, fb));
  if (here > 8) return null;
  final keys = {
    for (final k in {...fa.keys, ...fb.keys})
      if (jsonEncode(fa[k]) != jsonEncode(fb[k])) k,
  };
  final over = [
    for (final k in _overFace)
      if (!keys.contains(k) && fa.containsKey(k)) k,
  ];
  if (over.isEmpty) return null;
  Map plain(Map f) => {
    for (final e in f.entries)
      if (!over.contains(e.key)) e.key: e.value,
  };
  final plainly = changed(page(a, plain(fa)), page(b, plain(fb)));
  if (plainly < math.max(12, here * 3)) return null;
  return 'drawn under this face\'s ${over.join(', ')} ($here texels show; '
      '$plainly on the same face without them)';
}
