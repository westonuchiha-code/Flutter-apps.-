import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';

import '../graphics_safety.dart';

/// Builds a weapon's model (its mesh and page) from its design's JSON:
/// run in the background.
WeaponModel buildWeaponJob(Map<String, Object?> json) =>
    buildWeaponModel(WeaponDesign.fromJson(json)!)!;

/// Builds weapon models in the background ([inline] in tests: on this
/// thread), keeping the last few by what they show (not their names).
class WeaponFactory {
  WeaponFactory({this.inline = false, this.keep = 24});
  final bool inline;
  final int keep;
  final _recent = <String, Future<WeaponModel>>{};

  Future<WeaponModel> build(WeaponDesign d) {
    final json = d.copyWith(name: '').toJson();
    final key = jsonEncode(json);
    final have = _recent.remove(key);
    if (have != null) return _recent[key] = have;
    final f = inline
        ? Future.sync(() => buildWeaponJob(json))
        : runInBackground(buildWeaponJob, json);
    _recent[key] = f;
    f.catchError((Object _) {
      _recent.remove(key);
      return Future<WeaponModel>.error('');
    }).ignore();
    while (_recent.length > keep) {
      _recent.remove(_recent.keys.first);
    }
    return f;
  }
}

/// A weapon shown on its own: a sword stands on its pommel, a shield
/// shows its face; it sits on the floor at the turntable's middle, which
/// turns it ([turn]).
class WeaponDisplay {
  WeaponDisplay(this.weapon) {
    final sword = weapon.model.type.carry == WeaponCarry.rightHand;
    final n = weapon.node;
    n.rotation = sword
        ? Quaternion.axisAngle(Vector3(1, 0, 0), -math.pi / 2)
        : Quaternion.identity();
    final b = weapon.model.mesh.bounds;
    // (A sword turned blade up: its length (z) is its height.)
    final (x0, y0, z0, x1, y1, z1) = sword
        ? (b[0], b[2], -b[4], b[3], b[5], -b[1])
        : (b[0], b[1], b[2], b[3], b[4], b[5]);
    height = y1 - y0;
    width = math.max(x1 - x0, z1 - z0);
    n.position = Vector3(-(x0 + x1) / 2, lift - y0, -(z0 + z1) / 2);
    root.children.add(n);
  }
  final Weapon weapon;
  final root = Node(name: 'weapon stand');
  late final double height, width;

  /// How high it floats over the floor.
  static const lift = 0.08;

  /// The middle of the weapon, and how much to show round it.
  Vector3 get centre => Vector3(0, lift + height / 2, 0);
  double get span => math.max(height, width * 1.3) * 1.15;

  set turn(double a) =>
      root.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), a);

  /// A camera showing it whole from [yaw], over a picture [aspect] wide.
  Camera camera({double yaw = 0.9, double fov = 26, double aspect = 1}) {
    final k = math.tan(fov / 2 * math.pi / 180);
    final dist = span / 2 / k * math.max(1.0, 1 / aspect);
    final cam = Camera(yaw: yaw, pitch: -0.12, fov: fov, near: 0.02);
    cam.position = centre - cam.forward * dist;
    return cam;
  }

  void dispose() => weapon.dispose();
}

/// The yaw that shows a weapon's flat side (a shield's face, a blade's).
const weaponFaceYaw = math.pi / 2 - 0.6;

/// Pictures of weapons, rendered from models built in the background and
/// kept (the newest [keep]) by what they show.
class WeaponThumbs {
  WeaponThumbs(this.factory, {this._enabled = true, this.keep = 120});
  final WeaponFactory factory;

  /// False: nothing is rendered (widget tests, or CREATOR_THUMBS=0).
  bool get enabled => _enabled && GraphicsSafety.thumbsEnabled;
  final bool _enabled;
  final int keep;

  /// Side of a picture in pixels.
  static const size = 160;

  final _done = <String, ui.Image>{};
  final _waiting = <String, Completer<ui.Image>>{};
  final _order = <(String, WeaponDesign, FacetLook)>[];
  bool _running = false;
  final _renderer = Renderer();

  static String keyOf(WeaponDesign d, FacetLook look) =>
      '${look.name}|${jsonEncode(d.copyWith(name: '').toJson())}';

  ui.Image? peek(String key) {
    final i = _done.remove(key);
    if (i != null) _done[key] = i;
    return i;
  }

  /// The picture of [d], when it is ready.
  Future<ui.Image>? request(WeaponDesign d, FacetLook look) {
    if (!enabled) return null;
    final key = keyOf(d, look);
    final have = peek(key);
    if (have != null) return Future.value(have);
    final w = _waiting[key];
    if (w != null) return w.future;
    final c = _waiting[key] = Completer<ui.Image>();
    _order.add((key, d, look));
    _pump();
    return c.future;
  }

  Future<void> _pump() async {
    if (_running) return;
    _running = true;
    try {
      while (_order.isNotEmpty) {
        final (key, d, look) = _order.removeAt(0);
        final done = _waiting.remove(key)!;
        try {
          final img = await _render(d, look);
          _done[key] = img;
          while (_done.length > keep) {
            // (Not disposed: a picture may still be on screen.)
            _done.remove(_done.keys.first);
          }
          done.complete(img);
        } catch (e) {
          done.future.ignore();
          done.completeError(e);
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<ui.Image> _render(WeaponDesign d, FacetLook look) async {
    final model = await factory.build(d);
    await GraphicsSafety.beforeThumb();
    return GraphicsSafety.gpuWork(() async {
      final show = WeaponDisplay(await instantiateWeapon(model));
      try {
        final scene = Scene(sky: 0x00000000, fogNear: 50, fogFar: 90)
          ..root.add(show.root);
        final rec = ui.PictureRecorder();
        _renderer.paint(
          ui.Canvas(rec),
          const ui.Size(size + 0.0, size + 0.0),
          scene,
          show.camera(yaw: weaponFaceYaw + 0.35),
          look.render.copyWith(
            fog: false,
            lowRes: GraphicsSafety.thumbLowRes(look, 120),
          ),
        );
        _renderer.clearCache();
        return await rec.endRecording().toImage(size, size);
      } finally {
        show.dispose();
      }
    });
  }
}

/// A picture of the weapon [design]; the last picture stays up while a
/// new one is made.
class WeaponThumb extends StatefulWidget {
  const WeaponThumb({
    super.key,
    required this.thumbs,
    required this.design,
    required this.look,
  });
  final WeaponThumbs thumbs;
  final WeaponDesign design;
  final FacetLook look;

  @override
  State<WeaponThumb> createState() => _WeaponThumbState();
}

class _WeaponThumbState extends State<WeaponThumb> {
  ui.Image? _image;
  String? _key;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(WeaponThumb old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _ask() {
    final key = WeaponThumbs.keyOf(widget.design, widget.look);
    if (key == _key) return;
    _key = key;
    final have = widget.thumbs.peek(key);
    if (have != null) {
      _image = have;
      return;
    }
    widget.thumbs.request(widget.design, widget.look)?.then((img) {
      if (mounted && _key == key) setState(() => _image = img);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) {
      return Center(
        child: Icon(
          widget.design.carry == WeaponCarry.leftForearm
              ? Icons.shield_outlined
              : Icons.colorize,
          size: 26,
          color: Colors.white.withValues(alpha: 0.12),
        ),
      );
    }
    return RawImage(image: img, fit: BoxFit.contain);
  }
}
