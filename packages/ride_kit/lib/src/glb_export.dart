/// A ride as a binary glTF 2.0 file (.glb): one node a piece (wheels can
/// be turned about their own Z), one texture page, the baked light in
/// COLOR_0, unlit. Opens in Blender and three.js; engine3d's loader reads
/// it back.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart' show FacetLook, argbToPng;

import 'model.dart';

const _float = 5126, _ubyte = 5121, _ushort = 5123, _uint = 5125;
const _arrayBuffer = 34962, _elementBuffer = 34963;

/// (As the characters' export: the sRGB shade is written decoded, so a
/// linear-light renderer ends up with the engine's picture.)
final _linear = Uint8List.fromList([
  for (var v = 0; v < 256; v++)
    (255 *
            (v / 255 <= 0.04045
                ? v / 255 / 12.92
                : math.pow((v / 255 + 0.055) / 1.055, 2.4)))
        .round(),
]);

double _round(double v) => (v * 10000).round() / 10000;

/// [m] as a .glb (pure: run it with `runInBackground`).
Uint8List exportRideGlb(RideModel m) {
  final data = BytesBuilder(copy: false);
  final views = <Map<String, Object?>>[];
  final accessors = <Map<String, Object?>>[];
  var length = 0;

  int view(Uint8List bytes, {int? target}) {
    final pad = (4 - length % 4) % 4;
    if (pad > 0) {
      data.add(Uint8List(pad));
      length += pad;
    }
    views.add({
      'buffer': 0,
      'byteOffset': length,
      'byteLength': bytes.length,
      'target': ?target,
    });
    data.add(bytes);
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

  Uint8List bytesOf(TypedData d) => Uint8List.fromList(
    d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes),
  );

  final nodes = <Map<String, Object?>>[];
  final meshes = <Map<String, Object?>>[];
  var triangles = 0, vertices = 0;
  for (final p in m.pieces) {
    final mesh = p.mesh;
    final n = mesh.vertexCount;
    if (n == 0 || mesh.indices.isEmpty) continue;
    triangles += mesh.triangleCount;
    vertices += n;
    final b = mesh.bounds;
    final colours = Uint8List(n * 4);
    final cols = mesh.colors;
    for (var i = 0; i < n; i++) {
      final c = cols == null ? 0xFFFFFFFF : cols[i];
      colours[i * 4] = _linear[(c >> 16) & 0xFF];
      colours[i * 4 + 1] = _linear[(c >> 8) & 0xFF];
      colours[i * 4 + 2] = _linear[c & 0xFF];
      colours[i * 4 + 3] = 0xFF;
    }
    final big = n > 65535;
    final indices = big
        ? bytesOf(mesh.indices)
        : bytesOf(Uint16List.fromList(mesh.indices));
    meshes.add({
      'name': p.name,
      'primitives': [
        {
          'attributes': {
            'POSITION': accessor(
              view(bytesOf(mesh.positions), target: _arrayBuffer),
              _float,
              n,
              'VEC3',
              // (As 32-bit floats, so the bounds hold what is stored.)
              min: [for (final v in Float32List.fromList(b.sublist(0, 3))) v],
              max: [for (final v in Float32List.fromList(b.sublist(3, 6))) v],
            ),
            'NORMAL': accessor(
              view(bytesOf(mesh.normals), target: _arrayBuffer),
              _float,
              n,
              'VEC3',
            ),
            'TEXCOORD_0': accessor(
              view(bytesOf(mesh.uvs), target: _arrayBuffer),
              _float,
              n,
              'VEC2',
            ),
            'COLOR_0': accessor(
              view(colours, target: _arrayBuffer),
              _ubyte,
              n,
              'VEC4',
              normalized: true,
            ),
          },
          'indices': accessor(
            view(indices, target: _elementBuffer),
            big ? _uint : _ushort,
            mesh.indices.length,
            'SCALAR',
          ),
          'material': 0,
        },
      ],
    });
    nodes.add({
      'name': p.name,
      'mesh': meshes.length - 1,
      'translation': [
        _round(p.position.x),
        _round(p.position.y),
        _round(p.position.z),
      ],
      if (p.wheel) 'extras': {'wheel': true, 'axis': 'Z'},
    });
  }

  // The page is premultiplied; a PNG is not.
  final page = Uint32List(m.page.length);
  for (var i = 0; i < page.length; i++) {
    final c = m.page[i], a = c >>> 24;
    if (a == 0) continue;
    if (a == 255) {
      page[i] = c;
      continue;
    }
    int un(int v) => math.min(255, (v * 255 / a).round());
    page[i] =
        (a << 24) |
        (un((c >> 16) & 0xFF) << 16) |
        (un((c >> 8) & 0xFF) << 8) |
        un(c & 0xFF);
  }
  final image = view(argbToPng(page, m.pageSize, m.pageSize));
  final ps1 = m.look == FacetLook.ps1;
  final at = m.attach;
  List<double> v3(dynamic v) => [_round(v.x), _round(v.y), _round(v.z)];

  final json = <String, Object?>{
    'asset': {
      'version': '2.0',
      'generator': 'Flutter-apps ride_kit (ride glTF export)',
    },
    'extras': {
      'ride': m.design.name,
      'type': m.design.type,
      'look': m.look.name,
      'units': 'metres',
      'up': '+Y',
      'forward': '+X',
      'triangles': triangles,
      'vertices': vertices,
      'textureSize': m.pageSize,
      'textureFilter': ps1 ? 'nearest' : 'linear',
      'vertexColors': 'COLOR_0 = baked light, sRGB shade decoded to linear',
      'wheelRadius': _round(m.wheelRadius),
      // Where a rider's soles go (a rider faces +Z).
      'frontFoot': v3(at.frontFoot),
      'backFoot': v3(at.backFoot),
      'tailFoot': v3(at.tailFoot),
      'design': m.design.toJson(),
    },
    'extensionsUsed': ['KHR_materials_unlit'],
    'scene': 0,
    'scenes': [
      {
        'name': m.design.name,
        'nodes': [nodes.length],
      },
    ],
    'nodes': [
      ...nodes,
      {
        'name': m.design.name,
        'children': [for (var i = 0; i < nodes.length; i++) i],
      },
    ],
    'meshes': meshes,
    'materials': [
      {
        'name': 'ride',
        'pbrMetallicRoughness': {
          'baseColorTexture': {'index': 0},
          'metallicFactor': 0,
          'roughnessFactor': 1,
        },
        'extensions': {'KHR_materials_unlit': <String, Object?>{}},
        if (m.seeThrough) 'alphaMode': 'BLEND',
        'doubleSided': true,
      },
    ],
    'textures': [
      {'sampler': 0, 'source': 0, 'name': 'ride'},
    ],
    'images': [
      {'name': 'ride', 'mimeType': 'image/png', 'bufferView': image},
    ],
    'samplers': [
      {
        'magFilter': ps1 ? 9728 : 9729,
        'minFilter': ps1 ? 9728 : 9987,
        'wrapS': 33071,
        'wrapT': 33071,
      },
    ],
    'accessors': accessors,
    'bufferViews': views,
    'buffers': [
      {'byteLength': length},
    ],
  };

  final text = utf8.encode(jsonEncode(json));
  final bin = data.toBytes();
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
  return out;
}
