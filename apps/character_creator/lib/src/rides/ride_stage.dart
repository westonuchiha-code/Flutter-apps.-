import 'dart:math' as math;

import 'dart:ui' as ui;

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart';

import '../frame_cap.dart';
import '../graphics_safety.dart';
import '../pad_core.dart';
import '../settle.dart';
import '../backdrops/backdrop.dart';
import '../stage.dart' show CharacterStageState, StageBackdrop;
import '../theme.dart';
import 'ride_controller.dart';
import 'ride_render.dart';

/// The ride preview's camera: it orbits a point of the ride and glides
/// to the shot each page wants (the underside for the graphic, a truck
/// close up), while drag, pinch, scroll and the shoulder buttons move it
/// freely.
class RideCam extends OrbitCam {
  double yaw = 0.7, pitch = -0.5, dist = 2.4;
  final at = Vector3.zero();
  double _gYaw = 0.7, _gPitch = -0.5, _gDist = 2.4;
  Vector3 _gAt = Vector3.zero();

  /// The shot asked for.
  String shot = 'full';
  Map<String, RideShot>? _shots;
  double _length = 0.8;

  static const fov = 30.0;

  /// How much more the big preview shows round a shot than a thumbnail.
  static const spanScale = 1.25;
  static double get _k => math.tan(fov / 2 * math.pi / 180);

  RideShot? _shotOf(String name) => _shots?[name] ?? _shots?['full'];

  /// The ride's shots, so the camera frames it. A ride whose shot has
  /// moved (a longer deck) is glided to; the turn and tilt the user
  /// chose are kept.
  void fit(RideModel m) {
    final old = _shotOf(shot);
    final first = _shots == null;
    _shots = m.shots;
    _length = (m.shots['side']?.span ?? 0.88) / 1.1;
    final now = _shotOf(shot)!;
    if (first) {
      go(shot);
      _snap();
    } else if (old != null &&
        ((old.target - now.target).length > 1e-4 ||
            (old.span - now.span).abs() > 1e-4)) {
      _gAt = _gAt + (now.target - old.target);
      _gDist *= now.span / old.span;
    }
  }

  void _snap() {
    yaw = _gYaw;
    pitch = _gPitch;
    dist = _gDist;
    at.setFrom(_gAt);
  }

  /// Glides to the shot called [name].
  void go(String name) {
    shot = name;
    final s = _shotOf(name);
    if (s == null) return;
    _gAt = s.target.clone();
    _gDist = s.span * spanScale / 2 / _k;
    _gPitch = s.pitch;
    // The nearest way round to the shot's turn.
    var target = s.yaw;
    while (target - _gYaw > math.pi) {
      target -= 2 * math.pi;
    }
    while (target - _gYaw < -math.pi) {
      target += 2 * math.pi;
    }
    _gYaw = target;
  }

  /// Back to the shot asked for.
  @override
  void reset() => go(shot);

  @override
  void nudge(double yaw, double pitch) {
    _gYaw += yaw;
    _gPitch = (_gPitch + pitch).clamp(-1.55, 1.55);
  }

  @override
  void drag(double dx, double dy) {
    _gYaw -= dx * 0.01;
    _gPitch = (_gPitch - dy * 0.006).clamp(-1.55, 1.55);
    yaw = _gYaw;
    pitch = _gPitch;
  }

  /// Moves the camera up or down ([dy] in screen pixels).
  void pan(double dy) {
    _gAt = Vector3(
      _gAt.x,
      (_gAt.y + dy * dist * 0.0016).clamp(-0.1, 0.4),
      _gAt.z,
    );
    at.setFrom(_gAt);
  }

  @override
  void zoom(double factor) {
    _gDist = (_gDist / factor).clamp(_length * 0.07 / _k, _length * 1.6 / _k);
  }

  void update(double dt) {
    _gYaw += spin * dt;
    _gPitch = (_gPitch + tilt * dt).clamp(-1.55, 1.55);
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
    final d = dist * math.max(1.0, 0.9 / aspect);
    c.position = at - c.forward * d;
    return c;
  }
}

/// The live preview of a ride on a turntable, its wheels turning, in the
/// PS1 or clean [look], over a [backdrop].
class RideStage extends StatefulWidget {
  const RideStage({
    super.key,
    required this.controller,
    required this.factory,
    required this.cam,
    this.look = FacetLook.ps1,
    this.backdrop = Backdrop.dark,
  });
  final RideController controller;
  final RideFactory factory;
  final RideCam cam;
  final FacetLook look;
  final Backdrop backdrop;

  @override
  State<RideStage> createState() => RideStageState();
}

class RideStageState extends State<RideStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  final _renderer = Renderer();
  final _scene = Scene(sky: 0x00000000, fogNear: 60, fogFar: 90);
  late final Node _floor;
  List<Node> _rings = const [];
  Ride? _ride;
  ItemDesign? _built;
  FacetLook? _builtLook;
  bool _building = false;
  double _time = 0;
  Duration _last = Duration.zero;

  /// The design the ride on show was built from.
  ItemDesign? get built => _built;

  /// True while a new ride is on its way (or waiting for input to stop).
  bool get busy => _building || _settle.pending;

  /// The ride on show (null until the first is built).
  Ride? get ride => _ride;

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
      mesh: cylinderMesh(0.62, 0.05, segments: 24),
      material: Surface(color: 0xFF2B2A70, lit: false, fogged: false),
      position: Vector3(0, -0.05, 0),
    )..layer = -1;
    final rim = Node(
      name: 'rim',
      mesh: cylinderMesh(0.7, 0.03, segments: 24),
      material: Surface(color: 0xFFFF7A1A, lit: false, fogged: false),
      position: Vector3(0, -0.075, 0),
    )..layer = -2;
    _rings = [
      for (final (r, c) in [
        (0.95, 0xFF3CE6FF),
        (1.3, 0xFF2A9CD8),
        (1.7, 0xFF1C5C9C),
      ])
        Node(
          name: 'ring',
          mesh: _ringMesh(r, r + 0.035),
          material: Surface(color: c, lit: false, fogged: false),
          position: Vector3(0, -0.06, 0),
        )..layer = -3,
    ];
    return Node(name: 'turntable', children: [..._rings, rim, top]);
  }

  /// A flat ring on the floor from radius [r0] to [r1].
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
  void didUpdateWidget(RideStage oldWidget) {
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
    _ride?.dispose();
    super.dispose();
  }

  bool get _stale =>
      !identical(widget.controller.shown, _built) || widget.look != _builtLook;

  final _settle = Settle();

  void _changed() {
    if (!_stale) return;
    _settle.quiet = CharacterStageState.settle;
    if (_ride == null || _settle.quiet <= Duration.zero) {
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
        final model = await widget.factory.build(d, look);
        if (!mounted) return;
        // (Something newer was asked for while this was built: skip it.)
        if (!identical(widget.controller.shown, d) && _ride != null) {
          _built = d;
          _builtLook = look;
          continue;
        }
        final r = await GraphicsSafety.gpuWork(() => instantiateRide(model));
        if (!mounted) {
          r.dispose();
          return;
        }
        _swap(r);
        _built = d;
        _builtLook = look;
        // (One new ride a frame at most; Gentle: a few a second.)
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

  void _swap(Ride r) {
    final old = _ride;
    if (old != null) {
      _scene.root.children.remove(old.root);
      // (Its picture may be in a frame the driver is still drawing:
      // dispose() and clearCache() let go late, through ImageReleaser.)
      old.dispose();
      _renderer.clearCache();
    }
    _scene.root.add(r.root);
    final first = _ride == null;
    _ride = r;
    r.animate(_time);
    widget.cam.fit(r.model);
    _renderer.clearCache();
    if (first && mounted) setState(() {});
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
    _ride?.animate(_time);
    for (final (i, r) in _rings.indexed) {
      final k = 1 + 0.06 * math.sin(_time * 1.6 - i * 0.9);
      r.scale = Vector3(k, 1, k);
    }
    _repaint.value++;
  }

  /// Device pixels per logical pixel on screen (set as it is built).
  double _pixelRatio = 1;

  void _paint(ui.Canvas canvas, ui.Size size, {double pixelRatio = 1}) {
    final cam = widget.cam.camera;
    // (From underneath the turntable would hide the ride, and from
    // straight above it is only a loud ring round it.)
    _floor.visible = cam.position.y > 0.01 && widget.cam.pitch > -1.15;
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

  // ---- gestures
  final _pointers = <int, Offset>{};
  double? _pinch;

  double _spread() {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  @override
  Widget build(BuildContext context) {
    _pixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    return _buildStage();
  }

  Widget _buildStage() => Listener(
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
        widget.cam.pan(e.delta.dy / _pointers.length);
      } else if (e.buttons & (kSecondaryMouseButton | kMiddleMouseButton) !=
          0) {
        widget.cam.pan(e.delta.dy);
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
        CustomPaint(painter: _RidePainter(this, _repaint)),
        if (_ride == null)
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

class _RidePainter extends CustomPainter {
  _RidePainter(this.stage, Listenable repaint) : super(repaint: repaint);
  final RideStageState stage;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    stage.widget.cam.aspect = size.width / size.height;
    stage._paint(canvas, size, pixelRatio: stage._pixelRatio);
  }

  @override
  bool shouldRepaint(_RidePainter old) => true;
}
