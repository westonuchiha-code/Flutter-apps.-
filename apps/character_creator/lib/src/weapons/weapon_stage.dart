import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../backdrops/backdrop.dart';
import '../frame_cap.dart';
import '../graphics_safety.dart';
import '../pad_core.dart';
import '../settle.dart';
import '../stage.dart' show CharacterStageState, StageBackdrop;
import '../theme.dart';
import 'weapon_controller.dart';
import 'weapon_render.dart';

/// The weapon preview's camera: it orbits the weapon's middle and glides
/// to a shot ([shots]), while drag, pinch, scroll and the controller move
/// it freely.
class WeaponCam extends OrbitCam {
  double yaw = 0.9, pitch = -0.15, dist = 2;
  final at = Vector3(0, 0.4, 0);
  double _gYaw = 0.9, _gPitch = -0.15, _gDist = 2;
  final _gAt = Vector3(0, 0.4, 0);
  double _span = 0.8;
  bool _fitted = false;

  static const fov = 28.0;
  static double get _k => math.tan(fov / 2 * math.pi / 180);

  /// The shots, by name: their turn, tilt and how close.
  static const shots = <String, (double, double, double)>{
    'full': (0.9, -0.15, 1),
    'face': (weaponFaceYaw, -0.05, 0.9),
    'edge': (weaponFaceYaw + math.pi / 2, -0.1, 0.9),
    'high': (0.6, -0.75, 1.05),
  };
  String shot = 'full';

  /// How far under the weapon's middle the camera looks (of its span).
  static const lookBelow = 0.1;

  /// Frames [d] (the weapon on show).
  void fit(WeaponDisplay d) {
    _span = d.span;
    // (A little under its middle: the weapon sits higher, clear of the
    // name plate.)
    _gAt.setFrom(d.centre - Vector3(0, d.span * lookBelow, 0));
    if (!_fitted) {
      _fitted = true;
      go(shot);
      yaw = _gYaw;
      pitch = _gPitch;
      dist = _gDist;
      at.setFrom(_gAt);
    } else {
      go(shot);
    }
  }

  /// Glides to the shot called [name].
  void go(String name) {
    shot = name;
    final (y, p, k) = shots[name] ?? shots['full']!;
    _gDist = _span * 1.2 * k / 2 / _k;
    _gPitch = p;
    var target = y;
    while (target - _gYaw > math.pi) {
      target -= 2 * math.pi;
    }
    while (target - _gYaw < -math.pi) {
      target += 2 * math.pi;
    }
    _gYaw = target;
  }

  @override
  void reset() => go(shot);

  @override
  void nudge(double yaw, double pitch) {
    _gYaw += yaw;
    _gPitch = (_gPitch + pitch).clamp(-1.4, 1.4);
  }

  @override
  void drag(double dx, double dy) {
    _gYaw -= dx * 0.01;
    _gPitch = (_gPitch - dy * 0.006).clamp(-1.4, 1.4);
    yaw = _gYaw;
    pitch = _gPitch;
  }

  @override
  void zoom(double factor) {
    _gDist = (_gDist / factor).clamp(_span * 0.15 / _k, _span * 1.8 / _k);
  }

  void update(double dt) {
    _gYaw += spin * dt;
    _gPitch = (_gPitch + tilt * dt).clamp(-1.4, 1.4);
    if (zoomRate != 0) zoom(math.exp(zoomRate * dt));
    final a = 1 - math.exp(-dt * 6);
    yaw += (_gYaw - yaw) * a;
    pitch += (_gPitch - pitch) * a;
    dist += (_gDist - dist) * a;
    at.setFrom(at + (_gAt - at) * a);
  }

  /// Width over height of the view (a narrow one moves back to fit).
  double aspect = 1.4;

  Camera get camera {
    final c = Camera(yaw: yaw, pitch: pitch, fov: fov, near: 0.02);
    c.position = at - c.forward * dist * math.max(1.0, 0.9 / aspect);
    return c;
  }
}

/// The live preview of a weapon turning slowly on the turntable, in the
/// PS1 or clean [look], over a [backdrop].
class WeaponStage extends StatefulWidget {
  const WeaponStage({
    super.key,
    required this.controller,
    required this.factory,
    required this.cam,
    this.look = FacetLook.ps1,
    this.backdrop = Backdrop.dark,
  });
  final WeaponController controller;
  final WeaponFactory factory;
  final WeaponCam cam;
  final FacetLook look;
  final Backdrop backdrop;

  @override
  State<WeaponStage> createState() => WeaponStageState();
}

class WeaponStageState extends State<WeaponStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  final _renderer = Renderer();
  final _scene = Scene(sky: 0x00000000, fogNear: 60, fogFar: 90);
  late final Node _floor;
  List<Node> _rings = const [];
  WeaponDisplay? _show;
  WeaponDesign? _built;
  FacetLook? _builtLook;
  bool _building = false;
  double _time = 0;
  Duration _last = Duration.zero;
  final _settle = Settle();

  /// The design the weapon on show was built from.
  WeaponDesign? get built => _built;

  /// The weapon on show (null until the first is built).
  WeaponDisplay? get shown => _show;

  /// True while a new weapon is on its way.
  bool get busy => _building || _settle.pending;

  /// How fast the turntable turns (radians a second).
  static const spinRate = 0.45;

  @override
  void initState() {
    super.initState();
    _floor = _makeFloor();
    _scene.root.add(_floor);
    widget.controller.addListener(_changed);
    _ticker = createTicker(_tick)..start();
    _rebuild();
  }

  Node _makeFloor() {
    final top = Node(
      name: 'podium',
      mesh: cylinderMesh(0.42, 0.04, segments: 24),
      material: Surface(color: 0xFF4A2A60, lit: false, fogged: false),
      position: Vector3(0, -0.04, 0),
    )..layer = -1;
    final rim = Node(
      name: 'rim',
      mesh: cylinderMesh(0.48, 0.025, segments: 24),
      material: Surface(color: 0xFFFFC23C, lit: false, fogged: false),
      position: Vector3(0, -0.06, 0),
    )..layer = -2;
    _rings = [
      for (final (r, c) in [
        (0.65, 0xFFFF6A3C),
        (0.9, 0xFFC8406A),
        (1.2, 0xFF6A3090),
      ])
        Node(
          name: 'ring',
          mesh: _ringMesh(r, r + 0.03),
          material: Surface(color: c, lit: false, fogged: false),
          position: Vector3(0, -0.05, 0),
        )..layer = -3,
    ];
    return Node(name: 'turntable', children: [..._rings, rim, top]);
  }

  static Mesh _ringMesh(double r0, double r1, {int segments = 48}) {
    final b = MeshBuilder();
    for (var i = 0; i <= segments; i++) {
      final t = i / segments * 2 * math.pi;
      final x = math.cos(t), z = math.sin(t);
      b.vertex(x * r0, 0, z * r0, 0, 1, 0, i / segments, 0);
      b.vertex(x * r1, 0, z * r1, 0, 1, 0, i / segments, 1);
    }
    for (var i = 0; i < segments; i++) {
      final a = i * 2;
      b.triangle(a, a + 2, a + 1);
      b.triangle(a + 1, a + 2, a + 3);
    }
    return b.build();
  }

  @override
  void didUpdateWidget(WeaponStage oldWidget) {
    final old = oldWidget;
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    if (old.look != widget.look) _renderer.clearCache();
    _changed();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _ticker.dispose();
    _repaint.dispose();
    _show?.dispose();
    super.dispose();
  }

  bool get _stale =>
      widget.controller.shown != _built || widget.look != _builtLook;

  void _changed() {
    if (!_stale) return;
    _settle.quiet = CharacterStageState.settle;
    if (_show == null || _settle.quiet <= Duration.zero) {
      _rebuild();
    } else {
      _settle.poke();
    }
  }

  /// Builds what is waiting for quiet now (tests).
  void flushRebuild() {
    _settle.clear();
    _rebuild();
  }

  Future<void> _rebuild() async {
    if (_building) return;
    _building = true;
    GraphicsSafety.stageBusy(true);
    try {
      while (mounted && _stale && !_settle.pending) {
        final d = widget.controller.shown, look = widget.look;
        // (A look change only changes how it is drawn.)
        if (_show != null && d == _built) {
          _builtLook = look;
          continue;
        }
        final model = await widget.factory.build(d);
        if (!mounted) return;
        if (widget.controller.shown != d && _show != null) {
          _built = d;
          continue;
        }
        final w = await GraphicsSafety.gpuWork(() => instantiateWeapon(model));
        if (!mounted) {
          w.dispose();
          return;
        }
        _swap(WeaponDisplay(w));
        _built = d;
        _builtLook = look;
        if (mounted && _stale) {
          await SchedulerBinding.instance.endOfFrame;
          if (GraphicsSafety.gentle) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
      }
    } catch (e, st) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
    } finally {
      _building = false;
      GraphicsSafety.stageBusy(false);
    }
  }

  void _swap(WeaponDisplay s) {
    final old = _show;
    _scene.root.add(s.root);
    _show = s;
    s.turn = _time * spinRate;
    if (old != null) {
      _scene.root.children.remove(old.root);
      // (Its page may be in a frame still being drawn: dispose() lets go
      // late, through releaseImage.)
      old.dispose();
      _renderer.clearCache();
    }
    widget.cam.fit(s);
    if (mounted) setState(() {});
  }

  void _tick(Duration now) {
    if (skipFrame(now, _last)) return;
    final dt = _last == Duration.zero
        ? 1 / 60
        : math.min(0.1, (now - _last).inMicroseconds / 1e6);
    _last = now;
    _time += dt;
    _settle.time(now);
    if (!_building && _settle.due()) _rebuild();
    widget.cam.update(dt);
    final turn = _time * spinRate;
    _show?.turn = turn;
    _floor.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), turn);
    for (final (i, r) in _rings.indexed) {
      final k = 1 + 0.06 * math.sin(_time * 1.6 - i * 0.9);
      r.scale = Vector3(k, 1, k);
    }
    _repaint.value++;
  }

  double _pixelRatio = 1;

  void _paint(ui.Canvas canvas, ui.Size size, {double pixelRatio = 1}) {
    final cam = widget.cam.camera;
    _floor.visible = cam.position.y > 0.01;
    _renderer.paint(
      canvas,
      size,
      _scene,
      cam,
      GraphicsSafety.stage(widget.look),
      pixelRatio: pixelRatio,
    );
  }

  /// The current frame as a PNG-ready picture ([size] in pixels).
  Future<ui.Image> snapshot(ui.Size size) async {
    final lines = Backdrop.linesFor(widget.look);
    await BackdropCache.instance.ensure(widget.backdrop, size, lines);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    paintBackdrop(canvas, size, widget.backdrop, t: _time, lines: lines);
    final was = widget.cam.aspect;
    widget.cam.aspect = size.width / size.height;
    _paint(canvas, size);
    widget.cam.aspect = was;
    _renderer.clearCache();
    return rec.endRecording().toImage(size.width.round(), size.height.round());
  }

  final _pointers = <int, Offset>{};
  double? _pinch;

  double _spread() {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  @override
  Widget build(BuildContext context) {
    _pixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _pointers[e.pointer] = e.localPosition;
        if (_pointers.length == 2) _pinch = _spread();
      },
      onPointerMove: (e) {
        if (!_pointers.containsKey(e.pointer)) return;
        _pointers[e.pointer] = e.localPosition;
        if (_pointers.length >= 2) {
          final s = _spread();
          if (_pinch != null && _pinch! > 0) widget.cam.zoom(s / _pinch!);
          _pinch = s;
        } else {
          widget.cam.drag(e.delta.dx, e.delta.dy);
        }
      },
      onPointerUp: (e) {
        _pointers.remove(e.pointer);
        if (_pointers.length < 2) _pinch = null;
      },
      onPointerCancel: (e) {
        _pointers.remove(e.pointer);
        if (_pointers.length < 2) _pinch = null;
      },
      onPointerSignal: (e) {
        if (e is PointerScrollEvent) {
          widget.cam.zoom(math.exp(-e.scrollDelta.dy / 500));
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          StageBackdrop(
            backdrop: widget.backdrop,
            lines: Backdrop.linesFor(widget.look),
            phase: () => _time,
            repaint: _repaint,
          ),
          CustomPaint(painter: _WeaponPainter(this, _repaint)),
          if (_show == null)
            Center(
              child: Text(
                'LOADING…',
                style: Cc.head(
                  22,
                  color: widget.backdrop.pale ? Cc.night : Cc.dim,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeaponPainter extends CustomPainter {
  _WeaponPainter(this.stage, Listenable repaint) : super(repaint: repaint);
  final WeaponStageState stage;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    stage.widget.cam.aspect = size.width / size.height;
    stage._paint(canvas, size, pixelRatio: stage._pixelRatio);
  }

  @override
  bool shouldRepaint(_WeaponPainter old) => true;
}
