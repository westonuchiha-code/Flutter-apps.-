import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';

import 'graphics_safety.dart';
import 'weapons/weapon_render.dart';

/// A model to build off the UI thread: the design (as JSON, so it can be
/// sent) and the look's index.
typedef ModelJob = (Map<String, Object?>, int);

/// Builds a model (meshes and painted pages): the slow part, run in the
/// background.
/// (A character with a sword is built with its right hand a fist.)
FacetModel buildModelJob(ModelJob job) {
  final d = CharacterDesign.fromJson(job.$1);
  return FacetModel.holding(
    d.toSpec(),
    FacetLook.values[job.$2],
    right: d.rightHand != null,
  );
}

/// A character's .glb (its model built and exported), run in the
/// background.
Uint8List facetGlbJob(ModelJob job) => exportFacetGlb(buildModelJob(job));

/// Builds models in the background ([inline] in tests: on this thread),
/// keeping the last few: an option's thumbnail and its preview on the big
/// model share one build.
class ModelFactory {
  ModelFactory({this.inline = false, this.keep = 10});
  final bool inline;
  final int keep;
  final _recent = <String, Future<FacetModel>>{};

  Future<FacetModel> build(CharacterDesign d, FacetLook look) {
    final json = d.toJson();
    final key = '${look.name}|${jsonEncode(json)}';
    final have = _recent.remove(key);
    if (have != null) return _recent[key] = have;
    final job = (json, look.index);
    final f = inline
        ? Future.sync(() => buildModelJob(job))
        : runInBackground(buildModelJob, job);
    _recent[key] = f;
    f.catchError((Object _) {
      _recent.remove(key);
      return Future<FacetModel>.error('');
    }).ignore();
    while (_recent.length > keep) {
      _recent.remove(_recent.keys.first);
    }
    return f;
  }
}

/// How a picture of a character is framed.
enum Framing {
  full,
  head,
  face,
  eyes,
  torso,
  legs,
  feet,
  back,
  neck,
  ears,
  wrist,
  hands,
  backTorso,

  /// Face on to the chest (painting a chest print).
  chest,
}

/// How [f] frames [s]: the height looked at, the height of the view
/// there, the camera's pitch and its turn round the character (0: from
/// the front; a little turned for a 3/4 view).
({double y, double span, double pitch, double yaw}) shotOf(
  FacetSpec s,
  Framing f,
) {
  final h = s.height, head = s.head.height;
  final chin = h - head;
  final eyes = chin + head * s.head.eyeY;
  // (Arms hang at the sides: from the side a wrist is mid-picture.)
  final wrist = s.shoulderY - (s.upperArm + s.foreArm) * 0.96;
  final (y, span, pitch, yaw) = switch (f) {
    Framing.full => (h * 0.5, h * 1.14, -0.06, 0.38),
    Framing.back => (h * 0.5, h * 1.14, -0.06, math.pi + 0.38),
    Framing.head => (h - head * 0.55, head * 2.0, -0.08, 0.5),
    Framing.face => (chin + head * 0.48, head * 1.35, -0.03, 0.28),
    Framing.eyes => (eyes, head * 0.85, -0.02, 0.22),
    Framing.torso => (
      (s.neckY + s.hipsY) / 2,
      (s.neckY - s.hipsY) * 2.0,
      -0.05,
      0.42,
    ),
    Framing.legs => (s.legTopY * 0.5, s.legTopY * 1.25, -0.1, 0.42),
    Framing.feet => (0.12, 0.62, -0.42, 0.65),
    // (Chin to stomach: a choker and a long chain both show.)
    Framing.neck => (
      s.neckY - (s.neckY - s.hipsY) * 0.3,
      (s.neckY - s.hipsY) * 1.12,
      -0.04,
      0.3,
    ),
    Framing.backTorso => (
      (s.neckY + s.hipsY) / 2,
      (s.neckY - s.hipsY) * 2.0,
      -0.05,
      math.pi + 0.3,
    ),
    Framing.chest => (
      s.chestY - (s.neckY - s.hipsY) * 0.12,
      (s.neckY - s.hipsY) * 1.5,
      -0.03,
      0.12,
    ),
    Framing.ears => (chin + head * 0.42, head * 1.2, -0.03, 1.15),
    Framing.wrist => (wrist, head * 1.5, -0.12, 1.5),
    Framing.hands => (wrist - s.handLen * 0.6, head * 1.15, -0.16, 1.5),
  };
  return (y: y, span: span, pitch: pitch, yaw: yaw);
}

/// A camera framing [f] of [s].
Camera frameCamera(FacetSpec s, Framing f, {double fov = 26}) {
  final shot = shotOf(s, f);
  final dist = shot.span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: shot.yaw, pitch: shot.pitch, fov: fov);
  cam.position = Vector3(0, shot.y, 0) - cam.forward * dist;
  return cam;
}

/// Lowers the arms from the bind pose (as the sheets do).
void relaxArms(FacetCharacter c, [double degrees = 24]) {
  c.joints['upperArmL']!.rotation = Quaternion.axisAngle(
    Vector3(0, 0, 1),
    degrees * math.pi / 180,
  );
  c.joints['upperArmR']!.rotation = Quaternion.axisAngle(
    Vector3(0, 0, 1),
    -degrees * math.pi / 180,
  );
}

/// Pictures of options on the character being made, rendered from models
/// built in the background and kept (the newest [keep]) by what they show.
class ThumbCache {
  ThumbCache(this.factory, {this._enabled = true, this.keep = 360});
  final ModelFactory factory;

  /// False: nothing is rendered (widget tests, or CREATOR_THUMBS=0).
  bool get enabled => _enabled && GraphicsSafety.thumbsEnabled;
  final bool _enabled;
  final int keep;

  /// Side of a picture in pixels.
  static const size = 176;

  final _done = <String, ui.Image>{};
  final _waiting = <String, _Job>{};
  final _order = <String>[];
  int _running = 0;
  // One at a time: fewer texture uploads in flight. The owner's NVIDIA
  // driver (RTX 5070, D3D11 via ANGLE) crashed on a worker thread while
  // pictures and the preview were being built together.
  static const _parallel = 1;
  final _renderer = Renderer();

  static String keyOf(CharacterDesign d, Framing f, FacetLook look) =>
      '${f.name}|${look.name}|${jsonEncode(d.toJson())}';

  ui.Image? peek(String key) {
    final i = _done.remove(key);
    if (i != null) _done[key] = i;
    return i;
  }

  /// The picture of [d] framed as [f], when it is ready.
  Future<ui.Image>? request(CharacterDesign d, Framing f, FacetLook look) {
    if (!enabled) return null;
    final key = keyOf(d, f, look);
    final have = peek(key);
    if (have != null) return Future.value(have);
    final w = _waiting[key];
    if (w != null) {
      return w.done.future;
    }
    final job = _Job(d, f, look);
    _waiting[key] = job;
    _order.add(key);
    _pump();
    return job.done.future;
  }

  /// Drops a request nobody waits for any more (not started yet).
  void cancel(String key) {
    final w = _waiting[key];
    if (w == null || w.started) return;
    _waiting.remove(key);
    _order.remove(key);
    w.done.completeError(StateError('cancelled'));
    unawaited(w.done.future.catchError((Object _) => _blank));
  }

  static final ui.Image _blank = _makeBlank();
  static ui.Image _makeBlank() {
    final r = ui.PictureRecorder();
    ui.Canvas(r);
    return r.endRecording().toImageSync(1, 1);
  }

  void _pump() {
    while (_running < _parallel && _order.isNotEmpty) {
      final key = _order.removeAt(0);
      final job = _waiting[key];
      if (job == null || job.started) continue;
      job.started = true;
      _running++;
      _render(job)
          .then(
            (img) {
              _done[key] = img;
              while (_done.length > keep) {
                // (Not disposed: a picture may still be on screen.)
                _done.remove(_done.keys.first);
              }
              job.done.complete(img);
            },
            onError: (Object e) {
              job.done.completeError(e);
              unawaited(job.done.future.catchError((Object _) => _blank));
            },
          )
          .whenComplete(() {
            _waiting.remove(key);
            _running--;
            _pump();
          });
    }
  }

  Future<ui.Image> _render(_Job j) async {
    final model = await factory.build(j.design, j.look);
    // (The preview comes first; pictures wait their turn.)
    await GraphicsSafety.beforeThumb();
    return GraphicsSafety.gpuWork(() => _draw(j, model));
  }

  Future<ui.Image> _draw(_Job j, FacetModel model) async {
    final c = await instantiateFacet(model);
    try {
      relaxArms(c);
      final scene = Scene(sky: 0x00000000, fogNear: 50, fogFar: 90)
        ..root.add(c.root);
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      _renderer.paint(
        canvas,
        const ui.Size(size + 0.0, size + 0.0),
        scene,
        frameCamera(model.spec, j.framing),
        j.look.render.copyWith(
          fog: false,
          lowRes: GraphicsSafety.thumbLowRes(j.look, 120),
        ),
      );
      _renderer.clearCache();
      final picture = rec.endRecording();
      try {
        return await picture.toImage(size, size);
      } finally {
        ImageReleaser.instance.releaseLater(picture.dispose);
      }
    } finally {
      c.dispose();
    }
  }
}

class _Job {
  _Job(this.design, this.framing, this.look);
  final CharacterDesign design;
  final Framing framing;
  final FacetLook look;
  final done = Completer<ui.Image>();
  bool started = false;
}

/// The services the creator's widgets share.
class Studio extends InheritedWidget {
  const Studio({
    super.key,
    required this.factory,
    required this.thumbs,
    required super.child,
  });
  final ModelFactory factory;
  final ThumbCache thumbs;

  static Studio of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Studio>()!;

  /// What builds weapons (the character's, the Weapon Creator's): one
  /// per model factory, on this thread when it is.
  WeaponFactory get weapons =>
      _weapons[factory] ??= WeaponFactory(inline: factory.inline);
  static final _weapons = Expando<WeaponFactory>('weapons');

  @override
  bool updateShouldNotify(Studio old) =>
      old.factory != factory || old.thumbs != thumbs;
}

/// A picture of [design] framed as [framing]; the last picture stays up
/// while a new one is made.
class CharThumb extends StatefulWidget {
  const CharThumb({
    super.key,
    required this.design,
    required this.framing,
    required this.look,
  });
  final CharacterDesign design;
  final Framing framing;
  final FacetLook look;

  @override
  State<CharThumb> createState() => _ThumbState();
}

class _ThumbState extends State<CharThumb> {
  ui.Image? _image;
  String? _key;
  ThumbCache? _cache;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask();
  }

  @override
  void didUpdateWidget(CharThumb old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _ask() {
    final cache = _cache = Studio.of(context).thumbs;
    final key = ThumbCache.keyOf(widget.design, widget.framing, widget.look);
    if (key == _key) return;
    if (_key != null) cache.cancel(_key!);
    _key = key;
    final have = cache.peek(key);
    if (have != null) {
      _image = have;
      return;
    }
    cache.request(widget.design, widget.framing, widget.look)?.then((img) {
      if (mounted && _key == key) setState(() => _image = img);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    if (_key != null) _cache?.cancel(_key!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) {
      return Center(
        child: Icon(
          Icons.person_outline,
          size: 26,
          color: Colors.white.withValues(alpha: 0.12),
        ),
      );
    }
    return RawImage(image: img, fit: BoxFit.contain);
  }
}
