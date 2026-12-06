// The export standard (apps/character_creator/EXPORTS.md): what other
// games and tools can count on in a character's .glb. Change that file
// with this test.
import 'dart:convert';
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _json(Uint8List glb) {
  final bd = ByteData.sublistView(glb);
  expect(bd.getUint32(0, Endian.little), 0x46546C67, reason: 'glTF magic');
  expect(bd.getUint32(4, Endian.little), 2, reason: 'glTF 2');
  final len = bd.getUint32(12, Endian.little);
  return jsonDecode(utf8.decode(glb.sublist(20, 20 + len)))
      as Map<String, Object?>;
}

void main() {
  test('a character .glb keeps the export standard', () {
    expect(facetJoints, [
      'hips', 'spine', 'chest', 'neck', 'head', //
      'upperArmL', 'lowerArmL', 'handL', 'upperArmR', 'lowerArmR', 'handR',
      'upperLegL', 'lowerLegL', 'footL', 'upperLegR', 'lowerLegR', 'footR',
    ]);
    for (final spec in facetBaseSet) {
      for (final look in FacetLook.values) {
        final model = FacetModel.build(spec, look);
        final json = _json(exportFacetGlb(model));
        final why = '${spec.name} ${look.name}';
        expect((json['asset'] as Map)['version'], '2.0');
        final extras = json['extras'] as Map;
        expect(extras['units'], 'metres', reason: why);
        expect(extras['up'], '+Y', reason: why);
        expect(extras['forward'], '+Z', reason: why);
        expect(extras['look'], look.name, reason: why);
        expect(extras['joints'], facetJoints, reason: why);
        expect(extras['faceMaterial'], 'face', reason: why);
        expect(extras['animationFps'], 30, reason: why);
        expect(
          extras['textureFilter'],
          // Unfiltered pixels up to 720; filtered for 1080 and Clean.
          {FacetLook.r1080, FacetLook.clean}.contains(look)
              ? 'linear'
              : 'nearest',
          reason: why,
        );
        expect(extras['height'] as num, inInclusiveRange(1.0, 2.2));
        for (final k in [
          'character',
          'hipsY',
          'triangles',
          'vertices',
          'bodyTextureSize',
          'faceTextureSize',
          'vertexColors',
        ]) {
          expect(extras.containsKey(k), isTrue, reason: '$why: $k');
        }
        expect(json['extensionsUsed'], contains('KHR_materials_unlit'));

        final nodes = (json['nodes'] as List).cast<Map>();
        final names = [for (final n in nodes) n['name']];
        // The root, then the joints by name, hips on top.
        expect(names.sublist(1, 1 + facetJoints.length), facetJoints);
        // Under the root: the hips, then the mesh nodes.
        final top = (nodes.first['children'] as List).cast<int>();
        expect(top.first, 1, reason: '$why: hips on top');
        for (final i in top.skip(1)) {
          expect(nodes[i]['mesh'], isNotNull, reason: why);
        }
        final skins = json['skins'] as List;
        expect(skins, hasLength(1));
        for (final n in nodes.where((n) => n['mesh'] != null)) {
          expect(n['skin'], 0, reason: '$why: ${n['name']} skinned');
          expect(n['name'] as String, startsWith('mesh_'));
        }
        final materials = [
          for (final m in json['materials'] as List) (m as Map)['name'],
        ];
        expect(materials, containsAll(['body', 'face', 'hair']), reason: why);
        expect(json['animations'], isNull, reason: '$why: no clips');
      }
    }
  });
}
