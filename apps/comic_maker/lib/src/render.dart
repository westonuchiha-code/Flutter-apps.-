/// Draws pages in pure Dart (so export and finished previews run in a
/// background isolate). Order inside a panel: background, sprites, the
/// finish (a video_kit effect over the art), the palette lock, then the
/// lettering and the border on top, so words stay crisp and gutters stay
/// one plain colour (what comic readers look for).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';
import 'package:video_kit/video_kit.dart';

import 'balloon.dart';
import 'glyphs.dart';
import 'layout.dart';
import 'model.dart';
import 'painted.dart';

/// Effects offered as finishes: the video_kit machines and signals that
/// make sense on a still picture (no motion-only ones).
const finishIds = [
  'gbcam',
  'lcd',
  'zx',
  'c64',
  'atari',
  'teletext',
  'artifact',
  'ntsc',
  'vhs',
  'antenna',
  'interlace',
  'pxl2000',
  'jpeg',
];

List<VideoEffect> finishEffects() {
  final all = {for (final e in allEffects()) e.id: e};
  return [for (final id in finishIds) ?all[id]];
}

VideoEffect? _effect(Finish f) {
  for (final e in allEffects()) {
    if (e.id == f.effect) {
      e.values.addAll(f.values);
      return e;
    }
  }
  return null;
}

/// Snaps colours to a palette, remembering answers.
class _Snap {
  _Snap(this.palette);
  final Palette? palette;
  final _memo = <int, int>{};
  int call(int c) {
    final p = palette;
    if (p == null || p.colors.isEmpty) return c;
    return _memo[c] ??= p.nearest(c | 0xFF000000);
  }
}

GlyphFont _font(Map<String, GlyphFont> fonts, String id) =>
    fonts[id] ?? fonts.values.firstOrNull ?? boxFont();

void _blit(
  Uint32List dst,
  int dw,
  int dh,
  Art art,
  int frame,
  int x0,
  int y0,
  int scale, {
  bool flipX = false,
  bool flipY = false,
  bool tile = false,
}) {
  final src = art.frames[frame % art.frames.length];
  final sw = art.width, sh = art.height;
  final s = scale.clamp(1, 16);
  final fw = sw * s, fh = sh * s;
  if (fw <= 0 || fh <= 0) return;
  final ys = tile ? 0 : y0.clamp(0, dh),
      ye = tile ? dh : (y0 + fh).clamp(0, dh);
  final xs = tile ? 0 : x0.clamp(0, dw),
      xe = tile ? dw : (x0 + fw).clamp(0, dw);
  for (var y = ys; y < ye; y++) {
    var ly = (y - y0) % fh;
    if (ly < 0) ly += fh;
    var sy = ly ~/ s;
    if (flipY) sy = sh - 1 - sy;
    for (var x = xs; x < xe; x++) {
      var lx = (x - x0) % fw;
      if (lx < 0) lx += fw;
      var sx = lx ~/ s;
      if (flipX) sx = sw - 1 - sx;
      final c = src[sy * sw + sx];
      final a = c >>> 24;
      if (a == 0) continue;
      final i = y * dw + x;
      dst[i] = a == 255 ? c : blendOver(dst[i], c);
    }
  }
}

/// The panel's art (background and sprites), [w]×[h].
Uint32List renderPanelArt(Comic comic, Panel p, int w, int h) {
  final px = Uint32List(w * h)
    ..fillRange(0, w * h, p.background.color | 0xFF000000);
  final bg = p.background;
  final bgArt = bg.asset == null ? null : comic.library[bg.asset];
  if (bg.kind != BackgroundKind.color && bgArt != null) {
    _blit(px, w, h, bgArt, 0, bg.dx, bg.dy, bg.scale, tile: bg.tile);
  }
  for (final s in p.sprites) {
    final art = comic.library[s.asset];
    if (art == null) continue;
    _blit(
      px,
      w,
      h,
      art,
      s.frame,
      s.x,
      s.y,
      s.scale,
      flipX: s.flipX,
      flipY: s.flipY,
    );
  }
  final paint = p.paint;
  if (paint != null) {
    for (var y = 0; y < math.min(h, paint.h); y++) {
      for (var x = 0; x < math.min(w, paint.w); x++) {
        final c = paint.pixels[y * paint.w + x];
        final a = c >>> 24;
        if (a == 0) continue;
        final i = y * w + x;
        px[i] = a == 255 ? c : blendOver(px[i], c);
      }
    }
  }
  return px;
}

/// One finished panel picture: art, finish, palette lock, lettering, border.
Uint32List renderPanel(
  Comic comic,
  Panel p,
  int w,
  int h,
  Map<String, GlyphFont> fonts, {
  bool finished = true,
  BorderArt? border,
  int seed = 0,
}) {
  var px = renderPanelArt(comic, p, w, h);
  final f = comic.finish;
  if (finished && f != null) {
    final e = _effect(f);
    if (e != null) {
      final out = runEffect(e, VideoFrame(w, h, px), 0);
      px = Uint32List.fromList(out.resized(w, h).pixels);
    }
  }
  final snap = _Snap(finished ? comic.palette : null);
  if (snap.palette != null) {
    px = comic.dither
        ? reduceToPalette(px, w, snap.palette!, dither: true)
        : Uint32List.fromList([for (final c in px) snap(c)]);
  }
  for (final l in p.letters) {
    final font = _font(fonts, l.font);
    final colours = Lettering(
      kind: l.kind,
      text: l.text,
      cx: l.cx,
      cy: l.cy,
      tx: l.tx,
      ty: l.ty,
      font: l.font,
      size: l.size,
      wrap: l.wrap,
      textColor: snap(l.textColor),
      fill: snap(l.fill),
      outline: snap(l.outline),
      painted: l.painted,
      paintWidth: l.paintWidth,
      echo: l.echo,
      echoColor: snap(l.echoColor),
      doodle: l.doodle,
      doodleColor: snap(l.doodleColor),
      doodleScale: l.doodleScale,
    );
    drawLettering(px, w, h, colours, font);
  }
  final b = comic.border.clamp(0, (w < h ? w : h) ~/ 2);
  if (border != null) {
    paintBorder(
      px,
      w,
      h,
      border,
      snap(comic.borderColor),
      snap(border.echoColor),
      seed,
    );
  } else if (b > 0) {
    final c = snap(comic.borderColor);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (x < b || y < b || x >= w - b || y >= h - b) px[y * w + x] = c;
      }
    }
  }
  return px;
}

/// The whole page ([Comic.width]×[Comic.height]).
Uint32List renderPage(
  Comic comic,
  int index,
  Map<String, GlyphFont> fonts, {
  bool finished = true,
}) {
  final page = comic.pages[index];
  final w = comic.width, h = comic.height;
  final snap = _Snap(finished ? comic.palette : null);
  final out = Uint32List(w * h)
    ..fillRange(0, w * h, snap(comic.gutterColor) | 0xFF000000);
  final geo = pageGeometry(page.layout, w, h, comic.gutter);
  for (var i = 0; i < geo.panels.length && i < page.panels.length; i++) {
    final r = geo.panels[i];
    final px = renderPanel(
      comic,
      page.panels[i],
      r.w,
      r.h,
      fonts,
      finished: finished,
      border: effectiveBorder(page, page.panels[i]),
      seed: index * 13 + i,
    );
    for (var y = 0; y < r.h; y++) {
      out.setRange((r.y + y) * w + r.x, (r.y + y) * w + r.x + r.w, px, y * r.w);
    }
  }
  return out;
}

/// Nearest-neighbour enlargement by a whole number.
Uint32List scaleUp(Uint32List px, int w, int h, int s) {
  if (s <= 1) return px;
  final out = Uint32List(w * s * h * s);
  final ow = w * s;
  for (var y = 0; y < h; y++) {
    final row = Uint32List(ow);
    for (var x = 0; x < w; x++) {
      row.fillRange(x * s, x * s + s, px[y * w + x]);
    }
    for (var k = 0; k < s; k++) {
      out.setRange((y * s + k) * ow, (y * s + k + 1) * ow, row);
    }
  }
  return out;
}

/// Where a panel of [page] sits ([IRect]s in page pixels).
List<IRect> panelRects(Comic comic, int page) => pageGeometry(
  comic.pages[page].layout,
  comic.width,
  comic.height,
  comic.gutter,
).panels;

double _luma(int c) =>
    (0.299 * ((c >> 16) & 255) + 0.587 * ((c >> 8) & 255) + 0.114 * (c & 255)) /
    255;

/// Panels of [page] (indexes) whose plain background is so close to the
/// gutter colour that readers finding panels by their gutters (like the
/// XMB Frontend's, which calls under 16 % difference "gutter") may miss
/// them. Picture backgrounds are not checked.
List<int> panelsLikeGutter(Comic comic, int page) => [
  for (var i = 0; i < comic.pages[page].panels.length; i++)
    if (comic.pages[page].panels[i].background.kind == BackgroundKind.color &&
        (_luma(comic.pages[page].panels[i].background.color) -
                    _luma(comic.gutterColor))
                .abs() <
            0.2)
      i,
];
