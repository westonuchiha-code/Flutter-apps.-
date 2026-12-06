// Trousers over shoes: the renderer sorts triangles and has no depth
// buffer, so a hem passing through a shoe shows as shards of one poking
// out of the other, worst when the ankle bends in a dance. The hem is
// laid over the shoe instead (`ankle.dart`); this keeps it there.
import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/ankle.dart';
import 'package:character_kit/src/facet/ankle_check.dart';
import 'package:character_kit/src/facet/mesh.dart' show FJ, ringPoints;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

/// Trousers that come down onto the shoes.
const _trousers = [
  'baggyPants', 'jeans_baggy_wide', 'pants_cargo_baggy', //
  'jeans_flared', 'overalls_denim_baggy', 'pants_parachute_shiny',
];

/// Low, puffy, tall and booted.
const _shoes = [
  'skate', 'platform', 'shoe_skate_puffy', 'shoe_sneaker_white_chunky', //
  'shoe_platform_hi_quilted', 'shoe_work_boot_timber',
];

/// The rings of a left leg of [s] as they are before the shoe moves them.
(List<double>, List<List<Vector3>>) _legRings(FacetSpec s) => (
  [for (final r in s.leg) r.t],
  [
    for (final r in s.leg)
      ringPoints(
        Vector3(
          s.legX + s.stance * (r.t / 2).clamp(0.0, 1.0) + r.x,
          r.t <= 1
              ? s.legTopY - r.t * (s.legTopY - s.kneeY)
              : s.kneeY - (r.t - 1) * (s.kneeY - s.ankleY),
          r.z,
        ),
        Tex.legSides,
        r.rx,
        r.rz,
        r.rz,
      ),
  ],
);

/// The ankles bent as the dances bend them: toes down and up, a foot
/// turned and rolled, the knee bent over it.
void _bend(FacetCharacter c, int pose) {
  c.restPose();
  Quaternion q(double x, double y, double z) =>
      Quaternion.axisAngle(Vector3(0, 1, 0), y) *
      Quaternion.axisAngle(Vector3(1, 0, 0), x) *
      Quaternion.axisAngle(Vector3(0, 0, 1), z);
  final (foot, knee) = [
    (q(0.6, 0, 0), 0.0),
    (q(-0.5, 0, 0), 0.7),
    (q(0.35, 0.4, 0.2), 0.4),
  ][pose];
  for (final n in ['L', 'R']) {
    c.joints['foot$n']!.rotation = foot;
    c.joints['lowerLeg$n']!.rotation = q(knee, 0, 0);
    c.joints['upperLeg$n']!.rotation = q(-knee * 0.6, 0, 0);
  }
}

void main() {
  final pairs = [
    for (final base in [junoDesign, keiDesign])
      for (final b in _trousers)
        for (final s in _shoes)
          if (base.copyWith(bottom: b, shoes: s).validate().isEmpty)
            base.copyWith(bottom: b, shoes: s),
  ];

  test('no point of a trouser leg is inside the shoe', () {
    expect(pairs.length, greaterThan(40));
    for (final d in pairs) {
      final s = d.toSpec();
      final form = ShoeForm.of(s);
      final (ts, rings) = _legRings(s);
      drapeOverShoe(s, ts, rings);
      for (final (i, ring) in rings.indexed) {
        if (ts[i] < drapeFrom) continue;
        // (The inside of a hem, a narrower ring at the same place, is
        // out of sight and goes where the hem goes.)
        final lining = [i - 1, i + 1].any(
          (j) =>
              j >= 0 &&
              j < rings.length &&
              (ts[i] - ts[j]).abs() <= 0.03 &&
              s.leg[i].rx < s.leg[j].rx,
        );
        if (lining) continue;
        // (A ring that goes into the collar or fills it is the shoe's.)
        if (s.leg[i].rx <= narrowLeg * s.footW / 2 &&
            ring.every((v) => form.fills(v, s.footX))) {
          continue;
        }
        for (final v in ring) {
          final out = Vector3(v.x - s.footX, 0, v.z);
          final inside =
              form.above(v) != null &&
              out.length > 1e-6 &&
              form.beyond(v, out.normalized()) != null;
          expect(
            inside,
            isFalse,
            reason: '${d.name} ${d.bottom} over ${d.shoes}: ring ${ts[i]}',
          );
        }
      }
    }
  });

  test('a hem on a shoe follows the foot and is drawn over it', () {
    final d = keiDesign.copyWith(
      bottom: 'jeans_baggy_wide',
      shoes: 'shoe_skate_puffy',
    );
    final model = FacetModel.build(d.toSpec());
    final hem = model.parts['hem'];
    expect(hem, isNotNull);
    var onFoot = 0;
    for (var i = 0; i * 4 < hem!.joints.length; i++) {
      for (var k = 0; k < 2; k++) {
        final j = hem.joints[i * 4 + k];
        if ((j == FJ.footL || j == FJ.mirror(FJ.footL)) &&
            hem.weights[i * 4 + k] > 0.5) {
          onFoot++;
        }
      }
    }
    expect(onFoot, greaterThan(20));
    expect(hemBias, greaterThan(0));
  });

  test('legs that end above the shoes are as they were', () {
    for (final d in [
      junoDesign,
      boDesign,
      junoDesign.copyWith(bottom: 'shorts_skater_baggy'),
      junoDesign.copyWith(bottom: 'skirt_pleated_mini'),
    ]) {
      final s = d.toSpec();
      expect(FacetModel.build(s).parts['hem'], isNull, reason: d.bottom);
      final (ts, rings) = _legRings(s);
      final was = [
        for (final r in rings) [for (final p in r) p.clone()],
      ];
      final shares = drapeOverShoe(s, ts, rings);
      for (final (i, ring) in rings.indexed) {
        for (final (k, p) in ring.indexed) {
          expect((p - was[i][k]).length, lessThan(1e-9), reason: d.bottom);
          expect(shares[i][k], lessThan(hemOnShoe), reason: d.bottom);
        }
      }
    }
  });

  test('bent ankles: less of the shoe cuts through the trousers', () async {
    var total = 0.0, jeans = 0.0;
    var n = 0, jeansN = 0;
    for (final d in pairs) {
      final c = await buildFacet(d.toSpec());
      var sum = 0.0;
      for (var pose = 0; pose < 3; pose++) {
        _bend(c, pose);
        sum += hemShoeCrossing(c) / 3;
      }
      c.dispose();
      total += sum;
      n++;
      if (d.bottom.startsWith('jeans')) {
        jeans += sum;
        jeansN++;
      }
    }
    // Metres of cut per character (both feet, the three bends' mean).
    // Before the hems were laid over the shoes: 1.21 over every pair,
    // 1.72 for the wide and the flared jeans; now about 0.84 and 0.72.
    // (What is left is mostly a collar standing inside a cuff that lies
    // on it, and the hem's sides coming down past the shoe's edge: both
    // drawn as cloth over shoe, `hemBias`.)
    expect(total / n, lessThan(0.98));
    expect(jeans / jeansN, lessThan(0.9));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
