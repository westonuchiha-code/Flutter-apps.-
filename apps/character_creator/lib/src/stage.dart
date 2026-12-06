import 'dart:math' as math;

import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'backdrops/backdrop.dart';
import 'frame_cap.dart';
import 'controller.dart';
import 'graphics_safety.dart';
import 'mood_preview.dart';
import 'moves/moves.dart';
import 'moves/rig.dart';
import 'pad_core.dart';
import 'moves_picker.dart' show PortraitPose, stagePlay;
import 'render.dart';
import 'settle.dart';
import 'theme.dart';
import 'weapons/weapon_render.dart';

/// The preview's camera: it orbits the character and glides to the shot
/// each part of the creator wants (eyes close up, feet from low down),
/// while drag, pinch, scroll and the shoulder buttons move it freely.
class StageCam extends OrbitCam {
  double yaw = 0.38, pitch = -0.06, dist = 4.2, y = 0.85;
  double _gYaw = 0.38, _gPitch = -0.06, _gDist = 4.2, _gY = 0.85;

  /// The shot asked for, and whether it slowly swings round to show the
  /// back (hair).
  Framing shot = Framing.full;
  bool orbit = false;
  FacetSpec? _spec;
  double _t = 0, _orbitBase = 0;

  static const fov = 30.0;

  /// A small preview (the Retroid's): face shots come in closer, so a
  /// nose or mouth can be told apart.
  bool _small = false;

  /// Told the preview's size as it is laid out.
  void view(Size size) {
    final small = size.shortestSide < 260;
    if (small == _small) return;
    _small = small;
    go(shot, orbit: orbit, keepYaw: true);
  }

  /// How much more the big preview shows round a shot than a thumbnail.
  static const spanScale = 1.2;
  static double get _k => math.tan(fov / 2 * math.pi / 180);

  /// The height the whole-body shots are framed for: the body type's own
  /// at the tallest the sliders go. Fixed while only the sliders move, so
  /// a taller character really stands taller in the picture (framed to
  /// its own height, the change would cancel itself out).
  double? _ref;

  /// Where the shot asked for aims, as last worked out.
  double _aimY = 0.85, _aimDist = 4.2;

  /// The character's measures, so the shots frame it. [reference]: the
  /// whole-body height (see [_ref]); while it stays the same (only the
  /// body's sliders moved) the camera doesn't glide to a new framing: the
  /// whole-body shots stay as they are, closer ones follow the part at
  /// once, and a zoom or a turn of the user's is kept.
  void fit(FacetSpec s, {double? reference}) {
    // (A whole-body frame shorter than the character would cut it off.)
    if (reference != null && !(reference >= s.height)) reference = s.height;
    final first = _spec == null;
    final same = !first && reference != null && reference == _ref;
    _spec = s;
    _ref = reference;
    if (same) {
      final a = _aim(s, shot);
      final dy = a.y - _aimY, k = a.dist / _aimDist;
      _gY += dy;
      y += dy;
      _gDist *= k;
      dist *= k;
      _aimY = a.y;
      _aimDist = a.dist;
      return;
    }
    go(shot, orbit: orbit, keepYaw: !first);
    if (first) _snap();
  }

  /// How [f] frames [s]: the height looked at and the camera's distance.
  ({double y, double dist, double pitch, double yaw}) _aim(
    FacetSpec s,
    Framing f,
  ) {
    var sh = shotOf(s, f);
    final ref = _ref;
    if (ref != null && (f == Framing.full || f == Framing.back)) {
      // (A little floor under the feet; the tallest just fits.)
      final span = ref * 1.14;
      sh = (y: span / 2 - ref * 0.04, span: span, pitch: sh.pitch, yaw: sh.yaw);
    }
    final close = _small && f == Framing.face;
    return (
      y: close ? sh.y - s.head.height * 0.07 : sh.y,
      dist: sh.span * (close ? 0.7 : 1) * spanScale / 2 / _k,
      pitch: sh.pitch,
      // (Eyes and brows in a small preview: face on, so both show.)
      yaw: close || (_small && f == Framing.eyes) ? 0.1 : sh.yaw,
    );
  }

  void _snap() {
    yaw = _gYaw;
    pitch = _gPitch;
    dist = _gDist;
    y = _gY;
  }

  /// Glides to [f] ([orbit]: then swings round and back; [keepYaw]: keeps
  /// the turn, only frames it).
  void go(Framing f, {bool orbit = false, bool keepYaw = false}) {
    shot = f;
    this.orbit = orbit;
    final s = _spec;
    if (s == null) return;
    final a = _aim(s, f);
    _gY = _aimY = a.y;
    _gDist = _aimDist = a.dist;
    _gPitch = a.pitch;
    if (!keepYaw) {
      // The nearest way round to the shot's turn.
      // (Close up in a narrow preview: nearly face on, so it stays in.)
      var target = a.yaw;
      while (target - _gYaw > math.pi) {
        target -= 2 * math.pi;
      }
      while (target - _gYaw < -math.pi) {
        target += 2 * math.pi;
      }
      _gYaw = target;
    }
    _orbitBase = _gYaw;
    _t = 0;
  }

  /// Back to the shot asked for.
  @override
  void reset() => go(shot, orbit: orbit);

  @override
  void nudge(double yaw, double pitch) {
    orbit = false;
    _gYaw += yaw;
    _gPitch = (_gPitch + pitch).clamp(-0.7, 0.4);
  }

  @override
  void drag(double dx, double dy) {
    orbit = false;
    _gYaw -= dx * 0.01;
    _gPitch = (_gPitch - dy * 0.005).clamp(-0.7, 0.4);
    yaw = _gYaw;
    pitch = _gPitch;
  }

  /// Moves the camera up or down ([dy] in screen pixels).
  void pan(double dy) {
    final h = _spec?.height ?? 1.7;
    _gY = (_gY + dy * dist * 0.0016).clamp(0.0, h * 1.05);
    y = _gY;
  }

  @override
  void zoom(double factor) {
    final s = _spec;
    final head = s?.head.height ?? 0.26, h = s?.height ?? 1.7;
    _gDist = (_gDist / factor).clamp(head * 0.35 / _k, h * 0.9 / _k);
  }

  void update(double dt) {
    _t += dt;
    if (orbit) {
      // Round to the back and home again, slowly.
      _gYaw = _orbitBase + math.sin(_t * 0.55) * 2.0;
    }
    if (spin != 0 || tilt != 0) orbit = false;
    _gYaw += spin * dt;
    _orbitBase += spin * dt;
    _gPitch = (_gPitch + tilt * dt).clamp(-0.7, 0.4);
    if (zoomRate != 0) zoom(math.exp(zoomRate * dt));
    final a = 1 - math.exp(-dt * 6);
    yaw += (_gYaw - yaw) * a;
    pitch += (_gPitch - pitch) * a;
    dist += (_gDist - dist) * a;
    y += (_gY - y) * a;
    // (A broken number would point the camera nowhere: frame again.)
    if (!(yaw + pitch + dist + y + _gYaw + _gPitch + _gDist + _gY).isFinite ||
        dist <= 0) {
      _gYaw = _orbitBase = 0;
      _gPitch = 0;
      _gDist = _aimDist = 4.2;
      _gY = _aimY = 0.85;
      go(shot, keepYaw: true);
      _snap();
    }
  }

  /// Width over height of the view (a narrow one moves back to fit).
  double aspect = 1.4;

  Camera get camera {
    final c = Camera(yaw: yaw, pitch: pitch, fov: fov);
    // (The eyes' and the face's shots must show both sides of the face:
    // a narrow view moves back further for them.)
    final wide = shot == Framing.eyes || shot == Framing.face ? 1.15 : 0.8;
    final d = dist * math.max(1.0, wide / aspect);
    c.position = Vector3(0, y, 0) - c.forward * d;
    return c;
  }
}

/// The preview's last frame's numbers (draw calls, batches...), for the
/// self-test's log.
abstract final class StageStats {
  static RenderStats? last;
}

/// The height [d]'s whole-body shots are framed for: its body type's own
/// height at the tallest the sliders go (Height, torso and neck length;
/// the sliders don't change it, so changing the height shows).
double fullBodyReference(CharacterDesign d) =>
    d
        .copyWith(
          proportions: const Proportions(),
          tweaks: const BodyTweaks(
            torsoLength: BodyTweaks.max,
            neckLength: BodyTweaks.max,
          ),
        )
        .toSpec()
        .height *
    Proportions.max;

/// The live preview: the character on a turntable, idling (or playing
/// [move]), in the PS1 or clean [look], over a [backdrop].
class CharacterStage extends StatefulWidget {
  const CharacterStage({
    super.key,
    required this.controller,
    required this.cam,
    this.look = FacetLook.ps1,
    this.backdrop = Backdrop.dark,
    this.move = 'selectIdle',
    this.ruler = false,
  });
  final CreatorController controller;
  final StageCam cam;
  final FacetLook look;
  final Backdrop backdrop;
  final String move;

  /// Shows a ruler beside the character with its height (while the
  /// Height row has the cursor).
  final bool ruler;

  @override
  State<CharacterStage> createState() => CharacterStageState();
}

class CharacterStageState extends State<CharacterStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  final _renderer = Renderer();
  final _scene = Scene(sky: 0x00000000, fogNear: 60, fogFar: 90);
  late final Node _podium;
  FacetCharacter? _char;

  /// What [_char] carries (the design's weapons).
  List<Weapon> _weapons = const [];
  Character? _rig;
  Animator? _anim;
  CharacterDesign? _built;
  FacetLook? _builtLook;
  bool _building = false;

  /// The last build failed (the character before it stays up).
  bool _failed = false;
  double _time = 0;
  Duration _last = Duration.zero;

  /// How long d-pad stepping must stop before the model is rebuilt (each
  /// rebuild paints new textures; a fast run of presses makes one build,
  /// with the latest value). Zero: rebuild at once.
  static Duration settle = Settle.defaultQuiet;

  final _settle = Settle();

  /// True while a new model is on its way (or waiting for input to stop).
  bool get busy => _building || _settle.pending;

  /// Builds what is waiting for quiet now (tests).
  void flushRebuild() {
    _settle.clear();
    _rebuild();
  }

  bool get _stale =>
      !identical(widget.controller.shown, _built) || widget.look != _builtLook;

  /// The design the character on show was built from.
  CharacterDesign? get built => _built;

  /// The character on show (null until the first is built).
  FacetCharacter? get character => _char;

  /// The weapons it carries.
  List<Weapon> get weapons => _weapons;

  @override
  void initState() {
    super.initState();
    _podium = _makePodium();
    _scene.root.add(_podium);
    widget.controller.addListener(_changed);
    _ticker = createTicker(_tick)..start();
  }

  ModelFactory? _factory;
  WeaponFactory? _weaponFactory;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = _factory == null;
    _factory = Studio.of(context).factory;
    _weaponFactory = Studio.of(context).weapons;
    if (first) _rebuild();
  }

  Node _makePodium() {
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

  List<Node> _rings = const [];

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
  void didUpdateWidget(CharacterStage oldWidget) {
    final old = oldWidget;
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    if (old.look != widget.look) {
      _renderer.clearCache();
      _rebuild();
    }
    if (old.move != widget.move) _play(fade: 0.3);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _ticker.dispose();
    _repaint.dispose();
    for (final w in _weapons) {
      w.dispose();
    }
    _char?.dispose();
    super.dispose();
  }

  void _changed() {
    if (_stale) {
      _settle.quiet = settle;
      if (_char == null || _settle.quiet <= Duration.zero) {
        _rebuild();
      } else {
        _settle.poke();
      }
    }
    _applyFace();
  }

  Future<void> _rebuild() async {
    if (_building) return;
    _building = true;
    GraphicsSafety.stageBusy(true);
    try {
      // (A press while building waits for quiet again: [_tick] goes on.)
      while (mounted && _stale && !_settle.pending) {
        final d = widget.controller.shown, look = widget.look;
        final model = await _factory!.build(d, look);
        final carried = [
          for (final w in [d.rightHand, d.leftArm])
            if (w != null) await _weaponFactory!.build(w),
        ];
        if (!mounted) return;
        // (Mashed: something newer was asked for while this was built.
        // Skip to it rather than upload textures nobody will see.)
        if (_char != null &&
            (!identical(widget.controller.shown, d) || widget.look != look)) {
          continue;
        }
        final c = await GraphicsSafety.gpuWork(() => instantiateFacet(model));
        final ws = <Weapon>[
          for (final m in carried)
            await GraphicsSafety.gpuWork(() => instantiateWeapon(m)),
        ];
        if (!mounted) {
          for (final w in ws) {
            w.dispose();
          }
          c.dispose();
          return;
        }
        _swap(c, ws);
        _built = d;
        _builtLook = look;
        // At most one new character a frame (Gentle: a few a second), so
        // mashing makes one pending rebuild, not a queue of uploads.
        if (mounted &&
            (!identical(widget.controller.shown, _built) ||
                widget.look != _builtLook)) {
          await SchedulerBinding.instance.endOfFrame;
          if (GraphicsSafety.gentle) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
      }
    } catch (e, st) {
      // (The last character stays up; a plain line says this one failed.)
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (mounted) setState(() => _failed = true);
    } finally {
      _building = false;
      GraphicsSafety.stageBusy(false);
    }
  }

  void _swap(FacetCharacter c, [List<Weapon> carried = const []]) {
    final old = _char;
    final oldWeapons = _weapons;
    // (The new one goes on stage first: nothing that goes wrong letting
    // go of the old one can leave the stage empty.)
    for (final w in carried) {
      attachWeapon(c, w);
    }
    _scene.root.add(c.root);
    _char = c;
    _weapons = carried;
    _failed = false;
    // (Their pages are let go late, through releaseImage.)
    for (final w in oldWeapons) {
      w.dispose();
    }
    if (old != null) {
      _scene.root.children.remove(old.root);
      // (Its pictures may be in a frame the driver is still drawing:
      // dispose() hands them to engine3d's ImageReleaser, which lets go
      // only seconds and frames later. Forgetting the shaders made from
      // them is late the same way.)
      try {
        old.dispose();
      } catch (e, st) {
        FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      }
      _renderer.clearCache();
    }
    _rig = Character(
      'human',
      c.root,
      c.joints,
      c.rest,
      c.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    widget.cam.fit(
      c.model.spec,
      reference: fullBodyReference(widget.controller.shown),
    );
    final from = _anim?.time ?? 0;
    _anim = null;
    // (A pose held on the Pose page is built again for the new rig: the
    // new animator has none of the old one's clips.)
    _holding = null;
    _play(from: from);
    _applyFace();
    if (mounted) setState(() {});
  }

  void _play({double fade = 0, double from = 0}) {
    final rig = _rig;
    if (rig == null) return;
    final m = moveById(widget.move) ?? moveById('idle')!;
    final clip = buildClip(m, rig);
    final anim = _anim ?? (_anim = Animator({}));
    anim.clips[m.id] = clip;
    anim.play(m.id, fade: fade, from: m.loop ? from % m.duration : 0);
  }

  /// The portrait pose held now (its id), if any.
  String? _holding;

  void _applyFace() {
    final c = _char;
    if (c == null) return;
    final ctl = widget.controller;
    if (ctl.mood != null) {
      c.setMood(ctl.mood!, ctl.moodStrength);
    } else if (ctl.expression != null) {
      c.setFace(ctl.expression!);
    }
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
    final size = context.size;
    if (size != null) widget.cam.view(size);
    widget.cam.update(dt);
    final c = _char;
    if (c != null) {
      // (The Pose page holds the portrait's pose still.)
      final hold = stagePlay.held;
      final held = hold == null ? null : moveById(hold.move);
      final rig = _rig;
      if (hold != null && held != null && rig != null) {
        final anim = _anim ?? (_anim = Animator({}));
        if (_holding != hold.id) {
          _holding = hold.id;
          anim.clips[held.id] = buildClip(held, rig);
        }
        anim
          ..play(held.id, fade: 0, from: hold.at)
          ..update(0);
      } else {
        if (_holding != null) {
          _holding = null;
          _play(fade: 0.25);
        }
        _anim?.update(dt);
      }
      // (A move that ends is played again after a breath: every move
      // loops here.)
      final m = moveById(widget.move);
      if (held == null &&
          m != null &&
          !m.loop &&
          (_anim?.time ?? 0) > m.duration + 0.9) {
        _play(fade: 0.25);
      }
      c.animate(_time);
      final ctl = widget.controller;
      if (ctl.mood == null && ctl.expression == null) {
        final f = c.faceAt(_time, talking: moodPreview.talking);
        if (f != c.face) c.setFace(f);
      } else if (ctl.mood != null &&
          (moodPreview.talking || moodPreview.blinking)) {
        // (The Mood page's quick look at talking and blinking.)
        c.showFace(
          moodFaceAt(
            ctl.mood!,
            ctl.moodStrength,
            _time,
            talking: moodPreview.talking,
            blinking: moodPreview.blinking,
          ),
        );
      } else if (ctl.mood != null) {
        final still = FaceState.mood(ctl.mood!, ctl.moodStrength);
        if (c.faceState.key != still.key) c.showFace(still);
      }
    }
    for (final (i, r) in _rings.indexed) {
      final k = 1 + 0.06 * math.sin(_time * 1.6 - i * 0.9);
      r.scale = Vector3(k, 1, k);
    }
    _repaint.value++;
  }

  // ---- gestures
  final _pointers = <int, Offset>{};
  double? _pinch;

  double _spread() {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  /// The current frame as a PNG-ready picture ([size] in pixels).
  ///
  /// With a [pose] the character is put in it for the picture (and goes
  /// back to its move after).
  Future<ui.Image> snapshot(ui.Size size, {PortraitPose? pose}) async {
    await BackdropCache.instance.ensure(
      widget.backdrop,
      size,
      Backdrop.linesFor(widget.look),
    );
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final anim = _anim, rig = _rig, c = _char;
    final posed = pose == null ? null : moveById(pose.move);
    final was = anim?.time ?? 0;
    if (posed != null && anim != null && rig != null && c != null) {
      anim.clips[posed.id] = buildClip(posed, rig);
      anim
        ..play(posed.id, fade: 0, from: pose!.at)
        ..update(0);
      c.animate(_time);
    }
    paintBackdrop(
      canvas,
      size,
      widget.backdrop,
      t: _time,
      lines: Backdrop.linesFor(widget.look),
    );
    _renderer.paint(
      canvas,
      size,
      _scene,
      widget.cam.camera,
      GraphicsSafety.stage(widget.look),
    );
    _renderer.clearCache();
    if (posed != null && anim != null) {
      _play(from: was);
      anim.update(0);
      c?.animate(_time);
    }
    return rec.endRecording().toImage(size.width.round(), size.height.round());
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: _build(context));

  Widget _build(BuildContext context) => Listener(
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
        CustomPaint(
          painter: _ScenePainter(
            _renderer,
            _scene,
            widget.cam,
            GraphicsSafety.stage(widget.look),
            _repaint,
            MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
          ),
        ),
        if (widget.ruler && _char != null)
          CustomPaint(
            painter: _RulerPainter(
              widget.cam,
              _char!.model.spec.height,
              _repaint,
              light: widget.backdrop.pale,
            ),
          ),
        if (_char == null)
          Center(
            child: Text(
              _failed ? 'COULDN\'T BUILD THIS CHARACTER' : 'LOADING…',
              textAlign: TextAlign.center,
              style: Cc.head(
                22,
                color: widget.backdrop.pale ? Cc.night : Cc.dim,
              ),
            ),
          )
        else if (_failed)
          Align(
            alignment: const Alignment(0, 0.92),
            child: Text(
              'Couldn\'t build that change; showing the last one.',
              textAlign: TextAlign.center,
              style: Cc.head(
                14,
                color: widget.backdrop.pale ? Cc.night : Cc.dim,
              ),
            ),
          ),
      ],
    ),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(
    this.r,
    this.scene,
    this.cam,
    this.options,
    Listenable repaint,
    this.pixelRatio,
  ) : super(repaint: repaint);
  final Renderer r;
  final Scene scene;
  final StageCam cam;
  final RenderOptions options;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    cam.aspect = size.width / size.height;
    r.paint(canvas, size, scene, cam.camera, options, pixelRatio: pixelRatio);
    StageStats.last = r.stats;
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.options != options || old.pixelRatio != pixelRatio;
}

/// "1.56 m · 5'1\"": a height in metres and in feet and inches.
String heightText(double metres) {
  final inches = (metres / 0.0254).round();
  return '${metres.toStringAsFixed(2)} m · ${inches ~/ 12}\'${inches % 12}"';
}

/// A ruler standing beside the character, from the floor to the top of
/// its head, with the height written at the top.
class _RulerPainter extends CustomPainter {
  _RulerPainter(this.cam, this.height, Listenable repaint, {this.light = false})
    : super(repaint: repaint);
  final StageCam cam;
  final double height;
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = cam.camera;
    final view = c.view;
    final f = 1 / math.tan(c.fov * math.pi / 360);
    Offset? at(Vector3 p) {
      final v = view.transformed3(p);
      if (v.z > -0.05) return null;
      return Offset(
        size.width / 2 + v.x / -v.z * f * size.height / 2,
        size.height / 2 - v.y / -v.z * f * size.height / 2,
      );
    }

    // (On the character's left, square to the camera: the preview's view
    // buttons are down the right.)
    final right = Vector3(math.cos(c.yaw), 0, -math.sin(c.yaw));
    final foot = right * (-height * 0.32);
    final bottom = at(foot), top = at(foot + Vector3(0, height, 0));
    if (bottom == null || top == null) return;
    final ink = light ? Cc.night : Cc.amber;
    final line = Paint()
      ..color = ink
      ..strokeWidth = 2;
    canvas.drawLine(bottom, top, line);
    // Ticks every 10 cm, longer every 50.
    final n = (height / 0.1).floor();
    for (var i = 0; i <= n; i++) {
      final p = at(foot + Vector3(0, i * 0.1, 0));
      if (p == null) continue;
      final w = i % 5 == 0 ? 9.0 : 5.0;
      canvas.drawLine(p, p + Offset(w, 0), line..strokeWidth = 1.5);
    }
    canvas.drawLine(
      top - const Offset(10, 0),
      top + const Offset(10, 0),
      line..strokeWidth = 2.5,
    );
    final label = TextPainter(
      text: TextSpan(
        text: heightText(height),
        style: Cc.head(size.shortestSide < 260 ? 13 : 17, color: ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = Rect.fromCenter(
      center: top - Offset(0, label.height / 2 + 8),
      width: label.width + 12,
      height: label.height + 4,
    );
    // (Kept inside the preview.)
    final dx = box.left < 4
        ? 4 - box.left
        : (box.right > size.width - 4 ? size.width - 4 - box.right : 0.0);
    final dy = box.top < 4 ? 4 - box.top : 0.0;
    final placed = box.shift(Offset(dx, dy));
    canvas.drawRect(
      placed,
      Paint()..color = (light ? Cc.amber : Cc.night).withValues(alpha: 0.85),
    );
    label.paint(canvas, placed.topLeft + const Offset(6, 2));
    label.dispose();
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.height != height || old.light != light;
}

/// The backdrop behind the character (see backdrops/backdrop.dart).
class StageBackdrop extends StatelessWidget {
  const StageBackdrop({
    super.key,
    required this.backdrop,
    this.lines = 270,
    this.phase,
    this.repaint,
  });
  final Backdrop backdrop;

  /// The lines its pictures are painted at ([Backdrop.linesFor]).
  final int lines;

  /// Seconds into its movement.
  final double Function()? phase;
  final Listenable? repaint;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BackdropPainter(
      backdrop,
      lines,
      phase,
      Listenable.merge([repaint, BackdropCache.instance.changed]),
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.backdrop, this.lines, this.phase, Listenable repaint)
    : super(repaint: repaint);
  final Backdrop backdrop;
  final int lines;
  final double Function()? phase;

  @override
  void paint(Canvas canvas, Size size) => paintBackdrop(
    canvas,
    size,
    backdrop,
    t: phase?.call() ?? 0,
    lines: lines,
  );

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.backdrop != backdrop || old.lines != lines;
}
