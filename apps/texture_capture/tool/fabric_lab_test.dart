// Fabric Lab: photos of cloth -> texture tiles four ways, with sheets.
//
//   FABRIC_LIST=photos.txt FABRIC_SPECS=tool/fabric_specs.json \
//   FABRIC_OUT=/some/dir flutter test tool/fabric_lab_test.dart
//
// FABRIC_LIST: one photo path per line. FABRIC_SPECS: JSON list of
// {photo (index into the list), name, kind, crop [cx, cy, side, rot] as
// fractions of the photo width, ...}. Photos without a spec get a centre
// crop and the generic "brushed" redraw, so new photos can simply be
// appended to the list and tuned afterwards.
//
// Writes <out>/sheet_A_direct.png, sheet_B_redraw.png, sheet_C_collage.png,
// sheet_D_colourways.png, sheet_D_garments.png, sheet_overview.png and
// <out>/tiles/<name>_<approach>_<size>[_c4].png (c4 = 4-bit PS1 CLUT).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:texture_capture/src/engine/fabric_lab.dart';
import 'package:texture_capture/src/engine/fabric_sheets.dart';
import 'package:texture_capture/src/engine/formats.dart';
import 'package:texture_capture/src/engine/pic.dart';

void main() {
  final env = Platform.environment;
  final list = env['FABRIC_LIST'];
  test('fabric lab', timeout: Timeout.none, () {
    if (list == null) return;
    final out = env['FABRIC_OUT'] ?? Directory.systemTemp.path;
    final photos = File(list)
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty)
        .toList();
    final specs = <FabricSpec>[
      if (env['FABRIC_SPECS'] != null)
        for (final j in jsonDecode(
          File(env['FABRIC_SPECS']!).readAsStringSync(),
        ) as List)
          FabricSpec.fromJson((j as Map).cast<String, Object?>()),
    ];
    final used = {for (final s in specs) s.photo};
    for (var i = 0; i < photos.length; i++) {
      if (!used.contains(i)) {
        specs.add(
          FabricSpec(
            photo: i,
            name: 'photo_${i.toString().padLeft(2, '0')}',
            kind: 'brushed',
            cx: 0.5,
            cy: 0.28,
            side: 0.3,
          ),
        );
      }
    }
    final fabrics = <Fabric>[];
    for (var i = 0; i < photos.length; i++) {
      final mine = specs.where((s) => s.photo == i).toList();
      if (mine.isEmpty) continue;
      final photo = decodePhoto(File(photos[i]).readAsBytesSync());
      for (final s in mine) {
        fabrics.add(Fabric.build(photo, s));
      }
    }
    Directory('$out/tiles').createSync(recursive: true);
    run(fabrics, out);
  });
}

void saveTile(String out, String name, Pic p) =>
    File('$out/tiles/$name.png').writeAsBytesSync(encodePng(p));

const _rowH = 176;
final _tee = Garment.tee(), _trousers = Garment.trousers();

/// Draws tee + trousers at 1:1 and the tee at 4× at (x, y); returns width.
int garments(
  Sheet s,
  Pic tile,
  int x,
  int y, {
  bool panel = false,
  bool zoom = true,
}) {
  final tee = dress(_tee, tile, panel: panel),
      tr = dress(_trousers, tile, panel: panel);
  s.blit(tee, x, y + 4);
  s.blit(tr, x + 50, y + 4);
  if (zoom) s.blit(tee, x, y + 60, k: 3);
  return 50 + 30;
}

void run(List<Fabric> fabrics, String out) {
  final byName = {for (final f in fabrics) f.name: f};
  const cw = 1140;
  final rows = (fabrics.length + 1) ~/ 2;
  final h = rows * _rowH + 70;

  Sheet make(String title, String sub) {
    final s = Sheet(cw * 2 + 20, h);
    s.text(title, 14, 8, big: true);
    s.text(sub, 14, 38);
    return s;
  }

  String label(Fabric f) => f.name;

  // ---- tiles for every fabric, every approach ----
  final aT = <String, Map<String, Pic>>{}, bT = <String, Map<String, Pic>>{};
  for (final f in fabrics) {
    final a = <String, Pic>{}, b = <String, Pic>{};
    for (final n in [32, 64]) {
      a['$n'] = f.direct(n, format: direct15);
      a['${n}c4'] = f.direct(n, format: clut4ps1, dither: true);
      b['$n'] = f.redraw(n);
      b['${n}c4'] = f.redraw(n, format: clut4ps1);
    }
    a['128'] = f.direct(128);
    b['128'] = f.redraw(128);
    a['256'] = f.direct(256);
    aT[f.name] = a;
    bT[f.name] = b;
    for (final e in a.entries) {
      saveTile(out, '${f.name}_A_${e.key.replaceFirst('c4', '_c4')}', e.value);
    }
    for (final e in b.entries) {
      saveTile(out, '${f.name}_B_${e.key.replaceFirst('c4', '_c4')}', e.value);
    }
  }

  // ---- A and B sheets ----
  for (final approach in ['A', 'B']) {
    final tiles = approach == 'A' ? aT : bT;
    final s = make(
      approach == 'A'
          ? 'A  Direct from the photo'
          : 'B  Redrawn as pixel art (palette + weave from the photo)',
      approach == 'A'
          ? 'crop | 32px 15-bit x3 | 32px 4-bit CLUT x3 | 64px 15-bit x2 | 64px 4-bit x2 | clean 128 (4x of 32) | tee + trousers at 1:1 (texel = pixel), tee 3x'
          : 'crop | 32px x3 | its 5-colour palette | 64px x2 | 64px 4-bit x2 | clean 128 (4x of 32, smooth) | tee + trousers at 1:1, tee 3x',
    );
    for (var i = 0; i < fabrics.length; i++) {
      final f = fabrics[i], t = tiles[f.name]!;
      final x0 = 10 + (i % 2) * cw, y0 = 66 + (i ~/ 2) * _rowH;
      s.fillRect(x0 - 4, y0 - 2, cw - 6, _rowH - 4, 0xFF262930);
      s.text(label(f), x0, y0 + 2);
      s.text(f.spec.kind, x0, y0 + 20, color: 0xFF9AA0AA);
      var x = x0 + 150;
      s.blit(resizeTile(f.master, 96, 96), x, y0 + 4);
      x += 104;
      s.blit(t['32']!, x, y0 + 4, k: 3);
      x += 100;
      if (approach == 'A') {
        s.blit(t['32c4']!, x, y0 + 4, k: 3);
      } else {
        s.swatches(f.ramp, x, y0 + 4, 19, 96);
      }
      x += 100;
      s.blit(t['64']!, x, y0 + 4, k: 2);
      x += 132;
      s.blit(t['64c4']!, x, y0 + 4, k: 2);
      x += 132;
      s.blit(t['128']!, x, y0 + 4);
      x += 136;
      garments(s, t['32']!, x, y0 + 2);
    }
    File('$out/sheet_$approach${approach == 'A' ? '_direct' : '_redraw'}.png')
        .writeAsBytesSync(encodePng(s.pic));
  }

  // ---- D: colourways ----
  final dS = Sheet(1240, fabrics.length * _rowH + 70);
  dS.text('D  Colourways', 14, 8, big: true);
  dS.text(
    'left 4: redrawn (B) original + 3 colourways; right 4: direct (A) original + 3 colourways; 64px tiles shown 2x. Grey/black fabrics go through a colour gradient, coloured ones rotate hue.',
    14,
    38,
  );
  final dG = Sheet(1240, fabrics.length * 150 + 60);
  dG.text(
    'D  Colourways on garments (redrawn tiles, 1:1 and tee 3x)',
    14,
    8,
    big: true,
  );
  for (var i = 0; i < fabrics.length; i++) {
    final f = fabrics[i];
    final x0 = 10, y0 = 66 + i * _rowH;
    dS.fillRect(x0 - 4, y0 - 2, 1230, _rowH - 4, 0xFF262930);
    dS.text(label(f), x0, y0 + 2);
    final gy = 56 + i * 150;
    dG.text(label(f), 10, gy + 2);
    var x = x0 + 120;
    var gx = 160;
    for (final (src, big) in [(bT[f.name]!, true), (aT[f.name]!, false)]) {
      final set = <Colourway?>[null, ...colourways];
      for (final c in set) {
        final t64 = c == null ? src['64']! : recolor(src['64']!, c);
        final t32 = c == null ? src['32']! : recolor(src['32']!, c);
        dS.blit(t64, x, y0 + 4, k: 2);
        dS.blit(t32, x + 4, y0 + 136, k: 1);
        x += 132 + (c == colourways.last ? 12 : 0);
        final tag = (big ? 'B' : 'A');
        final nm = c?.name ?? 'orig';
        if (c != null) {
          saveTile(out, '${f.name}_D_${nm}_${tag}_64', t64);
          saveTile(out, '${f.name}_D_${nm}_${tag}_32', t32);
        }
        if (big) {
          dG.text(nm, gx, gy + 2, color: 0xFF9AA0AA);
          dG.blit(dress(_tee, t32), gx, gy + 24);
          dG.blit(dress(_trousers, t32), gx + 50, gy + 24);
          dG.blit(dress(_tee, t32), gx + 84, gy + 24, k: 3);
          gx += 270;
        }
      }
    }
  }
  File('$out/sheet_D_colourways.png').writeAsBytesSync(encodePng(dS.pic));
  File('$out/sheet_D_garments.png').writeAsBytesSync(encodePng(dG.pic));

  // ---- C: collages (made of B tiles and of A tiles) ----
  final avail = collages
      .where((c) => c.needs.every(byName.containsKey))
      .toList();
  final cS = Sheet(1600, avail.length * _rowH + 70);
  cS.text('C  Collage: fabrics combined into new materials', 14, 8, big: true);
  cS.text(
    'redrawn materials: 32 x3 | 64 x2 | 128 clean || photo materials: 32 x3 | 64 x2 | 128 clean || tee + trousers 1:1 (redrawn 32), tee 3x',
    14,
    38,
  );
  for (var i = 0; i < avail.length; i++) {
    final c = avail[i];
    final y0 = 66 + i * _rowH;
    cS.fillRect(6, y0 - 2, 1588, _rowH - 4, 0xFF262930);
    cS.text(c.name, 12, y0 + 2);
    final words = c.note.split(' ');
    var line = '', ly = y0 + 22;
    for (final w in words) {
      if ((line.length + w.length) > 24) {
        cS.text(line, 12, ly, color: 0xFF9AA0AA);
        ly += 16;
        line = '';
      }
      line = '$line$w ';
    }
    cS.text(line, 12, ly, color: 0xFF9AA0AA);
    Pic mk(bool photo, int n) => c.build(
      n,
      (nm) => photo
          ? (n >= 128
                ? byName[nm]!.direct(n)
                : byName[nm]!.direct(n, format: direct15))
          : byName[nm]!.redraw(n),
      (nm) => byName[nm]!.ramp,
    );
    var x = 190;
    final panel =
        c.name.contains('seam') ||
        c.name.contains('stripe') ||
        c.name.contains('collar') ||
        c.name.contains('patch') ||
        c.name.contains('stitch');
    for (final photo in [false, true]) {
      final t32 = mk(photo, 32), t64 = mk(photo, 64), t128 = mk(photo, 128);
      final tag = photo ? 'C_photo' : 'C';
      saveTile(out, 'collage_${c.name}_${tag}_32', t32);
      saveTile(out, 'collage_${c.name}_${tag}_64', t64);
      saveTile(out, 'collage_${c.name}_${tag}_128', t128);
      cS.blit(t32, x, y0 + 4, k: 3);
      x += 100;
      cS.blit(t64, x, y0 + 4, k: 2);
      x += 134;
      cS.blit(t128, x, y0 + 4);
      x += 136;
      if (!photo) {
        final t = mk(false, 32);
        garments(cS, t, 190 + 2 * 370, y0 + 2, panel: panel);
      }
    }
  }
  File('$out/sheet_C_collage.png').writeAsBytesSync(encodePng(cS.pic));

  // ---- overview ----
  final oS = Sheet(1500, rows * 112 + 70);
  oS.text('Fabric overview', 14, 8, big: true);
  oS.text(
    'per fabric: photo crop | A direct 32 | B redrawn 32 | A direct 64 | B redrawn 64 | B colourways (rust, sea, plum) 32 | tee at 1:1 (B / A)',
    14,
    38,
  );
  for (var i = 0; i < fabrics.length; i++) {
    final f = fabrics[i];
    final x0 = 8 + (i % 2) * 746, y0 = 62 + (i ~/ 2) * 112;
    oS.fillRect(x0 - 2, y0 - 2, 740, 108, 0xFF262930);
    oS.text(label(f), x0 + 2, y0 + 2);
    oS.text(f.spec.kind, x0 + 2, y0 + 20, color: 0xFF9AA0AA);
    var x = x0 + 126;
    oS.blit(resizeTile(f.master, 96, 96), x, y0 + 4);
    x += 100;
    oS.blit(aT[f.name]!['32']!, x, y0 + 4, k: 3);
    x += 100;
    oS.blit(bT[f.name]!['32']!, x, y0 + 4, k: 3);
    x += 100;
    oS.blit(aT[f.name]!['64']!, x, y0 + 4, k: 1);
    x += 68;
    oS.blit(bT[f.name]!['64']!, x, y0 + 4, k: 1);
    x += 68;
    for (final c in colourways) {
      oS.blit(recolor(bT[f.name]!['32']!, c), x, y0 + 4, k: 1);
      x += 34;
    }
    final tb = dress(_tee, bT[f.name]!['32']!),
        ta = dress(_tee, aT[f.name]!['32']!);
    oS.blit(tb, x + 4, y0 + 4);
    oS.blit(ta, x + 4, y0 + 52);
  }
  File('$out/sheet_overview.png').writeAsBytesSync(encodePng(oS.pic));
}
