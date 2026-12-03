import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';
import 'package:pixel_kit/pixel_kit.dart' as pk;

import '../body.dart';
import '../layer.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'pixel_font.dart';
import 'print_data.g.dart';

/// Big prints: pictures of their own on the body page (32 x 32 texels on
/// the chest, 40 x 24 on the back; four times finer on the clean page),
/// drawn in `tool/prints` and brought in as data by its
/// `bin/make_print_data.dart`.
///
/// A print is a panel of the torso itself: the top's front (or back) is
/// cut along the panel's edges and the facets inside sample the print's
/// own picture, about two and a half times finer than the torso's.
/// (Nothing lies on anything: there is no depth buffer to sort a decal
/// with.) The panel's ground is the torso picture's own texels from
/// that place (cloth, folds, shading), so only the ink is new.
///
/// Where the pictures go on the 128 x 128 page (see [printPieces]): the
/// page has no free 32 x 32, so the chest print takes the top of
/// [Tex.outer] (free unless a jacket is worn open; then the print is
/// painted into the torso picture at half size, as the small prints are),
/// and the back print goes in the gaps round the socks' picture.
class PrintArt {
  PrintArt._(
    this.id,
    this.label,
    this.kind,
    this.w,
    this.h,
    this.palette,
    this.roles,
    this.ps1,
    this.clean,
  );

  final String id, label;

  /// 'front', 'back', 'crest', or 'tile' (repeated all over a top).
  final String kind;

  /// Size in PS1 texels ([clean] is [cleanScale] times finer).
  final int w, h;
  final List<int> palette;

  /// Per palette colour: i (ink), c (the cloth shows), d (the cloth,
  /// darker), l (the cloth, lighter), k (its own colour, or a dark ink
  /// on pale cloth: white letters that must show on a white jersey).
  final String roles;

  /// Palette indices, 255 where nothing is printed.
  final Uint8List ps1, clean;

  static const cleanScale = 4;

  /// Whether the picture is the same either way round (all but a few
  /// texels of it): one that can go on the back of a jacket, whose
  /// shell is one half and its mirror image.
  late final bool mirrored = () {
    var same = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (ps1[y * w + x] == ps1[y * w + w - 1 - x]) same++;
      }
    }
    return same >= w * h * 0.97;
  }();

  /// The palette index at ([u], [v]) (0..1 across and down), from the
  /// clean picture if [fine].
  int at(double u, double v, bool fine) {
    final k = fine ? cleanScale : 1;
    final x = (u * w * k).floor().clamp(0, w * k - 1),
        y = (v * h * k).floor().clamp(0, h * k - 1);
    return (fine ? clean : ps1)[y * w * k + x];
  }

  /// The colour of palette entry [i] on cloth of the colour [ground].
  /// An all-over tile's `accent` and `under` inks take the garment's
  /// [accent] and [under] where it gives them.
  int colorOn(int i, int ground, {int? accent, int? under}) =>
      switch (roles.codeUnitAt(i)) {
        0x61 => accent ?? palette[i],
        0x75 => under ?? palette[i],
        0x63 => ground,
        0x64 => shadeColor(ground, 0.78),
        0x6C => mixColor(ground, 0xFFFFFFFF, 0.3),
        0x6B => _pale(ground) ? 0xFF16182C : palette[i],
        _ => palette[i],
      };
}

bool _pale(int c) =>
    ((c >> 16) & 255) * 0.3 + ((c >> 8) & 255) * 0.59 + (c & 255) * 0.11 > 153;

Uint8List _unpack(String data, int length) {
  final runs = base64Decode(data);
  final out = Uint8List(length);
  var at = 0;
  for (var i = 0; i + 1 < runs.length; i += 2) {
    out.fillRange(at, at + runs[i], runs[i + 1]);
    at += runs[i];
  }
  return out;
}

final _arts = <String, PrintArt>{};

/// The big print called [id], if there is one.
PrintArt? printArt(String? id) {
  final d = printData[id];
  if (d == null) return null;
  const k = PrintArt.cleanScale;
  return _arts[id!] ??= PrintArt._(
    id,
    d.$1,
    d.$2,
    d.$3,
    d.$4,
    d.$5,
    d.$6,
    _unpack(d.$7, d.$3 * d.$4),
    _unpack(d.$8, d.$3 * d.$4 * k * k),
  );
}

/// The print [id] if it is one for a panel (not an all-over tile).
PrintArt? _panelArt(String? id) {
  final a = printArt(id);
  return a == null || a.kind == 'tile' || a.kind == 'sleeve' ? null : a;
}

/// The all-over print [s] wears, if any: a tile (32 x 32 texels of the
/// top's own pictures, repeating) laid over the whole top, sleeves too.
PrintArt? allOverArtOf(FacetSpec s) {
  final a = printArt(s.allOver);
  return a == null || a.kind != 'tile' ? null : a;
}

/// The print down the sleeves of [s], if any (kind `sleeve`: 12 x 32).
PrintArt? sleeveArtOf(FacetSpec s) {
  final a = printArt(s.sleevePrint);
  return a == null || a.kind != 'sleeve' ? null : a;
}

/// Every sleeve print's id.
List<String> get sleevePrintIds => [
  for (final e in printData.entries)
    if (e.value.$2 == 'sleeve') e.key,
];

/// Paints the sleeve print of [s] (if it wears one) down the outside of
/// the sleeve's picture (the current region), its top at the row [top],
/// one texel of it per texel of the picture, on cloth of the colour
/// [ground]. Under the folds, like every print. The two arms share this
/// picture, one of them mirrored: the print is drawn to read the right
/// way round on one sleeve and is backwards on the other (there is no
/// room on the page for a second sleeve). Returns whether it did.
bool paintSleevePrint(Painter p, FacetSpec s, double top, int ground) {
  final art = sleeveArtOf(s);
  if (art == null) return false;
  final fine = p.scale > 1;
  final x0 = (Tex.armFront - 0.25) * p.w - art.w / 2;
  p.plotEach(x0, top, x0 + art.w, top + art.h, (x, y) {
    final u = (x - x0) / art.w, v = (y - top) / art.h;
    if (u < 0 || u >= 1 || v < 0 || v >= 1) return null;
    final i = art.at(u, v, fine);
    return i == 255 ? null : art.colorOn(i, ground);
  });
  return true;
}

/// Every all-over tile's id.
List<String> get allOverIds => [
  for (final e in printData.entries)
    if (e.value.$2 == 'tile') e.key,
];

/// The cloth's own measure of the current region's picture (the torso's
/// if [torso], else a sleeve's): where a point of the picture is round
/// the garment and down it, in spans (a span: about nine tenths of the
/// torso's length), and how many spans go round ([round]: a whole
/// number, so a pattern that repeats every span joins up).
({(double, double) Function(double x, double y) at, int round}) clothMeasure(
  Painter p,
  FacetSpec s, {
  required bool torso,
}) {
  final w = p.w, h = p.h;
  if (!torso) return (at: (x, y) => (x / w, y / (w * 0.82)), round: 1);
  const n = Tex.torsoSides;
  final rows = torsoRows(s), rings = s.torso;
  final unit = (s.neckY - s.hipsY) * 0.9;
  // How far round each corner is (0..1) at a height, and the way round.
  (List<double>, double) round(double y) {
    final r =
        torsoOutlineAt(rings, y) ??
        (y > rings.last.y ? rings.last : rings.first);
    final pts = ringPoints(
      Vector3(0, y, r.z),
      n,
      r.w,
      r.front,
      r.back,
      square: r.square,
    );
    final cum = [0.0];
    for (var k = 0; k < n; k++) {
      cum.add(cum.last + (pts[(k + 1) % n] - pts[k]).length);
    }
    return ([for (final c in cum) c / cum.last], cum.last);
  }

  final count = math.max(2, (round(s.chestY).$2 / unit).round());
  final span = round(s.chestY).$2 / count;
  final top = rings.last.y;
  final cache = <int, (List<double>, double)>{};
  return (
    at: (x, y) {
      final key = (y * 16).floor();
      final (cum, wy) = cache[key] ??= () {
        // The height this row of the picture is at.
        final v = y / h;
        var wy = v <= rows.last ? rings.last.y : rings.first.y;
        for (var i = 0; i + 1 < rows.length; i++) {
          final a = rows[i + 1], b = rows[i];
          if (b - a > 1e-9 && v >= a && v <= b) {
            wy =
                rings[i + 1].y +
                (rings[i].y - rings[i + 1].y) * (v - a) / (b - a);
            break;
          }
        }
        return (round(wy).$1, wy);
      }();
      final q = (x / w * n).clamp(0.0, n - 1e-9);
      final k = q.floor();
      final along = cum[k] + (cum[k + 1] - cum[k]) * (q - k);
      // (The picture runs from the figure's left to its right.)
      return (-along * count, (top - wy) / span);
    },
    round: count,
  );
}

/// Lays the all-over print of [s] (if it wears one) over the rows [y0]
/// to [y1] of the current region, on cloth of the colour [ground]. It
/// goes on before the folds and shading, which then fall across it, and
/// a chest or back print lies over it (their panels take these texels
/// as their ground). Returns whether it did.
///
/// On the torso's picture ([torso]) the tile is laid by the cloth's own
/// measure, not the picture's: the picture gives each of the torso's
/// eight sides the same eight texels, so the wide flat chest has far
/// fewer across than the narrow sides, and a tile laid texel for texel
/// came out three times too wide there. Each texel takes the tile's
/// commonest ink under it. A whole number of tiles goes round, so there
/// is no seam; writing reads the right way round. On the chest that
/// leaves about ten texels across at PS1 size: motifs become blots
/// there, as a busy print does at that distance. On the arm's picture
/// one tile goes round the sleeve. A tile's `accent` and `under` inks take
/// [accent] and [under] if given (a knit's other yarns).
bool paintAllOver(
  Painter p,
  FacetSpec s,
  double y0,
  double y1,
  int ground, {
  bool torso = false,
  int? accent,
  int? under,
}) {
  final art = allOverArtOf(s);
  if (art == null) return false;
  final w = p.w;
  final at = clothMeasure(p, s, torso: torso).at;
  // The inks under each pixel: the commonest, if they cover enough of it.
  final m = p.scale > 1 ? 2 : 4;
  final step = 1 / (p.scale * m);
  final counts = <int, int>{};
  p.plotEach(0, y0, w, y1, (x, y) {
    counts.clear();
    var ink = 0;
    for (var j = 0; j < m; j++) {
      for (var i = 0; i < m; i++) {
        final (u, v) = at(
          x + (i - (m - 1) / 2) * step,
          y + (j - (m - 1) / 2) * step,
        );
        final c = art.at(u - u.floorToDouble(), v - v.floorToDouble(), true);
        if (c == 255) continue;
        ink++;
        counts[c] = (counts[c] ?? 0) + 1;
      }
    }
    if (ink * 5 < m * m * 2) return null;
    var best = 255, most = 0;
    counts.forEach((c, k) {
      if (k > most) {
        most = k;
        best = c;
      }
    });
    return art.colorOn(best, ground, accent: accent, under: under);
  });
  return true;
}

/// Prints made when the character is built: a team word on the chest
/// (`word:COMETS`, `word:RIVER RATS`: one or two lines) and a jersey's
/// back, the wearer's name over a big number ([jerseyBack]).
const wordPrint = 'word:', jerseyBack = 'name_number';

/// The print id of a painting of the owner's own (kept in the design's
/// `art`, under [ownChestArt] or [ownBackArt]).
const ownPrint = 'own', ownChestArt = 'chest', ownBackArt = 'back';

/// The size (PS1 texels) of the chest and back prints' pictures: what
/// a painting of one's own is painted at.
const chestPrintSize = (32, 32), backPrintSize = (40, 24);

/// The chest print [s] wears, if any: a drawn one, a team word, or a
/// painting of its own (none if it has no painting).
PrintArt? frontArtOf(FacetSpec s) {
  final id = s.print;
  if (id == ownPrint) return _ownArt(s.art[ownChestArt], 'front');
  if (id == null || !id.startsWith(wordPrint)) return _panelArt(id);
  final (fill, edge) = _teamInks(s);
  return _made('$id $fill $edge', () => _wordArt(id, fill, edge));
}

/// The back print [s] wears, if any: a drawn one, or its name and
/// number ([FacetSpec.backName], or its own name; [FacetSpec.number], or
/// the number its chest print ends in).
PrintArt? backArtOf(FacetSpec s) {
  if (s.backPrint == ownPrint) return _ownArt(s.art[ownBackArt], 'back');
  if (s.backPrint != jerseyBack) return _panelArt(s.backPrint);
  final name = pixelText(s.backName ?? s.name);
  final number = pixelText(
    s.number ?? RegExp(r'(\d+)$').firstMatch(s.print ?? '')?.group(1) ?? '0',
  );
  final (fill, edge) = _teamInks(s);
  return _made(
    'back $name $number $fill $edge',
    () => _backArt(name, number, fill, edge),
  );
}

/// Letters that show on the top of [s]: white with the accent round
/// them, or on pale cloth the accent with the under colour.
(int, int) _teamInks(FacetSpec s) {
  final c = s.palette;
  final t = c.top;
  final lum =
      (((t >> 16) & 255) * 0.3 + ((t >> 8) & 255) * 0.59 + (t & 255) * 0.11) /
      255;
  return lum > 0.6 ? (c.accent, c.under) : (0xFFF8F6EE, c.accent);
}

final _ownFronts = Expando<PrintArt>('own chest print'),
    _ownBacks = Expando<PrintArt>('own back print');

/// The most colours a painting keeps as a print (more are merged).
const ownPrintColors = 48;

/// [art] as a print of [kind] at the print's own size (stretched to it,
/// as it was painted at it): its own colours, the commonest kept if it
/// has more than [ownPrintColors]; half-clear paint is clear. Null for
/// no painting, or a blank one. The clean page has the same texels,
/// each [PrintArt.cleanScale] times as big: a painting is pixel art.
PrintArt? _ownArt(pk.PaintedArt? art, String kind) {
  if (art == null) return null;
  final cache = kind == 'back' ? _ownBacks : _ownFronts;
  final cached = cache[art];
  if (cached != null) return cached;
  final (w, h) = kind == 'back' ? backPrintSize : chestPrintSize;
  final px = art.resized(w, h, stretch: true).pixels;
  final seen = <int>{};
  for (final c in px) {
    if (pk.alphaOf(c) >= 128) seen.add(c | 0xFF000000);
  }
  if (seen.isEmpty) return null;
  final palette = seen.length <= ownPrintColors
      ? seen.toList()
      : pk.medianCut(px, ownPrintColors);
  final index = <int, int>{};
  int nearest(int c) => index[c] ??= () {
    var best = 0, bestD = 1 << 62;
    for (var i = 0; i < palette.length; i++) {
      final d = pk.colorDistance(c, palette[i]);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }();
  const k = PrintArt.cleanScale;
  final lo = Uint8List(w * h);
  for (var i = 0; i < lo.length; i++) {
    final c = px[i];
    lo[i] = pk.alphaOf(c) < 128 ? 255 : nearest(c | 0xFF000000);
  }
  final hi = Uint8List(w * h * k * k);
  for (var y = 0; y < h * k; y++) {
    for (var x = 0; x < w * k; x++) {
      hi[y * w * k + x] = lo[(y ~/ k) * w + x ~/ k];
    }
  }
  final out = PrintArt._(
    ownPrint,
    'Your own',
    kind,
    w,
    h,
    palette,
    'i' * palette.length,
    lo,
    hi,
  );
  cache[art] = out;
  return out;
}

final _madeArts = <String, PrintArt>{};
PrintArt _made(String key, PrintArt Function() make) {
  if (_madeArts.length > 64) _madeArts.clear();
  return _madeArts[key] ??= make();
}

/// A picture from layers of dots, back to front: each [w] x [h], with
/// its palette index, the index of an outline round it (or -1) and how
/// wide that is at PS1 size and on the clean page.
PrintArt _layered(
  String id,
  String kind,
  int w,
  int h,
  List<int> palette,
  String roles,
  List<(Bitmap, int, int, int, int)> layers,
) {
  const k = PrintArt.cleanScale;
  final lo = Uint8List(w * h)..fillRange(0, w * h, 255);
  final hi = Uint8List(w * h * k * k)..fillRange(0, w * h * k * k, 255);
  void lay(Uint8List out, Bitmap b, int index) {
    for (var i = 0; i < b.d.length; i++) {
      if (b.d[i] != 0) out[i] = index;
    }
  }

  for (final (b, fill, edge, edgeLo, edgeHi) in layers) {
    final fine = b.doubled().doubled();
    if (edge >= 0 && edgeLo > 0) lay(lo, b.grown(edgeLo), edge);
    if (edge >= 0 && edgeHi > 0) lay(hi, fine.grown(edgeHi), edge);
    lay(lo, b, fill);
    lay(hi, fine, fill);
  }
  return PrintArt._(id, id, kind, w, h, palette, roles, lo, hi);
}

/// A line of [text] as wide as [room] allows: bold if it fits, cut
/// short if even plain letters do not.
(List<(Bitmap, int)>, int) _fitted(String text, int room) {
  var t = text;
  while (true) {
    for (final bold in [true, false]) {
      final l = pixelLine(t, bold: bold);
      if (l.$2 <= room) return l;
    }
    t = t.substring(0, t.length - 1);
  }
}

PrintArt _wordArt(String id, int fill, int edge) {
  const w = 32, h = 32;
  final words = pixelText(id.substring(wordPrint.length)).split(' ')
    ..removeWhere((e) => e.isEmpty);
  final lines = words.length <= 1
      ? words
      : [words.first, words.sublist(1).join(' ')];
  final letters = Bitmap(w, h), line = Bitmap(w, h);
  var y = lines.length > 1 ? 5 : 10;
  var x0 = w, x1 = 0;
  for (final t in lines) {
    final (glyphs, width) = _fitted(t, w - 2);
    final left = (w - width) ~/ 2;
    for (final (g, x) in glyphs) {
      letters.stamp(g, left + x, y);
    }
    x0 = left < x0 ? left : x0;
    x1 = left + width > x1 ? left + width : x1;
    y += 10;
  }
  // A swoosh under the word, thinning to its tail.
  for (var x = x0 + 1; x < x1; x++) {
    line.d[y * w + x] = 1;
    if (x < x0 + (x1 - x0) * 0.6) line.d[(y + 1) * w + x] = 1;
  }
  return _layered(
    id,
    'front',
    w,
    h,
    [fill, edge, 0xFF101018],
    'iid',
    [(line, 1, -1, 0, 0), (letters, 0, 2, 0, 1)],
  );
}

PrintArt _backArt(String name, String number, int fill, int edge) {
  const w = 40, h = 24;
  final letters = Bitmap(w, h), digits = Bitmap(w, h);
  if (name.isNotEmpty) {
    final (glyphs, width) = _fitted(name, w);
    final left = (w - width) ~/ 2;
    for (final (g, x) in glyphs) {
      // A shallow arch: the ends a dot lower.
      final mid = (left + x + g.w / 2 - w / 2).abs();
      letters.stamp(g, left + x, mid > w * 0.3 ? 1 : 0);
    }
  }
  var n = number;
  if (n.length > 3) n = n.substring(0, 3);
  final (glyphs, width) = pixelLine(n, bold: true);
  final left = (w - width * 2) ~/ 2;
  for (final (g, x) in glyphs) {
    digits.stamp(g, left + x * 2, 9, k: 2);
  }
  return _layered(
    jerseyBack,
    'back',
    w,
    h,
    [fill, edge, 0xFF101018],
    'iid',
    [(digits, 0, 1, 1, 3), (letters, 0, 2, 0, 1)],
  );
}

/// The back print of [s] if it is one a jacket can wear on its own back:
/// a drawn back print that is the same either way round
/// ([PrintArt.mirrored]).
PrintArt? jacketBackArtOf(FacetSpec s) {
  final a = s.backPrint == ownPrint ? backArtOf(s) : _panelArt(s.backPrint);
  return a != null && a.kind == 'back' && a.mirrored ? a : null;
}

/// Every big print's id (chest prints and crests, then back prints).
List<String> get printArtIds => [
  for (final e in printData.entries)
    if (!const ['back', 'tile', 'sleeve'].contains(e.value.$2)) e.key,
  for (final e in printData.entries)
    if (e.value.$2 == 'back') e.key,
];

/// Where a top takes its big prints: heights from the chest joint in
/// torso lengths (hips to neck), half widths as a share of the garment's
/// own half width there.
class PrintPlacement {
  const PrintPlacement({
    this.frontY = -0.19,
    this.frontHalf = 0.6,
    this.backY = 0.03,
    this.backHalf = 0.66,
    this.defaultBack,
  });
  final double frontY, frontHalf, backY, backHalf;

  /// The back print it has unless the design names one (a jersey:
  /// [jerseyBack]).
  final String? defaultBack;
}

/// Part of a print's picture ([sx], [sy], [sw] x [sh] texels of it) and
/// where it is on the body page.
typedef PrintPiece = ({int sx, int sy, int sw, int sh, TexRect at});

/// Whether [s] wears a top that shows big prints as panels (a jacket
/// worn open over it needs the page room: the chest print is then
/// painted small, and the back is covered).
bool printPanels(FacetSpec s) =>
    FacetParts.topOf(s)?.prints != null && s.outer.isEmpty;

/// The page room of the print on the front ([back]: on the back) of
/// [s]: its picture in as few pieces as fit.
List<PrintPiece> printPieces(FacetSpec s, {required bool back}) {
  if (!back) {
    return const [(sx: 0, sy: 0, sw: 32, sh: 32, at: TexRect(0, 88, 32, 32))];
  }
  // Without socks of their own their picture's room is free too.
  if (s.sockPart == null) {
    return const [
      (sx: 0, sy: 0, sw: 32, sh: 24, at: TexRect(32, 104, 32, 24)),
      (sx: 32, sy: 0, sw: 8, sh: 24, at: TexRect(120, 40, 8, 24)),
    ];
  }
  return const [
    (sx: 0, sy: 0, sw: 16, sh: 24, at: TexRect(48, 104, 16, 24)),
    (sx: 16, sy: 0, sw: 8, sh: 24, at: TexRect(120, 40, 8, 24)),
    (sx: 24, sy: 0, sw: 16, sh: 12, at: TexRect(32, 116, 16, 12)),
    (sx: 24, sy: 12, sw: 16, sh: 8, at: TexRect(0, 120, 16, 8)),
    (sx: 24, sy: 20, sw: 16, sh: 4, at: TexRect(16, 120, 16, 4)),
  ];
}

/// A panel on the torso: its middle height, half width and half height
/// (metres), and which way it faces.
class _Panel {
  _Panel(this.s, this.art, this.back, PrintPlacement at) {
    final u = s.neckY - s.hipsY;
    cy = s.chestY + (back ? at.backY : at.frontY) * u;
    final r = torsoOutlineAt(s.torso, cy) ?? s.torso.last;
    final edge = _ring(r, cy);
    hw = math.min(r.w * (back ? at.backHalf : at.frontHalf), edge.$2.x * 0.96);
    hh = hw * art.h / art.w;
    // (Clear of the hem and whatever is sewn along it, on short bodies;
    // and, first of all, of the collar.)
    var hem = s.hipsY;
    for (var i = 1; i < s.torso.length; i++) {
      if ((s.torso[i].y - s.torso[i - 1].y).abs() < 0.012) hem = s.torso[i].y;
    }
    if (!back && cy - hh < hem + 0.16 * u) cy = hem + 0.16 * u + hh;
    final top = s.torso.last.y - (back ? 0.1 : 0.17) * u;
    if (cy + hh > top) cy = top - hh;
  }
  final FacetSpec s;
  final PrintArt art;
  final bool back;
  late double cy, hw, hh;

  /// The corner of the flat plane and the side's point at [y], and the
  /// ring there.
  (Vector3, Vector3) _ring(TorsoRing r, double y) {
    final pts = ringPoints(
      Vector3(0, y, r.z),
      Tex.torsoSides,
      r.w,
      r.front,
      r.back,
      square: r.square,
    );
    return back ? (pts[0], pts[1]) : (pts[3], pts[2]);
  }

  (Vector3, Vector3) cornerAt(double y) =>
      _ring(torsoOutlineAt(s.torso, y) ?? s.torso.last, y);

  /// Where the print's ([u], [v]) (0..1, as it reads) is on the figure.
  /// (Read from the front, left to right runs from the figure's right
  /// to its left; from behind, the other way.)
  (double, double) place(double u, double v) =>
      ((back ? 1 - 2 * u : 2 * u - 1) * hw, cy + hh - v * 2 * hh);

  /// The four corners of [r]'s ring the panel's side of the torso runs
  /// through, in the torso picture's order.
  List<Vector3> line(TorsoRing r) {
    final pts = ringPoints(
      Vector3(0, r.y, r.z),
      Tex.torsoSides,
      r.w,
      r.front,
      r.back,
      square: r.square,
    );
    return back
        ? [pts[6], pts[7], pts[0], pts[1]]
        : [pts[2], pts[3], pts[4], pts[5]];
  }

  /// How far along [line] the figure's [x] is: 0..1 the first slanted
  /// side, 1..2 the flat one, 2..3 the other slanted side.
  double along(List<Vector3> l, double x) {
    // (The front's line runs from the figure's left to its right.)
    final q = back ? x : -x;
    final cx = math.max(l[2].x.abs(), 1e-6), edge = l[3].x.abs();
    if (q.abs() <= cx) return 1 + (q + cx) / (2 * cx);
    final t = edge - cx < 1e-9
        ? 0.0
        : ((q.abs() - cx) / (edge - cx)).clamp(0.0, 1.0);
    return q < 0 ? 1 - t : 2 + t;
  }

  /// The torso picture's column (0..1) at [sigma] along the line
  /// ([after]: on the side after a corner, not before it).
  double torsoU(double sigma, {bool after = false}) {
    const n = Tex.torsoSides;
    if (!back) return (2 + sigma) / n;
    return sigma > 2 || (sigma == 2 && after)
        ? (sigma - 2) / n
        : (6 + sigma) / n;
  }

  late final _rows = torsoRows(s);

  /// The torso picture's row (0..1) at the height [y].
  double torsoV(double y) {
    final rings = s.torso;
    // (Where a hem doubles back over the seat, the outer cloth.)
    double? v;
    var widest = 0.0;
    for (var i = 0; i + 1 < rings.length; i++) {
      final lo = rings[i], hi = rings[i + 1];
      if (hi.y - lo.y < 1e-9 || y < lo.y || y > hi.y) continue;
      final t = (y - lo.y) / (hi.y - lo.y);
      final wide = lo.w + (hi.w - lo.w) * t;
      if (wide > widest) {
        widest = wide;
        v = _rows[i] + (_rows[i + 1] - _rows[i]) * t;
      }
    }
    return v ?? (y > rings.last.y ? _rows.last : _rows.first);
  }

  /// The texel of the print's picture for ([u], [v]) of it, in [piece].
  (double, double) texel(PrintPiece piece, double u, double v) {
    const inset = 0.3;
    final fu = ((u * art.w - piece.sx) / piece.sw).clamp(0.0, 1.0),
        fv = ((v * art.h - piece.sy) / piece.sh).clamp(0.0, 1.0);
    return (
      piece.at.x + inset + fu * (piece.at.w - 2 * inset),
      piece.at.y + inset + fv * (piece.at.h - 2 * inset),
    );
  }
}

List<_Panel> _panels(FacetSpec s) {
  final at = FacetParts.topOf(s)?.prints;
  if (at == null || !printPanels(s)) return const [];
  final front = frontArtOf(s), back = backArtOf(s);
  return [
    if (front != null) _Panel(s, front, false, at),
    if (back != null) _Panel(s, back, true, at),
  ];
}

/// A print panel as a cut in the torso: the heights it needs rings at,
/// the sides of the torso it takes over between them, and their facets.
class PrintCut {
  PrintCut._(this._p, this._pieces) {
    final (_, top) = _p.place(0, 0);
    final (_, bottom) = _p.place(1, 1);
    ys = {
      top,
      bottom,
      for (final q in _pieces) ...[
        _p.place(0, q.sy / _p.art.h).$2,
        _p.place(0, (q.sy + q.sh) / _p.art.h).$2,
      ],
    }.toList()..sort();
    final us = {
      0.0,
      1.0,
      for (final q in _pieces) ...[q.sx / _p.art.w, (q.sx + q.sw) / _p.art.w],
    };
    // Where the cuts fall along the torso's line at the panel's middle:
    // they stay on those sides of its corners at every height.
    final mid = _p.line(torsoOutlineAt(_p.s.torso, _p.cy) ?? _p.s.torso.last);
    _xs = [for (final u in us) _p.place(u, 0).$1];
    _ref = [for (final x in _xs) _p.along(mid, x)];
  }
  final _Panel _p;
  final List<PrintPiece> _pieces;

  /// The heights the torso is cut at, bottom to top.
  late final List<double> ys;
  late final List<double> _xs, _ref;

  /// Whether the torso's band between [lo] and [hi] is inside the panel.
  bool band(TorsoRing lo, TorsoRing hi) =>
      hi.y - lo.y > 1e-6 && lo.y >= ys.first - 2e-4 && hi.y <= ys.last + 2e-4;

  /// Whether it takes over [side] of the torso's tube.
  bool side(int side) =>
      _p.back ? side == 6 || side == 7 || side == 0 : side >= 2 && side <= 4;

  /// Builds the band between the rings [lo] and [hi] (their texture rows
  /// [v0], [v1]) on the panel's side of the torso.
  void build(FacetBuilder b, TorsoRing lo, TorsoRing hi, double v0, double v1) {
    final p = _p;
    // Points along the line, per ring: its corners and the cuts.
    final order = [
      (0.0, -1),
      (1.0, -1),
      (2.0, -1),
      (3.0, -1),
      for (var i = 0; i < _ref.length; i++) (_ref[i], i),
    ]..sort((a, c) => a.$1.compareTo(c.$1));
    List<(Vector3, double)> row(TorsoRing r) {
      final l = p.line(r);
      return [
        for (final (ref, cut) in order)
          () {
            var sg = ref;
            if (cut >= 0) {
              // (On the same side of the corners as at the middle.)
              final part = ref.floor().clamp(0, 2);
              sg = p
                  .along(l, _xs[cut])
                  .clamp(part.toDouble(), part + 1.0)
                  .toDouble();
            }
            final i = sg.floor().clamp(0, 2);
            return (l[i] + (l[i + 1] - l[i]) * (sg - i), sg);
          }(),
      ];
    }

    final w0 = torsoWeight(p.s, lo.y), w1 = torsoWeight(p.s, hi.y);
    final r0 = row(lo), r1 = row(hi);
    final i0 = [for (final (q, _) in r0) b.vert(q, w0)];
    final i1 = [for (final (q, _) in r1) b.vert(q, w1)];
    final inside = Vector3(0, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2);
    double pu(double x) => (((p.back ? -x : x) / p.hw + 1) / 2).clamp(0.0, 1.0);
    double pv(double y) => ((p.cy + p.hh - y) / (2 * p.hh)).clamp(0.0, 1.0);
    for (var k = 0; k + 1 < order.length; k++) {
      final midRef = (order[k].$1 + order[k + 1].$1) / 2;
      if (order[k + 1].$1 - order[k].$1 < 1e-9) continue;
      // Is this stretch inside the panel, and in which piece?
      final um =
              (pu(r0[k].$1.x) +
                  pu(r0[k + 1].$1.x) +
                  pu(r1[k].$1.x) +
                  pu(r1[k + 1].$1.x)) /
              4,
          vm = (pv(lo.y) + pv(hi.y)) / 2;
      final lowRef = _ref.reduce(math.min), highRef = _ref.reduce(math.max);
      PrintPiece? piece;
      if (midRef > lowRef && midRef < highRef) {
        for (final q in _pieces) {
          if (um * p.art.w >= q.sx &&
              um * p.art.w <= q.sx + q.sw &&
              vm * p.art.h >= q.sy &&
              vm * p.art.h <= q.sy + q.sh) {
            piece = q;
          }
        }
      }
      final corners = [
        (i0[k + 1], r0[k + 1], lo.y, v0, true),
        (i0[k], r0[k], lo.y, v0, false),
        (i1[k], r1[k], hi.y, v1, false),
        (i1[k + 1], r1[k + 1], hi.y, v1, true),
      ];
      final idx = <int>[];
      final tx = <(double, double)>[];
      for (final (n, (i, (pos, sg), y, v, far)) in corners.indexed) {
        final prev = corners[(n + 3) % 4].$2.$1;
        if ((pos - prev).length2 < 1e-10) continue;
        idx.add(i);
        tx.add(
          piece != null
              ? p.texel(piece, pu(pos.x), pv(y))
              : Tex.torso.at(p.torsoU(sg, after: !far), v),
        );
      }
      if (idx.length >= 3) b.polyFacing(idx, tx, inside);
    }
  }
}

/// The print panels [s] wears, as cuts in its torso.
List<PrintCut> printCuts(FacetSpec s) => [
  for (final p in _panels(s)) PrintCut._(p, printPieces(s, back: p.back)),
];

/// Paints the print panels' pictures (after the torso's own: they take
/// its texels as their ground).
void paintPrints(Painter p, FacetSpec s) {
  final n = p.pixels, k = p.scale;
  for (final panel in _panels(s)) {
    final art = panel.art;
    for (final piece in printPieces(s, back: panel.back)) {
      final r = piece.at;
      final px0 = (r.x * k).round(), py0 = (r.y * k).round();
      final pw = (r.w * k).round(), ph = (r.h * k).round();
      for (var y = 0; y < ph; y++) {
        for (var x = 0; x < pw; x++) {
          final u = (piece.sx + (x + 0.5) / k) / art.w,
              v = (piece.sy + (y + 0.5) / k) / art.h;
          final (wx, wy) = panel.place(u, v);
          final sg = panel.along(
            panel.line(torsoOutlineAt(s.torso, wy) ?? s.torso.last),
            wx,
          );
          final tu = panel.torsoU(sg) % 1, tv = panel.torsoV(wy);
          final gx = ((Tex.torso.x + tu * Tex.torso.w) * k).floor().clamp(
            0,
            n - 1,
          );
          final gy = ((Tex.torso.y + tv * Tex.torso.h) * k).floor().clamp(
            0,
            n - 1,
          );
          final ground = p.px[gy * n + gx];
          final i = art.at(u, v, k > 1);
          p.px[(py0 + y) * n + px0 + x] = i == 255
              ? ground
              : art.colorOn(i, ground);
        }
      }
    }
  }
}

/// Paints [art] small, straight into the torso picture (the current
/// region), [w] texels wide about ([cx], [cy]), on cloth of the colour
/// [ground]: what is left of a big print under an open jacket. (The
/// torso picture runs from the figure's left to its right across the
/// chest: it is drawn mirrored, to read the right way round.)
void paintPrintSmall(
  Painter p,
  PrintArt art,
  double cx,
  double cy,
  int ground, {
  double w = 16,
}) {
  final h = w * art.h / art.w;
  final fine = p.scale > 1;
  final src = fine ? PrintArt.cleanScale : 1;
  // Source pixels per pixel painted, each way: the commonest wins (thin
  // lines survive better than by skipping).
  final step = math.max(1, (art.w * src / (w * p.scale)).round());
  final count = <int, int>{};
  int? pick(double x, double y) {
    final u = 1 - (x - (cx - w / 2)) / w, v = (y - (cy - h / 2)) / h;
    if (u < 0 || u >= 1 || v < 0 || v >= 1) return null;
    final sx = (u * art.w * src).floor() ~/ step * step,
        sy = (v * art.h * src).floor() ~/ step * step;
    count.clear();
    for (var j = 0; j < step; j++) {
      for (var i = 0; i < step; i++) {
        final c = art.at(
          (sx + i + 0.5) / (art.w * src),
          (sy + j + 0.5) / (art.h * src),
          fine,
        );
        count[c] = (count[c] ?? 0) + (c == 255 ? 2 : 3);
      }
    }
    var best = 255, most = 0;
    count.forEach((c, m) {
      if (m > most) {
        most = m;
        best = c;
      }
    });
    return best == 255 ? null : art.colorOn(best, ground);
  }

  p.plotEach(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2, pick);
}
