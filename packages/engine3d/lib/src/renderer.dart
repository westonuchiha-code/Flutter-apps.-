import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vector_math/vector_math_64.dart';

import 'animation.dart';
import 'camera.dart';
import 'mesh.dart';
import 'release.dart';
import 'scene.dart';

/// How the picture is made. The default is the PS1 look: low internal
/// resolution, vertices snapped to whole pixels (the wobble), unfiltered
/// textures, fog.
class RenderOptions {
  const RenderOptions({
    this.lowRes = 240,
    this.wobble = true,
    this.fog = true,
    this.drawDistance = 40,
    this.lighting = true,
    this.smoothTextures = false,
    this.wobbleStep = 1,
  });

  /// Clean modern-ish look: full resolution, steady vertices, filtering.
  static const clean = RenderOptions(
    lowRes: 0,
    wobble: false,
    smoothTextures: true,
    drawDistance: 120,
  );

  /// Internal picture height (0: the screen's own resolution).
  final int lowRes;

  /// Snap vertices to whole pixels of the internal picture.
  final bool wobble;

  /// With [wobble], the snap in pixels of the internal picture: 1 is the
  /// PS1's whole pixels, 0.5 snaps to half pixels (a lighter wobble).
  final double wobbleStep;
  final bool fog;

  /// Nothing beyond this distance is drawn.
  final double drawDistance;
  final bool lighting;
  final bool smoothTextures;

  RenderOptions copyWith({
    int? lowRes,
    bool? wobble,
    bool? fog,
    double? drawDistance,
    bool? lighting,
    bool? smoothTextures,
    double? wobbleStep,
  }) => RenderOptions(
    lowRes: lowRes ?? this.lowRes,
    wobble: wobble ?? this.wobble,
    fog: fog ?? this.fog,
    drawDistance: drawDistance ?? this.drawDistance,
    lighting: lighting ?? this.lighting,
    smoothTextures: smoothTextures ?? this.smoothTextures,
    wobbleStep: wobbleStep ?? this.wobbleStep,
  );
}

class RenderStats {
  int triangles = 0, drawn = 0, batches = 0;

  /// Canvas draw calls of the last frame (vertex batches, fog passes, the
  /// sky) and how many different textures they used.
  int drawCalls = 0, textures = 0;

  /// Off-screen pictures made by the last frame (0 on the [LowResMode.layer]
  /// path; 1 a frame on the old [LowResMode.image] path).
  int images = 0;
  int width = 0, height = 0;
  double ms = 0;
}

/// How a low-resolution picture ([RenderOptions.lowRes]) is enlarged.
enum LowResMode {
  /// The scene is drawn small into a layer that a nearest-neighbour
  /// matrix filter enlarges: the engine pools that layer's render target
  /// (nothing is made and thrown away each frame). The default.
  layer,

  /// The old way: a new image each frame (`toImageSync`), drawn enlarged
  /// and disposed. Kept to compare with and to rule it in or out when a
  /// graphics driver misbehaves; it churns GPU render targets.
  image,
}

/// A projected triangle waiting to be drawn.
class _Tri {
  final xy = Float32List(6);
  final uv = Float32List(6);
  final rgb = Float32List(9);
  final fog = Float32List(3);
  double depth = 0;
  int layer = 0;
  Surface? material;

  /// Screen bounds (a pixel wider each way).
  double x0 = 0, y0 = 0, x1 = 0, y1 = 0;

  bool overlaps(_Tri o) => x0 < o.x1 && o.x0 < x1 && y0 < o.y1 && o.y0 < y1;
}

/// Triangles drawn with one texture, in order, and their screen bounds.
class _Run {
  _Run(this.texture);
  final ui.Image? texture;
  final tris = <_Tri>[];
  double x0 = double.infinity,
      y0 = double.infinity,
      x1 = double.negativeInfinity,
      y1 = double.negativeInfinity;

  void add(_Tri t) {
    tris.add(t);
    x0 = math.min(x0, t.x0);
    y0 = math.min(y0, t.y0);
    x1 = math.max(x1, t.x1);
    y1 = math.max(y1, t.y1);
  }

  /// Whether [t] may cover or be covered by anything in this run.
  bool overlaps(_Tri t) {
    if (!(t.x0 < x1 && x0 < t.x1 && t.y0 < y1 && y0 < t.y1)) return false;
    for (final o in tris) {
      if (o.overlaps(t)) return true;
    }
    return false;
  }
}

/// One clipped vertex in camera space with everything it carries.
class _V {
  double x = 0, y = 0, z = 0, u = 0, v = 0, r = 0, g = 0, b = 0, fog = 0;
  void lerp(_V a, _V c, double t) {
    x = a.x + (c.x - a.x) * t;
    y = a.y + (c.y - a.y) * t;
    z = a.z + (c.z - a.z) * t;
    u = a.u + (c.u - a.u) * t;
    v = a.v + (c.v - a.v) * t;
    r = a.r + (c.r - a.r) * t;
    g = a.g + (c.g - a.g) * t;
    b = a.b + (c.b - a.b) * t;
    fog = a.fog + (c.fog - a.fog) * t;
  }

  void copy(_V a) => lerp(a, a, 0);
}

double _ch(int c, int shift) => ((c >> shift) & 255) / 255;

/// Draws scenes as sorted, lit, textured triangles (no depth buffer:
/// far to near, like the PS1's ordering table).
class Renderer {
  final stats = RenderStats();
  final _pool = <_Tri>[];
  int _used = 0;
  final _clipIn = List.generate(4, (_) => _V()),
      _clipOut = List.generate(4, (_) => _V());
  final _shaders = <(ui.Image, bool), ui.ImageShader>{};
  final _defaultMaterial = Surface(color: 0xFFC0C0C0);

  /// How every renderer enlarges low-resolution pictures (see [LowResMode]).
  static LowResMode lowResMode = LowResMode.layer;

  /// Shaders kept at most (oldest dropped first): a face that changes
  /// every frame (talking) would otherwise keep every picture alive until
  /// [clearCache].
  static const shaderCacheSize = 48;

  /// Paints [scene] from [camera] into [size] on [canvas].
  ///
  /// [pixelRatio] is the device pixels per logical pixel of the canvas
  /// when it is drawn on screen (`MediaQuery.devicePixelRatioOf`); leave
  /// it at 1 for pictures made with `toImage`. With the PS1 look's
  /// [RenderOptions.lowRes] it keeps the low-resolution pixels the same
  /// size on any screen.
  void paint(
    ui.Canvas canvas,
    ui.Size size,
    Scene scene,
    Camera camera,
    RenderOptions o, {
    double pixelRatio = 1,
  }) {
    final watch = Stopwatch()..start();
    stats
      ..drawCalls = 0
      ..images = 0;
    // Device pixels per unit of this canvas: the screen's ratio times any
    // scale already on the canvas (a zoomed thumbnail, say). A low
    // resolution only applies when it is below the device pixels drawn.
    final m = canvas.getTransform();
    final s = math.max(
      1e-6,
      (math.sqrt(m[0] * m[0] + m[1] * m[1]) +
              math.sqrt(m[4] * m[4] + m[5] * m[5])) /
          2 *
          pixelRatio,
    );
    if (o.lowRes > 0 && o.lowRes < size.height * s) {
      final ih = o.lowRes,
          iw = math.max(1, (o.lowRes * size.width / size.height).round());
      if (lowResMode == LowResMode.image) {
        final rec = ui.PictureRecorder();
        draw(ui.Canvas(rec), iw.toDouble(), ih.toDouble(), scene, camera, o);
        final image = rec.endRecording().toImageSync(iw, ih);
        canvas.drawImageRect(
          image,
          ui.Rect.fromLTWH(0, 0, iw.toDouble(), ih.toDouble()),
          ui.Offset.zero & size,
          ui.Paint()..filterQuality = ui.FilterQuality.none,
        );
        releaseImage(image);
        stats
          ..images = 1
          ..drawCalls += 1;
      } else {
        _paintLayer(canvas, size, iw, ih, scene, camera, o, s);
      }
      stats
        ..width = iw
        ..height = ih;
    } else {
      draw(canvas, size.width, size.height, scene, camera, o);
      stats
        ..width = size.width.round()
        ..height = size.height.round();
    }
    stats.ms = watch.elapsedMicroseconds / 1000;
  }

  /// The low-resolution picture without an image of its own: drawn at one
  /// device pixel per picture pixel into a layer, which a nearest-neighbour
  /// matrix filter enlarges to [size]. The layer's render target is the
  /// engine's to pool and reuse. [s] is device pixels per canvas unit.
  void _paintLayer(
    ui.Canvas canvas,
    ui.Size size,
    int iw,
    int ih,
    Scene scene,
    Camera camera,
    RenderOptions o,
    double s,
  ) {
    // Enlargement from the small drawing (iw×ih units of 1/s) to [size].
    final fx = size.width * s / iw, fy = size.height * s / ih;
    final small = ui.Rect.fromLTWH(0, 0, iw / s, ih / s);
    canvas
      ..save()
      ..clipRect(ui.Offset.zero & size)
      ..saveLayer(
        small.expandToInclude(ui.Offset.zero & size),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.matrix(
            Matrix4.diagonal3Values(fx, fy, 1).storage,
            filterQuality: ui.FilterQuality.none,
          ),
      )
      ..clipRect(small)
      ..scale(1 / s);
    draw(canvas, iw.toDouble(), ih.toDouble(), scene, camera, o);
    canvas
      ..restore()
      ..restore();
    stats.drawCalls += 1;
  }

  /// Draws at [w]×[h] (pixels of the canvas given).
  void draw(
    ui.Canvas canvas,
    double w,
    double h,
    Scene scene,
    Camera camera,
    RenderOptions o,
  ) {
    final horizonColor = scene.skyHorizon;
    if (horizonColor == null) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = ui.Color(scene.sky),
      );
    } else {
      // Sky colour overhead fading to the horizon colour, which stays where
      // the horizon is as the camera tilts.
      final fy = 1 / math.tan(camera.fov * math.pi / 360);
      final horizon = h / 2 + math.tan(camera.pitch) * fy * h / 2;
      final top = horizon - h * 0.9;
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()
          ..shader = ui.Gradient.linear(
            ui.Offset(0, top),
            ui.Offset(0, horizon),
            [ui.Color(scene.sky), ui.Color(horizonColor)],
          ),
      );
    }
    stats.drawCalls++;
    _used = 0;
    stats
      ..triangles = 0
      ..drawn = 0
      ..batches = 0;
    if (_hasSkins(scene.root)) updateSkins(scene.root);
    final view = camera.view;
    final f = 1 / math.tan(camera.fov * math.pi / 360);
    final half = h / 2, cx = w / 2, cy = h / 2;
    final far = o.drawDistance;
    final fogNear = math.min(scene.fogNear, far * 0.8),
        fogFar = math.min(scene.fogFar, far);
    final sun = scene.sunDirection;
    final ar = _ch(scene.ambient, 16),
        ag = _ch(scene.ambient, 8),
        ab = _ch(scene.ambient, 0);
    final sr = _ch(scene.sunColor, 16),
        sg = _ch(scene.sunColor, 8),
        sb = _ch(scene.sunColor, 0);

    scene.root.visit(Matrix4.identity(), (node, world) {
      final mesh = node.mesh;
      if (mesh == null) return;
      final n = mesh.vertexCount;
      final mv = (view * world).storage, ws = world.storage;
      final vx = Float64List(n), vy = Float64List(n), vz = Float64List(n);
      final lr = Float32List(n),
          lg = Float32List(n),
          lb = Float32List(n),
          fog = Float32List(n);
      final p = mesh.positions, nm = mesh.normals;
      final parts =
          node.parts ??
          [(0, mesh.triangleCount, node.material ?? _defaultMaterial)];
      final anyLit = o.lighting && parts.any((e) => e.$3.lit);
      for (var i = 0; i < n; i++) {
        final x = p[i * 3], y = p[i * 3 + 1], z = p[i * 3 + 2];
        vx[i] = mv[0] * x + mv[4] * y + mv[8] * z + mv[12];
        vy[i] = mv[1] * x + mv[5] * y + mv[9] * z + mv[13];
        vz[i] = mv[2] * x + mv[6] * y + mv[10] * z + mv[14];
        if (o.fog && scene.fogFar > scene.fogNear) {
          fog[i] = ((-vz[i] - fogNear) / math.max(0.001, fogFar - fogNear))
              .clamp(0.0, 1.0);
        }
        if (!anyLit) continue;
        // Normal in world space (uniform scale assumed).
        final nx0 = nm[i * 3], ny0 = nm[i * 3 + 1], nz0 = nm[i * 3 + 2];
        var nx = ws[0] * nx0 + ws[4] * ny0 + ws[8] * nz0;
        var ny = ws[1] * nx0 + ws[5] * ny0 + ws[9] * nz0;
        var nz = ws[2] * nx0 + ws[6] * ny0 + ws[10] * nz0;
        final len = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (len > 0) {
          nx /= len;
          ny /= len;
          nz /= len;
        }
        final d = math.max(0.0, -(nx * sun.x + ny * sun.y + nz * sun.z));
        var r = ar + sr * d, g = ag + sg * d, b = ab + sb * d;
        if (scene.lights.isNotEmpty) {
          final wx = ws[0] * x + ws[4] * y + ws[8] * z + ws[12];
          final wy = ws[1] * x + ws[5] * y + ws[9] * z + ws[13];
          final wz = ws[2] * x + ws[6] * y + ws[10] * z + ws[14];
          for (final l in scene.lights) {
            final dx = l.position.x - wx,
                dy = l.position.y - wy,
                dz = l.position.z - wz;
            final dist = math.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6;
            final k =
                math.max(0.0, (nx * dx + ny * dy + nz * dz) / dist) *
                l.intensity /
                (1 + (dist / l.range) * (dist / l.range) * 4);
            r += _ch(l.color, 16) * k;
            g += _ch(l.color, 8) * k;
            b += _ch(l.color, 0) * k;
          }
        }
        lr[i] = r;
        lg[i] = g;
        lb[i] = b;
      }
      final idx = mesh.indices, uvs = mesh.uvs, vc = mesh.colors;
      for (final (start, count, material) in parts) {
        final lit = o.lighting && material.lit;
        final tex = material.texture;
        final tw = tex?.width.toDouble() ?? 1, th = tex?.height.toDouble() ?? 1;
        for (var t = start; t < start + count; t++) {
          final a = idx[t * 3], b = idx[t * 3 + 1], c = idx[t * 3 + 2];
          stats.triangles++;
          final za = vz[a], zb = vz[b], zc = vz[c];
          final near = -camera.near;
          if (za > near && zb > near && zc > near) continue; // behind
          if (za < -far && zb < -far && zc < -far) continue; // too far
          var k = 0;
          for (final i in [a, b, c]) {
            final v = _clipIn[k++];
            v
              ..x = vx[i]
              ..y = vy[i]
              ..z = vz[i]
              ..u = uvs[i * 2] * tw
              ..v = uvs[i * 2 + 1] * th
              ..r = (lit ? lr[i] : 1) * (vc == null ? 1 : _ch(vc[i], 16))
              ..g = (lit ? lg[i] : 1) * (vc == null ? 1 : _ch(vc[i], 8))
              ..b = (lit ? lb[i] : 1) * (vc == null ? 1 : _ch(vc[i], 0))
              ..fog = material.fogged ? fog[i] : 0;
          }
          // Clip against the near plane (Sutherland–Hodgman, 3 → up to 4).
          var m = 0;
          for (var e = 0; e < 3; e++) {
            final p0 = _clipIn[e], p1 = _clipIn[(e + 1) % 3];
            final in0 = p0.z <= near, in1 = p1.z <= near;
            if (in0) _clipOut[m++].copy(p0);
            if (in0 != in1) {
              _clipOut[m++].lerp(p0, p1, (near - p0.z) / (p1.z - p0.z));
            }
          }
          for (var q = 1; q + 1 < m; q++) {
            _emit(
              _clipOut[0],
              _clipOut[q],
              _clipOut[q + 1],
              material,
              node.layer,
              node.depthBias,
              f,
              half,
              cx,
              cy,
              o.wobble ? o.wobbleStep : 0,
            );
          }
        }
      }
    });

    // Far to near.
    final tris = _pool.sublist(0, _used)
      ..sort(
        (x, y) => x.layer != y.layer
            ? x.layer.compareTo(y.layer)
            : x.depth.compareTo(y.depth),
      );
    _flush(canvas, tris, scene, o);
  }

  void _emit(
    _V a,
    _V b,
    _V c,
    Surface m,
    int layer,
    double bias,
    double f,
    double half,
    double cx,
    double cy,
    double snap,
  ) {
    final t = _used < _pool.length ? _pool[_used] : (_pool..add(_Tri())).last;
    var k = 0;
    for (final v in [a, b, c]) {
      var sx = cx + v.x * f / -v.z * half, sy = cy - v.y * f / -v.z * half;
      if (snap == 1) {
        sx = sx.roundToDouble();
        sy = sy.roundToDouble();
      } else if (snap > 0) {
        sx = (sx / snap).roundToDouble() * snap;
        sy = (sy / snap).roundToDouble() * snap;
      }
      t.xy[k * 2] = sx;
      t.xy[k * 2 + 1] = sy;
      t.uv[k * 2] = v.u;
      t.uv[k * 2 + 1] = v.v;
      t.rgb[k * 3] = v.r;
      t.rgb[k * 3 + 1] = v.g;
      t.rgb[k * 3 + 2] = v.b;
      t.fog[k] = v.fog;
      k++;
    }
    final area =
        (t.xy[2] - t.xy[0]) * (t.xy[5] - t.xy[1]) -
        (t.xy[4] - t.xy[0]) * (t.xy[3] - t.xy[1]);
    // Screen y points down, so front faces (counter-clockwise) have area < 0.
    if (area == 0 || (area > 0 && !m.doubleSided)) return;
    final xy = t.xy;
    t
      ..depth = (a.z + b.z + c.z) / 3 + bias
      ..layer = layer
      ..material = m
      ..x0 = math.min(xy[0], math.min(xy[2], xy[4])) - 1
      ..x1 = math.max(xy[0], math.max(xy[2], xy[4])) + 1
      ..y0 = math.min(xy[1], math.min(xy[3], xy[5])) - 1
      ..y1 = math.max(xy[1], math.max(xy[3], xy[5])) + 1;
    _used++;
  }

  /// Gathers triangles into fewer runs of one texture: a triangle joins an
  /// earlier run of its texture when nothing drawn since then overlaps it
  /// on screen, so the picture is the same as drawing them in order (the
  /// painter's algorithm only cares about the order of what overlaps).
  /// Each run is one draw call (two with fog) instead of one for every
  /// change of texture: fewer calls for the graphics driver.
  static List<_Tri> _merge(List<_Tri> tris) {
    final runs = <_Run>[];
    for (final t in tris) {
      final tex = t.material!.texture;
      _Run? into;
      // (Looks back a few runs at most: enough for a character's few
      // textures, and cheap.)
      for (var k = runs.length - 1; k >= 0 && k >= runs.length - 8; k--) {
        final r = runs[k];
        if (identical(r.texture, tex)) {
          into = r;
          break;
        }
        if (r.overlaps(t)) break;
      }
      (into ?? (runs..add(_Run(tex))).last).add(t);
    }
    return [for (final r in runs) ...r.tris];
  }

  /// Joins runs of one texture where that cannot change the picture (see
  /// [_merge]). False: draw strictly in depth order (to compare).
  static bool mergeBatches = true;

  void _flush(
    ui.Canvas canvas,
    List<_Tri> sorted,
    Scene scene,
    RenderOptions o,
  ) {
    final used = <ui.Image>{};
    for (final t in sorted) {
      final tex = t.material!.texture;
      if (tex != null) used.add(tex);
    }
    stats.textures = used.length;
    final tris = mergeBatches && used.isNotEmpty ? _merge(sorted) : sorted;
    var i = 0;
    while (i < tris.length) {
      final tex = tris[i].material!.texture;
      var j = i;
      while (j < tris.length &&
          identical(tris[j].material!.texture, tex) &&
          j - i < 4096) {
        j++;
      }
      _drawBatch(canvas, tris, i, j, tex, scene, o);
      i = j;
    }
  }

  void _drawBatch(
    ui.Canvas canvas,
    List<_Tri> tris,
    int from,
    int to,
    ui.Image? tex,
    Scene scene,
    RenderOptions o,
  ) {
    final n = to - from;
    final pos = Float32List(n * 6),
        uv = Float32List(n * 6),
        col = Int32List(n * 3);
    final fogCol = Int32List(n * 3);
    var anyFog = false;
    final fr = (scene.fogColor >> 16) & 255,
        fg = (scene.fogColor >> 8) & 255,
        fb = scene.fogColor & 255;
    for (var t = 0; t < n; t++) {
      final tri = tris[from + t];
      final mc = tri.material!.color;
      final mr = _ch(mc, 16), mg = _ch(mc, 8), mb = _ch(mc, 0);
      pos.setRange(t * 6, t * 6 + 6, tri.xy);
      uv.setRange(t * 6, t * 6 + 6, tri.uv);
      for (var k = 0; k < 3; k++) {
        var r = (mr * tri.rgb[k * 3] * 255).clamp(0.0, 255.0);
        var g = (mg * tri.rgb[k * 3 + 1] * 255).clamp(0.0, 255.0);
        var b = (mb * tri.rgb[k * 3 + 2] * 255).clamp(0.0, 255.0);
        final fo = tri.fog[k];
        if (tex == null && fo > 0) {
          // Untextured: blend straight to the fog colour.
          r += (fr - r) * fo;
          g += (fg - g) * fo;
          b += (fb - b) * fo;
        } else if (fo > 0.004) {
          anyFog = true;
        }
        col[t * 3 + k] =
            (0xFF << 24) | (r.round() << 16) | (g.round() << 8) | b.round();
        fogCol[t * 3 + k] =
            ((fo * 255).round() << 24) | (fr << 16) | (fg << 8) | fb;
      }
    }
    stats.drawn += n;
    stats.batches++;
    stats.drawCalls++;
    if (tex == null) {
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: col),
        ui.BlendMode.dst,
        ui.Paint(),
      );
      return;
    }
    final key = (tex, o.smoothTextures);
    var shader = _shaders.remove(key);
    shader ??= ui.ImageShader(
      tex,
      ui.TileMode.repeated,
      ui.TileMode.repeated,
      Matrix4.identity().storage,
      filterQuality: o.smoothTextures
          ? ui.FilterQuality.low
          : ui.FilterQuality.none,
    );
    // (Newest last; the oldest go when there are too many.)
    _shaders[key] = shader;
    while (_shaders.length > shaderCacheSize) {
      ImageReleaser.instance.releaseShader(
        _shaders.remove(_shaders.keys.first),
      );
    }
    canvas.drawVertices(
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        pos,
        textureCoordinates: uv,
        colors: col,
      ),
      ui.BlendMode.modulate,
      ui.Paint()..shader = shader,
    );
    if (anyFog) {
      stats.drawCalls++;
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: fogCol),
        ui.BlendMode.dst,
        ui.Paint(),
      );
    }
  }

  static bool _hasSkins(Node n) {
    if (n.skin != null) return true;
    for (final c in n.children) {
      if (_hasSkins(c)) return true;
    }
    return false;
  }

  /// Forget cached shaders (call when textures are replaced or filtering
  /// changes). The shaders (and so their pictures) are let go late,
  /// through [ImageReleaser]: a frame the driver is still drawing may use
  /// them.
  void clearCache() {
    for (final s in _shaders.values) {
      ImageReleaser.instance.releaseShader(s);
    }
    _shaders.clear();
  }
}
