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
  // Rows, in head heights above the chin: under the eyes (higher over
  // the nose), across the mouth, under the chin.
  final top = h.eyeY - 0.5 * h.eyeH - 0.035;
  final rows = [(top, 0.03, 0.0), (top * 0.5, 0.0, 0.03), (0.005, 0.0, -0.045)];
  const cols = [-1.0, -0.5, 0.0, 0.5, 1.0];
  final grid = <List<int>>[];
  // (As wide as the cheeks at every row, narrower under the chin.)
  final cheek = headOutline(s, top * 0.8).$1;
  for (final (n, (y, lift, bow)) in rows.indexed) {
    final front = headOutline(s, y).$2;
    final w = cheek * (n == 2 ? 0.7 : 1);
    grid.add([
      for (final f in cols)
        b.vert(
          Vector3(
            f * w * 0.9,
            s.chinY + (y + lift * (1 - f.abs())) * hh,
            // Out from the face, bowed over the nose and mouth, wrapped
            // back to the cheeks.
            front +
                (0.03 + (0.05 + bow) * (1 - f.abs())) * hh -
                f.abs() * w * 0.5,
          ),
          _wt,
        ),
    ]);
  }
  final behind = Vector3(0, s.chinY + top * 0.5 * hh, s.headZ);
  for (var r = 0; r + 1 < rows.length; r++) {
    for (var k = 0; k + 1 < cols.length; k++) {
      b.polyFacing(
        [grid[r][k], grid[r][k + 1], grid[r + 1][k + 1], grid[r + 1][k]],
        [
          _clothT.at(cols[k].abs(), r / 2),
          _clothT.at(cols[k + 1].abs(), r / 2),
          _clothT.at(cols[k + 1].abs(), (r + 1) / 2),
          _clothT.at(cols[k].abs(), (r + 1) / 2),
        ],
        behind,
      );
    }
  }
  // The loops: from the panel's side, top and middle, back to the ear.
  for (final (k, side) in [(cols.length - 1, 1.0), (0, -1.0)]) {
    final ear = Vector3(
      side * (headOutline(s, 0.46).$1 + 0.014 * hh),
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
];
