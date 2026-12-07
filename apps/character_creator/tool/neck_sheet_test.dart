// Neck sheet: every top worn under every jacket worn open, a close-up of
// the neck from the front, a 3/4 view and the side, on a few base
// characters, in the PS1 look and the clean one; and a measurement of how
// far the top's collar pokes outside the jacket's collar, or the neck
// outside either, so the pairs can be ranked without looking at them all.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/neck_sheet_test.dart --dart-define=OUT=/some/dir
//
// Writes into OUT (a folder): ranking.txt (worst first), worst.png (the
// worst pairs, large) and, unless SHEETS=0, neck_1.png, neck_2.png ... (a
// row is a pair; its columns are each character's views, in each look).
//
// Options (all --dart-define=...):
//   OUT=dir               where the files go (default neck_sheet)
//   TOPS=tee,hoodie       top part ids (default: every top that can be
//                         worn under a jacket)
//   JACKETS=trackJacket   jacket part ids (default: every jacket)
//   PAIRS=top/jacket,...  only these pairs, worst.png in this order (to
//                         compare the same pairs before and after a fix)
//   CAST=Juno,Kei         base characters (the default)
//   LOOKS=ps1,clean       FacetLook names (the default)
//   SHEETS=0              only the ranking and worst.png
//   RANKED=1              the sheets' rows worst first (default: by name)
//   PAGE=40               rows per sheet page
//   CELL=120              a picture's size on the sheets (drawn at twice it)
//   WORST=8               how many pairs go on worst.png
//   CLIP=0.3              the score (cm) from which a pair counts as clipping
//   TWO_TONE=0            the top in the jacket's colours (by default the
//                         top's picture is repainted in amber and cream,
//                         so the two garments can be told apart)
//   FRAME=torso           the whole torso, neck to hips, instead of the
//                         neck (to see a crop top's hem and the midriff)
//   VIEWS=front,3/4       only these views (front, 3/4, side)
//
// The measure, in cm, per pair and character (the score is their sum):
//   out   the most the top's rings stand outside the jacket's rings
//         (width, front or back), from the chest up to the higher of the
//         two collars; the jacket's top ring is taken as the opening above
//         its collar. 0 when the jacket clears the top.
//   rise  how far the top's collar stands above the jacket's collar.
//   nJ    the neck (1.08 x neckR, as built) outside the jacket's collar
//         ring (the jacket inside the neck).
//   nT    the neck outside the top's collar ring.
// packages/character_kit/test/neck_layer_test.dart holds every pair on
// every base body to 0.3 cm with the same measure (and builds each one).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/layer.dart' show torsoOutlineAt;
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _outDir = String.fromEnvironment('OUT', defaultValue: 'neck_sheet');
const _tops = String.fromEnvironment('TOPS');
const _jackets = String.fromEnvironment('JACKETS');
const _pairs = String.fromEnvironment('PAIRS');
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei');
const _looks = String.fromEnvironment('LOOKS', defaultValue: 'ps1,clean');
const _sheets = String.fromEnvironment('SHEETS', defaultValue: '1');
const _ranked = String.fromEnvironment('RANKED', defaultValue: '0');
const _page = int.fromEnvironment('PAGE', defaultValue: 40);
const _cell = int.fromEnvironment('CELL', defaultValue: 120);
const _worstCount = int.fromEnvironment('WORST', defaultValue: 8);
const _clip = String.fromEnvironment('CLIP', defaultValue: '0.3');
const _twoTone = String.fromEnvironment('TWO_TONE', defaultValue: '1');
const _frame = String.fromEnvironment('FRAME', defaultValue: 'neck');
const _viewNames = String.fromEnvironment('VIEWS');

const _gap = 2, _groupGap = 8, _head = 34, _side = 200;
const _bg = 0xFF3A3F47;

// (Name, turn round the character, pitch.)
const _allViews = [
  ('front', 0.0, -0.12),
  ('3/4', 0.75, -0.12),
  ('side', math.pi / 2, -0.12),
];
final _views = [
  for (final v in _allViews)
    if (_viewNames.isEmpty || _viewNames.split(',').contains(v.$1)) v,
];

/// Both measures of one pair on one character, in cm.
class _Score {
  _Score(this.who, this.out, this.rise, this.nJ, this.nT);
  final String who;
  final double out, rise, nJ, nT;
  double get total => out + rise + nJ + nT;
}

CharacterDesign _design(String who, String top, String jacket) {
  final d = facetBaseDesigns.firstWhere((d) => d.name == who);
  return d.copyWith(
    top: top,
    outer: jacket,
    outerOpen: true,
    accessories: {
      for (final e in d.accessories.entries)
        if (e.key != PartSlot.neck) e.key: e.value,
    },
    necklaces: const [],
  );
}

double _pos(double v) => v > 0 ? v : 0;

/// How far the neck and collars of [s] (a top under an open jacket) stand
/// out of each other.
_Score _measure(String who, FacetSpec s) {
  const cm = 100.0; // (metres to cm)
  final top = s.torso.last, shell = s.outer.last;
  var out = 0.0;
  const steps = 24;
  final from = s.chestY, to = math.max(top.y, shell.y);
  for (var i = 0; i <= steps; i++) {
    final y = from + (to - from) * i / steps;
    final t = torsoOutlineAt(s.torso, y) ?? top;
    final j = y > shell.y ? shell : (torsoOutlineAt(s.outer, y) ?? shell);
    out = math.max(
      out,
      math.max(t.w - j.w, math.max(t.front - j.front, t.back - j.back)),
    );
  }
  final rise = _pos(top.y - shell.y);
  final neck = s.neckR * 1.08;
  double least(TorsoRing r) => math.min(r.w, math.min(r.front, r.back));
  return _Score(
    who,
    _pos(out) * cm,
    rise * cm,
    _pos(neck - least(shell)) * cm,
    _pos(neck - least(top)) * cm,
  );
}

/// The neck and collars of [s] from [yaw] / [pitch].
Camera _neckCamera(FacetSpec s, double yaw, double pitch, {double fov = 26}) {
  final hh = s.head.height;
  // (FRAME=torso: from the chin down to the hips.)
  final torso = _frame == 'torso';
  final target = torso
      ? Vector3(0, (s.neckY + s.hipsY) / 2, 0)
      : Vector3(0, s.neckY + hh * 0.05, 0);
  final span = torso ? (s.neckY - s.hipsY) * 1.35 : hh * 1.7;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: pitch, fov: fov);
  cam.position = target - cam.forward * dist;
  return cam;
}

TextPainter _text(String s, double size, {double? maxWidth}) => TextPainter(
  text: TextSpan(
    text: s,
    style: TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      color: const Color(0xFFF2F2F4),
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout(maxWidth: maxWidth ?? double.infinity);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('neck sheet', () async {
    final watch = Stopwatch()..start();
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    final cast = _cast.split(',');
    final looks = [for (final n in _looks.split(',')) FacetLook.named(n)];
    final clipAt = double.parse(_clip);
    final only = _pairs.isEmpty
        ? null
        : [
            for (final p in _pairs.split(','))
              (p.split('/').first, p.split('/').last),
          ];
    final topIds = only != null
        ? {for (final p in only) p.$1}.toList()
        : _tops.isEmpty
        ? [
            for (final p in FacetParts.inSlot(PartSlot.top))
              if (p is TopPart && p.fit != null) p.id,
          ]
        : _tops.split(',');
    final jacketIds = only != null
        ? {for (final p in only) p.$2}.toList()
        : _jackets.isEmpty
        ? [
            for (final p in FacetParts.inSlot(PartSlot.top))
              if (p is TopPart && p.isOuter) p.id,
          ]
        : _jackets.split(',');

    // Measure every pair on every character it fits.
    final pairs = <(String, String)>[];
    final scores = <(String, String), List<_Score>>{};
    final broken = <String, String>{};
    for (final t in topIds) {
      for (final j in jacketIds) {
        if (t == j || (only != null && !only.contains((t, j)))) continue;
        for (final who in cast) {
          final d = _design(who, t, j);
          if (d.validate().isNotEmpty) continue;
          final spec = d.toSpec();
          if (spec.outer.isEmpty) continue;
          (scores[(t, j)] ??= []).add(_measure(who, spec));
          try {
            FacetModel.build(spec, looks.first);
          } catch (e) {
            // (A pair that cannot be built has no picture.)
            broken['$who: $t under $j'] = '$e'.split('\n').first;
          }
        }
        if (scores.containsKey((t, j))) pairs.add((t, j));
      }
    }
    double worstOf((String, String) p) =>
        scores[p]!.map((s) => s.total).reduce(math.max);
    final order = only != null
        ? [
            for (final p in only)
              if (scores.containsKey(p)) p,
          ]
        : ([...pairs]..sort((a, b) => worstOf(b).compareTo(worstOf(a))));
    final clipping = order.where((p) => worstOf(p) > clipAt).length;

    // The ranking.
    String label(String id) => FacetParts.top(id)?.label ?? id;
    final rank = StringBuffer()
      ..writeln(
        'Neck clipping, tops under open jackets: ${pairs.length} pairs '
        '(${cast.join(', ')}), $clipping clip (score > $clipAt cm). Worst '
        'first. Score = out + rise + nJ + nT, in cm (see neck_sheet_test.dart).',
      )
      ..writeln()
      ..writeln(
        '${'#'.padLeft(4)} ${'score'.padLeft(6)}  '
        '${'top'.padRight(26)} ${'jacket'.padRight(26)} per character '
        '(out/rise/nJ/nT)',
      );
    for (final (i, p) in order.indexed) {
      final per = [
        for (final s in scores[p]!)
          '${s.who} ${s.total.toStringAsFixed(2)} '
              '(${s.out.toStringAsFixed(2)}/${s.rise.toStringAsFixed(2)}/'
              '${s.nJ.toStringAsFixed(2)}/${s.nT.toStringAsFixed(2)})',
      ];
      rank.writeln(
        '${'${i + 1}'.padLeft(4)} ${worstOf(p).toStringAsFixed(2).padLeft(6)}  '
        '${label(p.$1).padRight(26)} ${label(p.$2).padRight(26)} '
        '${per.join('  ')}   [${p.$1} / ${p.$2}]',
      );
    }
    if (broken.isNotEmpty) {
      rank
        ..writeln()
        ..writeln('${broken.length} pairs that fail to build (no picture):');
      for (final e in broken.entries) {
        rank.writeln('  ${e.key}  -> ${e.value}');
      }
    }
    final dir = Directory(_outDir)..createSync(recursive: true);
    File('${dir.path}/ranking.txt').writeAsStringSync(rank.toString());

    final r = Renderer();
    final keep = <ui.Image>[];

    /// One picture of [design] in [look] from view [v], [px] pixels.
    bool built(String who, (String, String) p) =>
        !broken.containsKey('$who: ${p.$1} under ${p.$2}');

    Future<ui.Image> shot(
      CharacterDesign design,
      FacetLook look,
      (String, double, double) v,
      int px,
    ) async {
      final model = FacetModel.build(design.toSpec(), look);
      if (_twoTone != '0') {
        // (A jacket worn as the top takes the same colours as the one
        // over it: the top's picture comes from the same character in
        // other colours.)
        final other = FacetModel.build(
          design
              .copyWith(
                colors: {
                  ...design.colors,
                  ColorChannel.outer: 0xFFE8A13A,
                  ColorChannel.trim: 0xFFF2E6C8,
                  ColorChannel.top: 0xFFE8A13A,
                },
              )
              .toSpec(),
          look,
        );
        final side = math.sqrt(model.bodyPage.length).round();
        final k = side ~/ Tex.page;
        const t = Tex.torso;
        for (var y = t.y.round() * k; y < (t.y + t.h).round() * k; y++) {
          for (var x = t.x.round() * k; x < (t.x + t.w).round() * k; x++) {
            model.bodyPage[y * side + x] = other.bodyPage[y * side + x];
          }
        }
      }
      final c = await instantiateFacet(model);
      relaxArms(c);
      final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)..root.add(c.root);
      final pr = ui.PictureRecorder();
      r.paint(
        ui.Canvas(pr),
        ui.Size(px + 0.0, px + 0.0),
        scene,
        _neckCamera(model.spec, v.$2, v.$3),
        look.render.copyWith(fog: false),
      );
      final pic = pr.endRecording();
      final img = await pic.toImage(px, px);
      pic.dispose();
      keep.add(img);
      r.clearCache();
      c.dispose();
      return img;
    }

    // The worst pairs, large: on the worst character, one block per pair.
    {
      final shown = [
        for (final p in order)
          if (scores[p]!.any((s) => built(s.who, p))) p,
      ];
      final n = math.min(_worstCount, shown.length);
      const cols = 2, big = 300, bh = 44;
      final rowsN = (n + cols - 1) ~/ cols;
      final blockW = _views.length * (big + _gap) + _groupGap;
      final w = cols * blockW, h = rowsN * (big + bh + _groupGap);
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec)
        ..drawRect(
          ui.Rect.fromLTWH(0, 0, w + 0.0, h + 0.0),
          ui.Paint()..color = const ui.Color(0xFF1C1F24),
        );
      final look = looks.first;
      for (var i = 0; i < n; i++) {
        final p = shown[i];
        final worst = scores[p]!
            .where((s) => built(s.who, p))
            .reduce((a, b) => a.total >= b.total ? a : b);
        final x = (i % cols) * blockW + 0.0;
        final y = (i ~/ cols) * (big + bh + _groupGap) + 0.0;
        _text(
          '${i + 1}. ${label(p.$1)} under ${label(p.$2)}\n'
          '${worst.who}, ${look.label}: ${worst.total.toStringAsFixed(2)} cm '
          '(out ${worst.out.toStringAsFixed(2)}, rise '
          '${worst.rise.toStringAsFixed(2)}, neck/jacket '
          '${worst.nJ.toStringAsFixed(2)}, neck/top ${worst.nT.toStringAsFixed(2)})',
          13,
          maxWidth: blockW - 6.0,
        ).paint(canvas, ui.Offset(x + 2, y + 2));
        for (final (k, v) in _views.indexed) {
          final img = await shot(
            _design(worst.who, p.$1, p.$2),
            look,
            v,
            big * 2,
          );
          canvas.drawImageRect(
            img,
            ui.Rect.fromLTWH(0, 0, big * 2.0, big * 2.0),
            ui.Rect.fromLTWH(
              x + k * (big + _gap),
              y + bh,
              big + 0.0,
              big + 0.0,
            ),
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
        }
      }
      final pic = rec.endRecording();
      final sheet = await pic.toImage(w, h);
      final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
      File('${dir.path}/worst.png').writeAsBytesSync(png!.buffer.asUint8List());
      sheet.dispose();
      pic.dispose();
    }

    // The sheets of every pair.
    var pages = 0;
    if (_sheets != '0') {
      final rowsAll = _ranked == '1' ? order : ([...pairs]..sort(_byName));
      final stage = _cell * 2;
      final groupW = _views.length * (_cell + _gap) - _gap + _groupGap;
      final groups = [
        for (final who in cast)
          for (final look in looks) (who, look),
      ];
      for (var start = 0; start < rowsAll.length; start += _page) {
        final rows = rowsAll.sublist(
          start,
          math.min(start + _page, rowsAll.length),
        );
        final width = _side + groups.length * groupW;
        final height = _head + rows.length * (_cell + _gap);
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec)
          ..drawRect(
            ui.Rect.fromLTWH(0, 0, width + 0.0, height + 0.0),
            ui.Paint()..color = const ui.Color(0xFF1C1F24),
          );
        for (final (gi, (who, look)) in groups.indexed) {
          _text(
            '$who, ${look.label}: ${_views.map((v) => v.$1).join(' | ')}',
            13,
            maxWidth: groupW - 4.0,
          ).paint(canvas, ui.Offset(_side + gi * groupW + 0.0, 4));
        }
        for (final (j, p) in rows.indexed) {
          final y = (_head + j * (_cell + _gap)).toDouble();
          _text(
            '${label(p.$1)}\nunder ${label(p.$2)}\n'
            '${worstOf(p).toStringAsFixed(2)} cm',
            13,
            maxWidth: _side - 8.0,
          ).paint(canvas, ui.Offset(4, y + 6));
          for (final (gi, (who, look)) in groups.indexed) {
            if (!scores[p]!.any((s) => s.who == who) || !built(who, p)) {
              continue;
            }
            for (final (k, v) in _views.indexed) {
              final img = await shot(_design(who, p.$1, p.$2), look, v, stage);
              canvas.drawImageRect(
                img,
                ui.Rect.fromLTWH(0, 0, stage + 0.0, stage + 0.0),
                ui.Rect.fromLTWH(
                  _side + gi * groupW + k * (_cell + _gap) + 0.0,
                  y,
                  _cell + 0.0,
                  _cell + 0.0,
                ),
                ui.Paint()..filterQuality = ui.FilterQuality.medium,
              );
            }
          }
        }
        final pic = rec.endRecording();
        final sheet = await pic.toImage(width, height);
        final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/neck_${++pages}.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
        sheet.dispose();
        pic.dispose();
      }
    }
    for (final i in keep) {
      i.dispose();
    }
    // ignore: avoid_print
    print(
      '${pairs.length} pairs, $clipping clip; ${cast.length} characters x '
      '${looks.length} looks x ${_views.length} views, $pages sheets -> '
      '${dir.path} (${watch.elapsed.inSeconds} s)',
    );
  }, timeout: const Timeout(Duration(minutes: 90)));
}

int _byName((String, String) a, (String, String) b) {
  final c = a.$2.compareTo(b.$2);
  return c != 0 ? c : a.$1.compareTo(b.$1);
}
