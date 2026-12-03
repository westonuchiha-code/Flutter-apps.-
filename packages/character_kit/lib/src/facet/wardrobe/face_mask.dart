import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';

/// `mask_face_pleated`: a pleated cloth face mask (the face slot, like
/// glasses: on the gear page, in the gear piece, which sorts over the
/// face). A panel from under the eyes to under the chin, bowed out over
/// the nose and mouth, an elastic loop to each ear. Its colours are the
/// frame channels: the cloth (`frame`), its binding (`frame2`).
const _wt = Wt(FJ.head);
const _clothT = TexRect(0, 0, 16, 16), _loopT = TexRect(32, 0, 16, 8);
const _white = 0xFFFFFFFF;

void _build(FacetBuilder b, FacetSpec s) {
  final h = s.head, hh = h.height;
  // Rows, in head heights above the chin: over the bridge of the nose and under the eyes, the jaw (where
  // the face's own facets meet, so the cloth lies along them), under
  // the chin. Columns: the middle, the cheek facets' corners, and most
  // of the way round to the side of the head: the head's own corners,
  // so the panel follows any jaw, chin and width.
  final top = math.max(h.eyeY - 0.5 * h.eyeH - 0.035, 0.2);
  const pad = 0.034;
  // (Clear of the nose, however far it stands out.)
  final nose = math.max(0.05, 0.052 * h.nose + 0.022);
  final rows = [(top, 0.06, nose), (0.14, 0.0, nose), (-0.02, 0.0, 0.012)];
  final grid = <List<int>>[];
  final xs = <List<double>>[];
  for (final (n, (y, lift, bow)) in rows.indexed) {
    // (Under the chin: as wide as the jaw's middle, tucked under.)
    final at = n == 2 ? 0.05 : y;
    final (cheek, side) = faceCorners(s, at);
    final edge = cheek + (side - cheek) * (n == 2 ? 0.3 : 0.9);
    final row = [-edge, -cheek, 0.0, cheek, edge];
    xs.add(row);
    grid.add([
      for (final (k, x) in row.indexed)
        b.vert(
          Vector3(
            // (Off the cheeks sideways as well, where it wraps round.)
            x + (k - 2).sign * (k == 0 || k == 4 ? pad * hh * 0.8 : 0),
            s.chinY + (y + (k == 2 ? lift : 0)) * hh,
            // Off the face by a finger, bowed out over the nose and
            // mouth.
            faceSurface(s, x, at) +
                (pad + (k == 2 ? bow : (k == 1 || k == 3 ? bow * 0.3 : 0))) *
                    hh,
          ),
          _wt,
        ),
    ]);
  }
  final behind = Vector3(0, s.chinY + top * 0.5 * hh, s.headZ);
  for (var r = 0; r + 1 < rows.length; r++) {
    for (var k = 0; k + 1 < 5; k++) {
      double u(int row, int col) =>
          (xs[row][col].abs() / xs[row][4]).clamp(0.0, 1.0).toDouble();
      b.polyFacing(
        [grid[r][k], grid[r][k + 1], grid[r + 1][k + 1], grid[r + 1][k]],
        [
          _clothT.at(u(r, k), r / 2),
          _clothT.at(u(r, k + 1), r / 2),
          _clothT.at(u(r + 1, k + 1), (r + 1) / 2),
          _clothT.at(u(r + 1, k), (r + 1) / 2),
        ],
        behind,
      );
    }
  }
  // The loops: from the panel's side, top and middle, back round the
  // ear, standing clear of the side of the head.
  for (final (k, side) in [(4, 1.0), (0, -1.0)]) {
    final ear = Vector3(
      side * (faceCorners(s, 0.3).$2 + 0.03 * hh),
      s.chinY + (top * 0.8) * hh,
      s.headZ - 0.05 * hh,
    );
    for (final r in [0, 1]) {
      final from = b.pos(grid[r][k]);
      final up = Vector3(0, 0.014 * hh, 0);
      b.polyFacing(
        [
          b.vert(from + up, _wt),
          b.vert(ear + up, _wt),
          b.vert(ear - up, _wt),
          b.vert(from - up, _wt),
        ],
        [_loopT.at(0, 0), _loopT.at(1, 0), _loopT.at(1, 1), _loopT.at(0, 1)],
        Vector3(0, ear.y, ear.z),
      );
    }
  }
}

void _paint(Painter p, FacetSpec s) {
  final c = s.palette;
  final cloth = c.gearColor(ColorChannel.frame, 0xFFF2F4F6);
  final bind = c.gearColor(ColorChannel.frame2, 0xFFC9D2DC);
  final shade = mixColor(shadeColor(cloth, 0.8), c.line, 0.1);
  p.region(Tex.eyewear);
  p.fill(0xFF101014);
  // Half the panel: the middle of the face at the left edge.
  p.region(_clothT);
  p.fill(cloth);
  p.rect(11, 0, 16, 16, shade, opacity: 0.45);
  p.rect(0, 0, 5, 16, mixColor(cloth, _white, 0.5), opacity: 0.5);
  // Three pleats, the binding along the top (a wire in it over the
  // nose) and bottom, the stitched side.
  for (final y in [5.0, 8.4, 11.8]) {
    p.rect(0, y, 16, y + 0.7, shade);
    p.rect(0, y + 0.7, 16, y + 1.3, mixColor(cloth, _white, 0.5), opacity: 0.6);
  }
  p.rect(0, 0, 16, 1.6, bind);
  p.rect(0, 1.6, 6, 2.1, mixColor(bind, _white, 0.6));
  p.rect(0, 14.6, 16, 16, bind);
  p.rect(14.4, 0, 16, 16, bind);
  p.rect(13.6, 1.6, 14.4, 14.6, shade, dither: 0.5);
  // The elastic.
  p.region(_loopT);
  p.fill(mixColor(bind, _white, 0.5));
  p.rect(0, 5, 16, 8, shadeColor(bind, 0.85));
}

/// The barred grin (Owner Art: the stitched skull's teeth) printed
/// across the pleated mask in the `lens` colour, a line along the gum in
/// the binding's.
void _paintGrin(Painter p, FacetSpec s) {
  _paint(p, s);
  final c = s.palette;
  final ink = c.gearColor(ColorChannel.lens, 0xFF16141A);
  final bind = c.gearColor(ColorChannel.frame2, 0xFFC9D2DC);
  p.region(_clothT);
  p.rect(0, 4.2, 12.4, 5, ink);
  p.rect(0, 12.4, 12.4, 13.2, ink);
  for (var x = 0.0; x < 12; x += 2) {
    p.rect(x, 5, x + 1, 12.4, ink);
  }
  p.rect(0, 8.3, 12.4, 9.1, bind);
}

/// Face masks.
const List<AccessoryPart> faceMaskParts = [
  AccessoryPart(
    id: 'mask_face_pleated',
    slot: PartSlot.face,
    label: 'Pleated face mask',
    gear: true,
    build: _build,
    paint: _paint,
    channels: [ColorChannel.frame, ColorChannel.frame2],
    triangles: 24,
    colorways: [
      Colorway('White', {
        ColorChannel.frame: 0xFFF2F4F6,
        ColorChannel.frame2: 0xFFC9D2DC,
      }),
      Colorway('Black', {
        ColorChannel.frame: 0xFF22222A,
        ColorChannel.frame2: 0xFF3A3A44,
      }),
      Colorway('Hot pink, lime binding', {
        ColorChannel.frame: 0xFFFF3E9A,
        ColorChannel.frame2: 0xFFB6FF3A,
      }),
      Colorway('Cobalt, lemon binding', {
        ColorChannel.frame: 0xFF2440D0,
        ColorChannel.frame2: 0xFFF2E03A,
      }),
    ],
  ),
  AccessoryPart(
    id: 'mask_face_grin',
    slot: PartSlot.face,
    label: 'Face mask, barred grin (Owner Art)',
    gear: true,
    build: _build,
    paint: _paintGrin,
    channels: [ColorChannel.frame, ColorChannel.frame2, ColorChannel.lens],
    triangles: 24,
    colorways: [
      Colorway('Bone, gold gum', {
        ColorChannel.frame: 0xFFF4F2EA,
        ColorChannel.frame2: 0xFFE0B43A,
        ColorChannel.lens: 0xFF16141A,
      }),
      Colorway('Candy pink, lime gum', {
        ColorChannel.frame: 0xFFFF9AD0,
        ColorChannel.frame2: 0xFFB8F02A,
        ColorChannel.lens: 0xFF2A1ED0,
      }),
      Colorway('Black, hot pink gum', {
        ColorChannel.frame: 0xFF22222A,
        ColorChannel.frame2: 0xFFFF3E9A,
        ColorChannel.lens: 0xFFF2E03A,
      }),
      Colorway('Ember, crimson bars', {
        ColorChannel.frame: 0xFFFFC83A,
        ColorChannel.frame2: 0xFFFF5A2A,
        ColorChannel.lens: 0xFF7A1420,
      }),
    ],
  ),
];
