// glTF 2.0 binary (.glb) export of the facet characters, for other engines
// (three.js and friends). The model leaves exactly as it is built here:
// the same faceted triangles (three corners of their own per triangle, one
// flat normal per face), the baked light as COLOR_0, the same texture
// pages, the same 17 joints with Puppet Stage's names and the same skin
// weights. Y up, metres, standing on y = 0, facing +Z (glTF's own way).
//
// Nothing here changes how a character looks or moves; it only writes it.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'character.dart';
import 'clear.dart';
import 'emotion.dart';
import 'mesh.dart';
import 'spec.dart';

/// One animation baked to keys, ready to write: every joint's rotation
/// and the hips' position at [times] (seconds, ascending, from 0).
class FacetClip {
  FacetClip({
    required this.name,
    required this.times,
    required this.rotations,
    required this.hips,
    this.extras = const {},
  });

  /// The clip's name in the file (what a game plays it by).
  final String name;
  final Float32List times;

  /// Per joint name (all of [facetJoints]): x, y, z, w per key, unit
  /// quaternions with no sign flips between neighbours.
  final Map<String, Float32List> rotations;

  /// x, y, z per key (the hips' own position: their height changes).
  final Float32List hips;

  /// Goes into the animation's `extras` (loop flag, beats, jump timings).
  final Map<String, Object?> extras;

  double get duration => times.last;
}

/// What an export contains, besides the bytes (for READMEs and tests).
class FacetGlbInfo {
  const FacetGlbInfo(this.bytes, this.json);
  final Uint8List bytes;

  /// The glTF JSON that went into the file.
  final Map<String, Object?> json;
}

/// The primitives of a character, in the order they are written: the
/// model's parts, the material each uses and the node name it gets.
const facetMaterialOf = {
  'body': 'body',
  'head': 'face',
  'skull': 'body',
  'hair': 'hair',
  'hat': 'body',
  'under': 'body',
  'skirt': 'body',
  'hem': 'body',
  // (Its darkness is in the baked light.)
  'shade': 'body',
  'acc': 'hair',
  // (Its own page, if anything worn is on it.)
  'gear': 'gear',
  // (Moving parts, at rest on their joints.)
  'movers': 'hair',
  'gearMovers': 'gear',
  // (Two-sided, on the body's page: the hair's material.)
  'outer': 'hair',
};

/// Writes [model] and [clips] as a .glb. The skin has [facetJoints] as
/// glTF nodes (hips at the top, parents before children); the face
/// material is called `face` and holds the neutral face, to be swapped.
Uint8List exportFacetGlb(
  FacetModel model, {
  List<FacetClip> clips = const [],
  Map<String, Object?> extras = const {},
}) => exportFacetGlbInfo(model, clips: clips, extras: extras).bytes;

/// Like [exportFacetGlb], also giving the JSON.
FacetGlbInfo exportFacetGlbInfo(
  FacetModel model, {
  List<FacetClip> clips = const [],
  Map<String, Object?> extras = const {},
}) {
  final b = _Buffers();
  final name = model.spec.name;
  final at = model.bindJoints;
  final nearest = model.look.nearest;

  // ---- nodes: 0 the character, 1..17 the joints, then the mesh nodes.
  const parents = {
    'spine': 'hips',
    'chest': 'spine',
    'neck': 'chest',
    'head': 'neck',
    'upperArmL': 'chest',
    'lowerArmL': 'upperArmL',
    'handL': 'lowerArmL',
    'upperArmR': 'chest',
    'lowerArmR': 'upperArmR',
    'handR': 'lowerArmR',
    'upperLegL': 'hips',
    'lowerLegL': 'upperLegL',
    'footL': 'lowerLegL',
    'upperLegR': 'hips',
    'lowerLegR': 'upperLegR',
    'footR': 'lowerLegR',
  };
  final nodeOf = {for (final (i, j) in facetJoints.indexed) j: i + 1};
  final rootKids = <int>[];
  final nodes = <Map<String, Object?>>[
    {'name': name, 'children': rootKids},
  ];
  final kidsOf = <String, List<int>>{};
  for (final j in facetJoints) {
    final up = parents[j];
    final p = up == null ? at[j]! : at[j]! - at[up]!;
    final kids = <int>[];
    kidsOf[j] = kids;
    nodes.add({
      'name': j,
      'translation': _f32([p.x, p.y, p.z]),
    });
    (up == null ? rootKids : kidsOf[up]!).add(nodeOf[j]!);
  }
  // (children lists are filled in as the joints go by; empty ones are
  // dropped below.)
  for (final j in facetJoints) {
    if (kidsOf[j]!.isNotEmpty) nodes[nodeOf[j]!]['children'] = kidsOf[j];
  }

  // ---- inverse bind matrices (translations only: the bind pose has no
  // joint rotations).
  final ibm = Float32List(facetJoints.length * 16);
  for (final (k, j) in facetJoints.indexed) {
    final p = at[j]!;
    final o = k * 16;
    ibm[o] = 1;
    ibm[o + 5] = 1;
    ibm[o + 10] = 1;
    ibm[o + 15] = 1;
    ibm[o + 12] = -p.x;
    ibm[o + 13] = -p.y;
    ibm[o + 14] = -p.z;
  }
  final ibmAcc = b.accessor(
    b.view(ibm.buffer.asUint8List()),
    _float,
    facetJoints.length,
    'MAT4',
  );
  final skins = [
    {
      'name': '${name}_skin',
      'joints': [for (final j in facetJoints) nodeOf[j]!],
      'skeleton': nodeOf['hips']!,
      'inverseBindMatrices': ibmAcc,
    },
  ];

  // ---- textures, materials
  final body = _png(model.bodyPage, model.pageSize, model.pageSize);
  final face = _png(
    model.faces[FacetFace.neutral]!,
    model.faceSize,
    model.faceSize,
  );
  final cutout = _hasTransparency(model.bodyPage);
  final bodyImage = b.view(body);
  final faceImage = b.view(face);
  Map<String, Object?> material(
    String n,
    int texture, {
    bool twoSided = false,
  }) => {
    'name': n,
    'pbrMetallicRoughness': {
      'baseColorTexture': {'index': texture},
      'metallicFactor': 0,
      'roughnessFactor': 1,
    },
    if (twoSided) 'doubleSided': true,
    if (cutout) ...{'alphaMode': 'MASK', 'alphaCutoff': 0.5},
    'extensions': {'KHR_materials_unlit': <String, Object?>{}},
  };
  final materials = [
    material('body', 0),
    material('face', 1),
    material('hair', 0, twoSided: true),
  ];
  final gearPage = model.gearPage;
  final gearImage = gearPage == null
      ? null
      : b.view(_png(gearPage, model.gearSize, model.gearSize));
  if (gearImage != null) materials.add(material('gear', 2, twoSided: true));
  final materialIndex = {'body': 0, 'face': 1, 'hair': 2, 'gear': 3};
  // See-through parts ('clear:<slot>'): their tint, blended.
  for (final key in model.parts.keys) {
    if (!key.startsWith('clear:')) continue;
    final t = clearTint(model.spec.clear[key.substring(6)]);
    if (t == null) continue;
    double ch(int s) => ((t.color >> s) & 255) / 255;
    materialIndex[key] = materials.length;
    materials.add({
      'name': key.replaceFirst(':', '_'),
      'pbrMetallicRoughness': {
        'baseColorFactor': [
          ch(16),
          ch(8),
          ch(0),
          t.kind == ClearKind.glass ? 0.3 : 0.45,
        ],
        'metallicFactor': 0,
        'roughnessFactor': t.kind == ClearKind.glass ? 0.05 : 0.2,
      },
      'doubleSided': true,
      'alphaMode': 'BLEND',
      'extensions': {'KHR_materials_unlit': <String, Object?>{}},
    });
  }

  // ---- meshes: one skinned mesh node per part (own name, shared skin).
  final meshes = <Map<String, Object?>>[];
  var vertices = 0, triangles = 0;
  var minY = double.infinity, maxY = -double.infinity;
  for (final entry in {
    ...model.parts,
    'movers': ?model.moversAtRest,
    'gearMovers': ?model.gearMoversAtRest,
  }.entries) {
    final fm = entry.value;
    final m = fm.mesh;
    final n = m.vertexCount;
    vertices += n;
    triangles += m.triangleCount;
    final pos = Float32List.fromList(m.positions);
    final lo = [double.infinity, double.infinity, double.infinity];
    final hi = [-double.infinity, -double.infinity, -double.infinity];
    for (var i = 0; i < n; i++) {
      for (var a = 0; a < 3; a++) {
        final v = pos[i * 3 + a];
        lo[a] = math.min(lo[a], v);
        hi[a] = math.max(hi[a], v);
      }
    }
    minY = math.min(minY, lo[1]);
    maxY = math.max(maxY, hi[1]);
    final colours = Uint8List(n * 4);
    final cols = m.colors!;
    for (var i = 0; i < n; i++) {
      colours[i * 4] = _linear[(cols[i] >> 16) & 0xFF];
      colours[i * 4 + 1] = _linear[(cols[i] >> 8) & 0xFF];
      colours[i * 4 + 2] = _linear[cols[i] & 0xFF];
      colours[i * 4 + 3] = 0xFF;
    }
    final joints = Uint8List(n * 4);
    final weights = Float32List(n * 4);
    for (var i = 0; i < n * 4; i++) {
      joints[i] = fm.joints[i];
      weights[i] = fm.weights[i];
    }
    for (var i = 0; i < n; i++) {
      // Weights add up to one (to the last bit a float can hold).
      var sum = 0.0;
      for (var k = 0; k < 4; k++) {
        sum += weights[i * 4 + k];
      }
      if ((sum - 1).abs() > 1e-6) {
        for (var k = 0; k < 4; k++) {
          weights[i * 4 + k] /= sum;
        }
      }
    }
    final big = n > 65535;
    final indices = big
        ? m.indices.buffer.asUint8List(
            m.indices.offsetInBytes,
            m.indices.lengthInBytes,
          )
        : (Uint16List.fromList(m.indices).buffer.asUint8List());
    final attrs = <String, Object?>{
      'POSITION': b.accessor(
        b.view(pos.buffer.asUint8List(), target: _arrayBuffer),
        _float,
        n,
        'VEC3',
        min: lo,
        max: hi,
      ),
      'NORMAL': b.accessor(
        b.view(
          Float32List.fromList(m.normals).buffer.asUint8List(),
          target: _arrayBuffer,
        ),
        _float,
        n,
        'VEC3',
      ),
      'TEXCOORD_0': b.accessor(
        b.view(
          Float32List.fromList(m.uvs).buffer.asUint8List(),
          target: _arrayBuffer,
        ),
        _float,
        n,
        'VEC2',
      ),
      'COLOR_0': b.accessor(
        b.view(colours, target: _arrayBuffer),
        _ubyte,
        n,
        'VEC4',
        normalized: true,
      ),
      'JOINTS_0': b.accessor(
        b.view(joints, target: _arrayBuffer),
        _ubyte,
        n,
        'VEC4',
      ),
      'WEIGHTS_0': b.accessor(
        b.view(weights.buffer.asUint8List(), target: _arrayBuffer),
        _float,
        n,
        'VEC4',
      ),
    };
    meshes.add({
      'name':
          'mesh_${entry.key == 'head' ? 'face' : entry.key.replaceFirst(':', '_')}',
      'primitives': [
        {
          'attributes': attrs,
          'indices': b.accessor(
            b.view(indices, target: _elementBuffer),
            big ? _uint : _ushort,
            m.indices.length,
            'SCALAR',
          ),
          'material':
              materialIndex[entry.key] ??
              materialIndex[facetMaterialOf[entry.key]!],
          'mode': 4,
        },
      ],
      'extras': {'part': entry.key},
    });
  }
  for (final (i, mesh) in meshes.indexed) {
    nodes.add({'name': mesh['name'], 'mesh': i, 'skin': 0});
    rootKids.add(nodes.length - 1);
  }

  // ---- animations
  final animations = <Map<String, Object?>>[];
  for (final c in clips) {
    animations.add(_animation(b, c, nodeOf));
  }

  final json = <String, Object?>{
    'asset': {
      'version': '2.0',
      'generator': 'Flutter-apps character_kit (facet glTF export)',
    },
    // (three.js gives the file's own extras back as gltf.userData.)
    'extras': {
      'character': name,
      'look': model.look.name,
      'units': 'metres',
      'up': '+Y',
      'forward': '+Z',
      'height': _round(maxY - minY),
      'hipsY': _round(model.spec.hipsY),
      'triangles': triangles,
      'vertices': vertices,
      'faceMaterial': 'face',
      'bodyTextureSize': model.pageSize,
      'faceTextureSize': model.faceSize,
      'textureFilter': nearest ? 'nearest' : 'linear',
      'vertexColors': 'COLOR_0 = baked light, sRGB shade decoded to linear',
      'joints': facetJoints,
      'animationFps': 30,
      // (three.js drops an animation's own extras; the file's extras come
      // back as gltf.userData, so the clips' extras are here as well.)
      if (clips.isNotEmpty) 'clips': {for (final c in clips) c.name: c.extras},
      ...extras,
    },
    'extensionsUsed': ['KHR_materials_unlit'],
    'scene': 0,
    'scenes': [
      {
        'name': name,
        'nodes': [0],
      },
    ],
    'nodes': nodes,
    'skins': skins,
    'meshes': meshes,
    'materials': materials,
    'textures': [
      {'sampler': 0, 'source': 0, 'name': 'body'},
      {'sampler': 0, 'source': 1, 'name': 'face_neutral'},
      if (gearImage != null) {'sampler': 0, 'source': 2, 'name': 'gear'},
    ],
    'images': [
      {'name': 'body', 'mimeType': 'image/png', 'bufferView': bodyImage},
      {
        'name': 'face_neutral',
        'mimeType': 'image/png',
        'bufferView': faceImage,
      },
      if (gearImage != null)
        {'name': 'gear', 'mimeType': 'image/png', 'bufferView': gearImage},
    ],
    'samplers': [
      {
        // PS1: hard texels. Clean: smooth.
        'magFilter': nearest ? 9728 : 9729,
        'minFilter': nearest ? 9728 : 9987,
        'wrapS': 33071,
        'wrapT': 33071,
      },
    ],
    if (animations.isNotEmpty) 'animations': animations,
    'accessors': b.accessors,
    'bufferViews': b.views,
    'buffers': [
      {'byteLength': b.length},
    ],
  };
  return FacetGlbInfo(_glb(json, b.bytes()), json);
}

/// PNG of [argb] pixels (square or not), without an alpha channel if it
/// would be fully opaque anyway.
Uint8List argbToPng(Uint32List argb, int width, int height) =>
    _png(argb, width, height);

/// The face pictures of [model] as PNGs by file name (no folder): every
/// named [FacetFace] as `face_<name>.png` and every [Mood] in full as
/// `mood_<name>.png`.
Map<String, Uint8List> facePngs(FacetModel model) {
  final out = <String, Uint8List>{};
  for (final f in FacetFace.values) {
    out['face_${f.name}.png'] = _png(
      model.faces[f]!,
      model.faceSize,
      model.faceSize,
    );
  }
  for (final m in Mood.values) {
    out['mood_${m.name}.png'] = _png(
      model.paintState(FaceState.mood(m, 1)),
      model.faceSize,
      model.faceSize,
    );
  }
  return out;
}

// -------------------------------------------------------------- internals

const _float = 5126, _ubyte = 5121, _ushort = 5123, _uint = 5125;
const _arrayBuffer = 34962, _elementBuffer = 34963;

/// glTF vertex colours are linear; the engine multiplies the baked light
/// into the (sRGB) texture as it is, so the shade is written decoded:
/// a linear-light renderer then ends up with the same picture.
final _linear = Uint8List.fromList([
  for (var v = 0; v < 256; v++)
    (255 *
            (v / 255 <= 0.04045
                ? v / 255 / 12.92
                : math.pow((v / 255 + 0.055) / 1.055, 2.4)))
        .round(),
]);

List<double> _f32(List<double> v) => [
  for (final x in Float32List.fromList(v)) x,
];

double _round(double v) => (v * 10000).round() / 10000;

bool _hasTransparency(Uint32List argb) {
  for (final c in argb) {
    if ((c >>> 24) != 0xFF) return true;
  }
  return false;
}

Uint8List _png(Uint32List argb, int w, int h) {
  final opaque = !_hasTransparency(argb);
  final image = img.Image(width: w, height: h, numChannels: opaque ? 3 : 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = argb[y * w + x];
      if (opaque) {
        image.setPixelRgb(x, y, (c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF);
      } else {
        image.setPixelRgba(
          x,
          y,
          (c >> 16) & 0xFF,
          (c >> 8) & 0xFF,
          c & 0xFF,
          c >>> 24,
        );
      }
    }
  }
  return img.encodePng(image, level: 9);
}

class _Buffers {
  final _data = BytesBuilder(copy: false);
  final views = <Map<String, Object?>>[];
  final accessors = <Map<String, Object?>>[];
  int length = 0;

  Uint8List bytes() => _data.toBytes();

  int view(Uint8List bytes, {int? target}) {
    final pad = (4 - length % 4) % 4;
    if (pad > 0) {
      _data.add(Uint8List(pad));
      length += pad;
    }
    views.add({
      'buffer': 0,
      'byteOffset': length,
      'byteLength': bytes.length,
      'target': ?target,
    });
    _data.add(bytes);
    length += bytes.length;
    return views.length - 1;
  }

  int accessor(
    int view,
    int componentType,
    int count,
    String type, {
    List<double>? min,
    List<double>? max,
    bool normalized = false,
  }) {
    accessors.add({
      'bufferView': view,
      'componentType': componentType,
      'count': count,
      'type': type,
      if (normalized) 'normalized': true,
      'min': ?min,
      'max': ?max,
    });
    return accessors.length - 1;
  }
}

Map<String, Object?> _animation(
  _Buffers b,
  FacetClip c,
  Map<String, int> nodeOf,
) {
  final n = c.times.length;
  assert(n >= 2, '${c.name}: needs at least two keys');
  final ends = Float32List.fromList([0, c.times.last]);
  int? timeAcc, endsAcc;
  int input(bool constant) {
    if (constant) {
      return endsAcc ??= b.accessor(
        b.view(ends.buffer.asUint8List()),
        _float,
        2,
        'SCALAR',
        min: [0],
        max: [ends[1].toDouble()],
      );
    }
    return timeAcc ??= b.accessor(
      b.view(c.times.buffer.asUint8List(c.times.offsetInBytes, n * 4)),
      _float,
      n,
      'SCALAR',
      min: [c.times.first.toDouble()],
      max: [c.times.last.toDouble()],
    );
  }

  bool constant(Float32List v, int w) {
    for (var k = w; k < v.length; k++) {
      if ((v[k] - v[k % w]).abs() > 1e-6) return false;
    }
    return true;
  }

  final samplers = <Map<String, Object?>>[];
  final channels = <Map<String, Object?>>[];
  void channel(int node, String path, Float32List v, int w, String type) {
    final flat = constant(v, w);
    final values = flat
        ? Float32List.fromList([...v.take(w), ...v.take(w)])
        : v;
    samplers.add({
      'input': input(flat),
      'output': b.accessor(
        b.view(
          values.buffer.asUint8List(values.offsetInBytes, values.lengthInBytes),
        ),
        _float,
        values.length ~/ w,
        type,
      ),
      'interpolation': 'LINEAR',
    });
    channels.add({
      'sampler': samplers.length - 1,
      'target': {'node': node, 'path': path},
    });
  }

  channel(nodeOf['hips']!, 'translation', c.hips, 3, 'VEC3');
  for (final j in facetJoints) {
    channel(nodeOf[j]!, 'rotation', c.rotations[j]!, 4, 'VEC4');
  }
  return {
    'name': c.name,
    'samplers': samplers,
    'channels': channels,
    'extras': c.extras,
  };
}

Uint8List _glb(Map<String, Object?> json, Uint8List bin) {
  var text = utf8.encode(jsonEncode(json));
  final jsonPad = (4 - text.length % 4) % 4;
  final binPad = (4 - bin.length % 4) % 4;
  final jsonLen = text.length + jsonPad, binLen = bin.length + binPad;
  final total = 12 + 8 + jsonLen + 8 + binLen;
  final out = Uint8List(total);
  final bd = ByteData.sublistView(out);
  bd.setUint32(0, 0x46546C67, Endian.little); // 'glTF'
  bd.setUint32(4, 2, Endian.little);
  bd.setUint32(8, total, Endian.little);
  bd.setUint32(12, jsonLen, Endian.little);
  bd.setUint32(16, 0x4E4F534A, Endian.little); // 'JSON'
  out.setRange(20, 20 + text.length, text);
  for (var i = 0; i < jsonPad; i++) {
    out[20 + text.length + i] = 0x20;
  }
  final o = 20 + jsonLen;
  bd.setUint32(o, binLen, Endian.little);
  bd.setUint32(o + 4, 0x004E4942, Endian.little); // 'BIN\0'
  out.setRange(o + 8, o + 8 + bin.length, bin);
  text = Uint8List(0);
  return out;
}
