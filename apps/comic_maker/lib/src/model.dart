/// A comic project: pages of panels, each with a background, sprites and
/// lettering, plus the pictures they use (kept inside the project so it
/// opens anywhere, even if the Locker copy is deleted).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pixel_kit/pixel_kit.dart';

import 'layout.dart';

/// Page sizes (pixels). Export multiplies them by a whole number.
enum PageSize {
  portraitS('Comic page S', 192, 288),
  portrait('Comic page', 256, 384),
  portraitL('Comic page L', 320, 480),
  square('Square', 256, 256),
  squareL('Square L', 384, 384),
  strip('Strip', 512, 144),
  stripL('Strip L', 640, 180);

  const PageSize(this.label, this.width, this.height);
  final String label;
  final int width, height;

  bool get landscape => width > height;

  static PageSize byName(String? n) =>
      values.firstWhere((v) => v.name == n, orElse: () => portrait);
}

/// What sits behind a panel's sprites.
enum BackgroundKind { color, picture, tileMap }

class Background {
  Background({
    this.kind = BackgroundKind.color,
    this.color = 0xFFF4F4F4,
    this.asset,
    this.dx = 0,
    this.dy = 0,
    this.scale = 1,
    this.tile = false,
  });

  BackgroundKind kind;
  int color;

  /// Library id of the picture or tile map.
  String? asset;

  /// Where the picture's top-left sits in the panel (pixels).
  int dx, dy;

  /// Whole-number zoom.
  int scale;

  /// Repeat the picture across the panel.
  bool tile;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'color': hexOf(color),
    if (asset != null) 'asset': asset,
    'dx': dx,
    'dy': dy,
    'scale': scale,
    'tile': tile,
  };

  factory Background.fromJson(Object? j) {
    if (j is! Map) return Background();
    return Background(
      kind: BackgroundKind.values.firstWhere(
        (k) => k.name == j['kind'],
        orElse: () => BackgroundKind.color,
      ),
      color: _color(j['color'], 0xFFF4F4F4),
      asset: j['asset'] as String?,
      dx: _int(j['dx']),
      dy: _int(j['dy']),
      scale: _int(j['scale'], 1).clamp(1, 8),
      tile: j['tile'] == true,
    );
  }
}

/// A Locker sprite placed in a panel.
class SpriteItem {
  SpriteItem({
    required this.asset,
    this.x = 0,
    this.y = 0,
    this.scale = 1,
    this.flipX = false,
    this.flipY = false,
    this.frame = 0,
  });

  String asset;

  /// Top-left in the panel (pixels).
  int x, y;
  int scale;
  bool flipX, flipY;
  int frame;

  Map<String, Object?> toJson() => {
    'asset': asset,
    'x': x,
    'y': y,
    'scale': scale,
    if (flipX) 'flipX': true,
    if (flipY) 'flipY': true,
    if (frame != 0) 'frame': frame,
  };

  factory SpriteItem.fromJson(Map j) => SpriteItem(
    asset: (j['asset'] as String?) ?? '',
    x: _int(j['x']),
    y: _int(j['y']),
    scale: _int(j['scale'], 1).clamp(1, 8),
    flipX: j['flipX'] == true,
    flipY: j['flipY'] == true,
    frame: _int(j['frame']),
  );
}

enum LetterKind {
  speech('Speech'),
  thought('Thought'),
  caption('Caption'),
  sfx('Sound effect');

  const LetterKind(this.label);
  final String label;

  bool get hasTail => this == speech || this == thought;
}

/// A balloon, caption or sound effect. The words are the user's: new ones
/// start with the kind's name as placeholder text.
class Lettering {
  Lettering({
    required this.kind,
    this.text = '',
    this.cx = 0,
    this.cy = 0,
    this.tx = 0,
    this.ty = 0,
    this.font = 'pixelify',
    this.size = 1,
    this.wrap = 80,
    int? textColor,
    int? fill,
    int? outline,
    this.painted = false,
    this.paintWidth = 2,
    this.echo = false,
    this.echoColor = 0xFFE04A4A,
    this.doodle,
    this.doodleColor = 0xFFE04A4A,
    this.doodleScale = 2,
  }) : textColor = textColor ?? (kind == LetterKind.sfx ? 0xFFFFD23F : ink),
       fill = fill ?? (kind == LetterKind.caption ? 0xFFFFF4C2 : paper),
       outline = outline ?? ink;

  static const ink = 0xFF16161D, paper = 0xFFFFFFFF;

  LetterKind kind;
  String text;

  /// Centre of the balloon in the panel (pixels).
  int cx, cy;

  /// Where the tail points (pixels in the panel).
  int tx, ty;

  /// Pixel font id (see fonts.dart) and whole-number size.
  String font;
  int size;

  /// Longest line in pixels before words wrap.
  int wrap;
  int textColor, fill, outline;

  /// Hand-painted outline (a wobbly brush line instead of a straight pixel
  /// ring), its width, and an optional echo line beside it.
  bool painted;
  int paintWidth;
  bool echo;
  int echoColor;

  /// Doodle stamps decorating a sound effect (null = none).
  DoodleKind? doodle;
  int doodleColor;
  int doodleScale;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'text': text,
    'cx': cx,
    'cy': cy,
    'tx': tx,
    'ty': ty,
    'font': font,
    'size': size,
    'wrap': wrap,
    'textColor': hexOf(textColor),
    'fill': hexOf(fill),
    'outline': hexOf(outline),
    if (painted) 'painted': true,
    if (painted) 'paintWidth': paintWidth,
    if (echo) 'echo': true,
    if (echo) 'echoColor': hexOf(echoColor),
    if (doodle != null) 'doodle': doodle!.name,
    if (doodle != null) 'doodleColor': hexOf(doodleColor),
    if (doodle != null) 'doodleScale': doodleScale,
  };

  factory Lettering.fromJson(Map j) {
    final kind = LetterKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => LetterKind.speech,
    );
    final def = Lettering(kind: kind);
    return Lettering(
      kind: kind,
      text: (j['text'] as String?) ?? '',
      cx: _int(j['cx']),
      cy: _int(j['cy']),
      tx: _int(j['tx']),
      ty: _int(j['ty']),
      font: (j['font'] as String?) ?? 'pixelify',
      size: _int(j['size'], 1).clamp(1, 6),
      wrap: _int(j['wrap'], 80).clamp(8, 2000),
      textColor: _color(j['textColor'], def.textColor),
      fill: _color(j['fill'], def.fill),
      outline: _color(j['outline'], def.outline),
      painted: j['painted'] == true,
      paintWidth: _int(j['paintWidth'], 2).clamp(1, 6),
      echo: j['echo'] == true,
      echoColor: _color(j['echoColor'], def.echoColor),
      doodle: DoodleKind.values.where((k) => k.name == j['doodle']).firstOrNull,
      doodleColor: _color(j['doodleColor'], def.doodleColor),
      doodleScale: _int(j['doodleScale'], 2).clamp(1, 6),
    );
  }
}

/// Hand-painted pixels over a panel's art (made with the paint tools).
/// Stored at the panel's top-left; it grows to fit the panel and is cropped
/// when the panel is smaller. 0 = nothing painted there.
class PaintLayer {
  PaintLayer(this.w, this.h, [Uint32List? pixels])
    : pixels = pixels ?? Uint32List(w * h);

  int w, h;
  Uint32List pixels;
  String? _png;

  bool get isEmpty => pixels.every((v) => (v >>> 24) == 0);

  /// Call after changing [pixels] (drops the cached PNG).
  void touch() => _png = null;

  /// Grows to at least [nw]×[nh], keeping what is painted.
  void ensure(int nw, int nh) {
    final tw = nw > w ? nw : w, th = nh > h ? nh : h;
    if (tw == w && th == h) return;
    final out = Uint32List(tw * th);
    for (var y = 0; y < h; y++) {
      out.setRange(y * tw, y * tw + w, pixels, y * w);
    }
    w = tw;
    h = th;
    pixels = out;
    touch();
  }

  PaintLayer copy() => PaintLayer(w, h, Uint32List.fromList(pixels));

  Map<String, Object?> toJson() => {
    'w': w,
    'h': h,
    'png': _png ??= base64Encode(toPng(pixels, w, h)),
  };

  static PaintLayer? fromJson(Object? j) {
    if (j is! Map || j['png'] is! String) return null;
    try {
      final pic = decodePicture(base64Decode(j['png'] as String));
      if (pic == null || pic.width > 4096 || pic.height > 4096) return null;
      return PaintLayer(pic.width, pic.height, pic.pixels);
    } catch (_) {
      return null;
    }
  }
}

/// Hand-painted panel borders: a wobbly brush line inside the panel edge,
/// with an optional thinner echo line in a second colour beside it.
class BorderArt {
  BorderArt({
    this.painted = true,
    this.width = 3,
    this.wobble = 0.5,
    this.dry = 0.3,
    this.echo = false,
    this.echoColor = 0xFFE04A4A,
    this.seed = 1,
  });

  /// False = "straight" (used by a panel to opt out of its page's look).
  bool painted;
  int width;
  double wobble, dry;
  bool echo;
  int echoColor;
  int seed;

  BorderArt copy() => BorderArt(
    painted: painted,
    width: width,
    wobble: wobble,
    dry: dry,
    echo: echo,
    echoColor: echoColor,
    seed: seed,
  );

  Map<String, Object?> toJson() => {
    'painted': painted,
    'width': width,
    'wobble': wobble,
    'dry': dry,
    'echo': echo,
    'echoColor': hexOf(echoColor),
    'seed': seed,
  };

  static BorderArt? fromJson(Object? j) {
    if (j is! Map) return null;
    final d = BorderArt();
    return BorderArt(
      painted: j['painted'] != false,
      width: _int(j['width'], d.width).clamp(1, 8),
      wobble: _dbl(j['wobble'], d.wobble).clamp(0.0, 1.0),
      dry: _dbl(j['dry'], d.dry).clamp(0.0, 1.0),
      echo: j['echo'] == true,
      echoColor: _color(j['echoColor'], d.echoColor),
      seed: _int(j['seed'], 1),
    );
  }
}

class Panel {
  Panel({
    Background? background,
    List<SpriteItem>? sprites,
    List<Lettering>? letters,
    this.paint,
    this.borderArt,
  }) : background = background ?? Background(),
       sprites = sprites ?? [],
       letters = letters ?? [];

  Background background;

  /// Back to front.
  final List<SpriteItem> sprites;

  /// Back to front; always drawn over the sprites.
  final List<Lettering> letters;

  /// Hand-painted pixels over the art (null = none).
  PaintLayer? paint;

  /// This panel's border look; null follows the page's.
  BorderArt? borderArt;

  Map<String, Object?> toJson() => {
    'background': background.toJson(),
    'sprites': [for (final s in sprites) s.toJson()],
    'letters': [for (final l in letters) l.toJson()],
    if (paint != null && !paint!.isEmpty) 'paint': paint!.toJson(),
    if (borderArt != null) 'borderArt': borderArt!.toJson(),
  };

  factory Panel.fromJson(Object? j) {
    if (j is! Map) return Panel();
    return Panel(
      background: Background.fromJson(j['background']),
      sprites: [
        for (final s in _list(j['sprites']))
          if (s is Map) SpriteItem.fromJson(s),
      ],
      letters: [
        for (final l in _list(j['letters']))
          if (l is Map) Lettering.fromJson(l),
      ],
      paint: PaintLayer.fromJson(j['paint']),
      borderArt: BorderArt.fromJson(j['borderArt']),
    );
  }
}

class ComicPage {
  ComicPage({required this.layout, List<Panel>? panels, this.borderArt})
    : panels = panels ?? [] {
    fitPanels();
  }

  LayoutNode layout;

  /// Painted borders for this page's panels (null = straight borders).
  BorderArt? borderArt;

  /// One per layout leaf, in reading order.
  final List<Panel> panels;

  /// Adds or drops panels so there is one per leaf.
  void fitPanels() {
    final n = layout.leafCount;
    while (panels.length < n) {
      panels.add(Panel());
    }
    if (panels.length > n) panels.removeRange(n, panels.length);
  }

  Map<String, Object?> toJson() => {
    'layout': layout.toJson(),
    'panels': [for (final p in panels) p.toJson()],
    if (borderArt != null) 'borderArt': borderArt!.toJson(),
  };

  factory ComicPage.fromJson(Object? j) {
    if (j is! Map) return ComicPage(layout: Leaf());
    return ComicPage(
      layout: LayoutNode.fromJson(j['layout']),
      panels: [for (final p in _list(j['panels'])) Panel.fromJson(p)],
      borderArt: BorderArt.fromJson(j['borderArt']),
    );
  }
}

enum ArtKind { sprite, picture, tileMap }

/// A picture the comic uses: a Pixel Forge sprite (all frames), a picture
/// or a rendered tile map. [source] is what is saved; [frames] is decoded.
class Art {
  Art._(
    this.kind,
    this.name,
    this.width,
    this.height,
    this.frames,
    this.source,
  );

  final ArtKind kind;
  final String name;
  final int width, height;

  /// ARGB pixels per animation frame (pictures and maps have one).
  final List<Uint32List> frames;

  /// Saved form: sprite / tile map JSON, or a PNG for pictures.
  final Object source;

  factory Art.sprite(String name, Sprite s) => Art._(
    ArtKind.sprite,
    name,
    s.width,
    s.height,
    [for (var f = 0; f < s.frames.length; f++) s.flatten(f)],
    s.toJson(),
  );

  factory Art.tileMap(String name, TileMap m) => Art._(
    ArtKind.tileMap,
    name,
    m.cols * m.tileSet.size,
    m.rows * m.tileSet.size,
    [m.render()],
    m.toJson(),
  );

  /// A picture from its pixels (saved as PNG).
  factory Art.picture(String name, int w, int h, Uint32List px) =>
      Art._(ArtKind.picture, name, w, h, [px], base64Encode(toPng(px, w, h)));

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'name': name,
    'data': source,
  };

  static Art? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = (j['name'] as String?) ?? '';
    try {
      switch (j['kind']) {
        case 'sprite':
          return Art.sprite(name, Sprite.fromJson(j['data']));
        case 'tileMap':
          return Art.tileMap(name, TileMap.fromJson(j['data']));
        case 'picture':
          final png = base64Decode(j['data'] as String);
          final pic = decodePicture(png);
          if (pic == null) return null;
          return Art._(ArtKind.picture, name, pic.width, pic.height, [
            pic.pixels,
          ], j['data'] as String);
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}

Uint8List toPng(Uint32List px, int w, int h, {int scale = 1}) =>
    img.encodePng(toImage(px, w, h, scale: scale));

/// Finishes: a video_kit effect run over the panel art on export/preview.
class Finish {
  const Finish(this.effect, [this.values = const {}]);
  final String effect;
  final Map<String, double> values;

  Map<String, Object?> toJson() => {'effect': effect, 'values': values};

  static Finish? fromJson(Object? j) {
    if (j is! Map || j['effect'] is! String) return null;
    return Finish(j['effect'] as String, {
      for (final e in ((j['values'] as Map?) ?? const {}).entries)
        if (e.value is num) '${e.key}': (e.value as num).toDouble(),
    });
  }
}

class Comic {
  Comic({
    this.name = 'Untitled comic',
    this.size = PageSize.portrait,
    this.gutter = 4,
    this.gutterColor = 0xFFFFFFFF,
    this.border = 1,
    this.borderColor = 0xFF16161D,
    this.palette,
    this.dither = false,
    this.finish,
    this.exportScale = 3,
    this.gifDelayMs = 1500,
    this.rtl = false,
    List<ComicPage>? pages,
    Map<String, Art>? library,
  }) : pages = pages ?? [],
       library = library ?? {} {
    if (this.pages.isEmpty) {
      this.pages.add(
        ComicPage(layout: templateFor('2 × 2', landscape: size.landscape)),
      );
    }
  }

  static const kind = 'comic';

  String name;
  PageSize size;

  /// Gutter (and page margin) width in pixels, and its plain colour.
  int gutter;
  int gutterColor;

  /// Panel border width (inside the panel) and colour.
  int border;
  int borderColor;

  /// Palette lock: every pixel snapped to these colours (null = off).
  Palette? palette;
  bool dither;
  Finish? finish;

  /// Export: whole-number upscale, GIF frame time.
  int exportScale;
  int gifDelayMs;

  /// Reads right to left (manga); written into ComicInfo.xml.
  bool rtl;

  final List<ComicPage> pages;
  final Map<String, Art> library;

  int get width => size.width;
  int get height => size.height;

  /// The pages and settings only (what undo snapshots).
  Map<String, Object?> docJson() => {
    'name': name,
    'size': size.name,
    'gutter': gutter,
    'gutterColor': hexOf(gutterColor),
    'border': border,
    'borderColor': hexOf(borderColor),
    if (palette != null) 'palette': palette!.toJson(),
    'dither': dither,
    if (finish != null) 'finish': finish!.toJson(),
    'exportScale': exportScale,
    'gifDelayMs': gifDelayMs,
    'rtl': rtl,
    'pages': [for (final p in pages) p.toJson()],
  };

  /// Used library entries only.
  Set<String> usedArt() => {
    for (final page in pages)
      for (final p in page.panels) ...[
        if (p.background.asset != null) p.background.asset!,
        for (final s in p.sprites) s.asset,
      ],
  };

  Map<String, Object?> toJson() {
    final used = usedArt();
    return {
      'kind': kind,
      'version': 1,
      ...docJson(),
      'library': {
        for (final e in library.entries)
          if (used.contains(e.key)) e.key: e.value.toJson(),
      },
    };
  }

  /// Replaces pages and settings from [docJson] output (keeps the library).
  void restoreDoc(Map<String, Object?> j) {
    final c = Comic.fromJson({'kind': kind, ...j}, library: library);
    name = c.name;
    size = c.size;
    gutter = c.gutter;
    gutterColor = c.gutterColor;
    border = c.border;
    borderColor = c.borderColor;
    palette = c.palette;
    dither = c.dither;
    finish = c.finish;
    exportScale = c.exportScale;
    gifDelayMs = c.gifDelayMs;
    rtl = c.rtl;
    pages
      ..clear()
      ..addAll(c.pages);
  }

  factory Comic.fromJson(Object? j, {Map<String, Art>? library}) {
    if (j is! Map || j['kind'] != kind) {
      throw const FormatException('Not a Pixel Comic Maker comic');
    }
    final lib = library ?? <String, Art>{};
    if (library == null && j['library'] is Map) {
      for (final e in (j['library'] as Map).entries) {
        final a = Art.fromJson(e.value);
        if (a != null) lib['${e.key}'] = a;
      }
    }
    Palette? pal;
    try {
      if (j['palette'] != null) pal = Palette.fromJson(j['palette']);
    } catch (_) {}
    return Comic(
      name: (j['name'] as String?) ?? 'Untitled comic',
      size: PageSize.byName(j['size'] as String?),
      gutter: _int(j['gutter'], 4).clamp(1, 32),
      gutterColor: _color(j['gutterColor'], 0xFFFFFFFF),
      border: _int(j['border'], 1).clamp(0, 4),
      borderColor: _color(j['borderColor'], 0xFF16161D),
      palette: pal,
      dither: j['dither'] == true,
      finish: Finish.fromJson(j['finish']),
      exportScale: _int(j['exportScale'], 3).clamp(1, 8),
      gifDelayMs: _int(j['gifDelayMs'], 1500).clamp(100, 10000),
      rtl: j['rtl'] == true,
      pages: [for (final p in _list(j['pages'])) ComicPage.fromJson(p)],
      library: lib,
    );
  }
}

double _dbl(Object? v, double def) => v is num ? v.toDouble() : def;

int _int(Object? v, [int def = 0]) => v is num ? v.toInt() : def;

int _color(Object? v, int def) => v is String ? (parseHex(v) ?? def) : def;

List<Object?> _list(Object? v) => v is List ? v : const [];
