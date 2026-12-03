import 'dart:convert';
import 'dart:typed_data';

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_kit/ride_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a ride exports as a .glb with its pieces, texture and design', () {
    for (final look in FacetLook.values) {
      for (final preset in skateboardPresets.take(4)) {
        final model = buildRideModel(preset, look);
        final glb = exportRideGlb(model);
        final bd = ByteData.sublistView(glb);
        expect(bd.getUint32(0, Endian.little), 0x46546C67);
        expect(bd.getUint32(8, Endian.little), glb.length);
        final jsonLen = bd.getUint32(12, Endian.little);
        final json =
            jsonDecode(utf8.decode(glb.sublist(20, 20 + jsonLen))) as Map;
        final nodes = json['nodes'] as List;
        // Every piece, then the root that holds them.
        expect(nodes.length, model.pieces.length + 1);
        expect((nodes.last as Map)['children'], hasLength(model.pieces.length));
        final wheels = nodes.where((n) => (n as Map)['extras'] != null);
        expect(wheels.length, model.pieces.where((p) => p.wheel).length);
        final extras = json['extras'] as Map;
        expect(extras['triangles'], model.triangleCount);
        // The design comes back out of the file.
        final back = ItemDesign.fromJson(extras['design']);
        expect(back.toJson(), preset.toJson());
        // Every accessor stays inside its view, every view in the buffer.
        final views = json['bufferViews'] as List;
        final total = (json['buffers'] as List).first['byteLength'] as int;
        for (final v in views) {
          expect(
            (v['byteOffset'] as int) + (v['byteLength'] as int),
            lessThanOrEqualTo(total),
          );
          expect((v['byteOffset'] as int) % 4, 0);
        }
        expect(
          (json['materials'] as List).first['alphaMode'],
          model.seeThrough ? 'BLEND' : null,
        );
      }
    }
  });

  test('engine3d reads the exported ride back', () async {
    final model = buildRideModel(skateboardPresets.first);
    final node = await loadGltf(exportRideGlb(model), name: 'ride');
    var triangles = 0;
    void walk(Node n) {
      triangles += n.mesh?.triangleCount ?? 0;
      n.children.forEach(walk);
    }

    walk(node);
    expect(triangles, model.triangleCount);
  });
}
