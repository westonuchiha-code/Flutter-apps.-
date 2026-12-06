// Prints, for basic moves (ONLY=ids, FIGURE=Juno|Kei|Bo), the lowest point
// of the skinned mesh through the move and where the ankles are.
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  const figure = String.fromEnvironment('FIGURE', defaultValue: 'Juno');
  const steps = int.fromEnvironment('STEPS', defaultValue: 12);
  test('lowest points', () async {
    final spec = facetBaseSet.firstWhere((s) => s.name == figure);
    final b = await buildFacet(spec);
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    for (final id in only.split(',')) {
      final m = moveById(id)!;
      final clip = buildClip(m, c);
      // ignore: avoid_print
      print('$id on $figure');
      for (var k = 0; k <= steps; k++) {
        restPose(c);
        final t = m.duration * k / steps;
        clip.apply(t);
        updateSkins(b.root);
        var low = Vector3(0, 9, 0);
        for (final n in b.root.children) {
          final mesh = n.mesh;
          if (mesh == null || n.skin == null) continue;
          for (var v = 0; v < mesh.vertexCount; v++) {
            if (mesh.positions[v * 3 + 1] < low.y) {
              low = Vector3(
                mesh.positions[v * 3],
                mesh.positions[v * 3 + 1],
                mesh.positions[v * 3 + 2],
              );
            }
          }
        }
        final j = <String, Vector3>{};
        b.root.visit(Matrix4.identity(), (n, w) {
          if (n.name.isNotEmpty) j[n.name] = w.getTranslation();
        });
        String p(Vector3 v) =>
            '(${v.x.toStringAsFixed(3)} ${v.y.toStringAsFixed(3)} ${v.z.toStringAsFixed(3)})';
        // ignore: avoid_print
        print(
          '  ${t.toStringAsFixed(2)} low ${p(low)} hips ${p(j['hips']!)} '
          'kneeL ${p(j['lowerLegL']!)} ankleL ${p(j['footL']!)} ankleR ${p(j['footR']!)}',
        );
      }
    }
    b.dispose();
  });
}
