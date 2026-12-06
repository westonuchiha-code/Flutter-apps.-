// The backdrops behind the character (and the ride): the two studio
// ones (Dark, Light) and a set of 90s ones. Each of those is painted once
// into a few pictures ("plates") and kept; a frame only lays the plates
// out (sliding or turning them) and adds a few cheap shapes, so nothing
// is uploaded to the graphics card while it plays.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart' show ImageReleaser, releaseImage;
import 'package:material_ui/material_ui.dart';

import '../graphics_safety.dart';
import '../theme.dart';
import 'art_arcade.dart';
import 'art_pomo.dart';
import 'art_skies.dart';
import 'art_street.dart';
import 'art_tape.dart';
import 'kit.dart';

/// A backdrop of the preview.
enum Backdrop {
  dark('Dark', [Color(0xFF34318A), Color(0xFF0C0B1E)]),
  light('Light', [Color(0xFFFFF6E8), Color(0xFFC9C4EE)], pale: true),
  pomo('PoMo', [Color(0xFFFFF3DC), Color(0xFFFFD9E4)], pale: true),
  swirl('Swirl', [Color(0xFFFDFEFF), Color(0xFF9FDDE6)], pale: true),
  blueSkies('Blue Skies', [Color(0xFF1E63FF), Color(0xFFC9F3FF)], pale: true),
  tagWall('Tag Wall', [Color(0xFF29C7C1), Color(0xFFB9A8D8)], pale: true),
  loopHills('Loop Hills', [Color(0xFFFFE9A8), Color(0xFF4B36A8)], pale: true),
  polygonDusk('Polygon Dusk', [Color(0xFF241A5E), Color(0xFF0B1030)]),
  arcade('Arcade', [Color(0xFF2B1B8F), Color(0xFF0E0A3A)]),
  sunsetGrid('Sunset Grid', [Color(0xFF2A1463), Color(0xFF12062E)]),
  doodleFolder('Doodle Folder', [Color(0xFF0F5F6E), Color(0xFF2B1B5C)]),
  testCard('Test Card', [Color(0xFF2A2A33), Color(0xFF101014)]),
  holoFoil('Holo Foil', [Color(0xFFF4D9FF), Color(0xFFBDF5EC)], pale: true),
  skatePark('Skate Park', [Color(0xFFFFD6B8), Color(0xFF9C94B4)], pale: true);

  const Backdrop(this.label, this.wash, {this.pale = false});

  /// The name on the menu.
  final String label;

  /// Its two main colours (shown until its pictures are painted).
  final List<Color> wash;

  /// A pale backdrop: what is written over it (the ruler, "Building…")
  /// is dark.
  final bool pale;

  /// The backdrop [step] places on, wrapping round.
  Backdrop step(int step) {
    final n = Backdrop.values.length;
    return Backdrop.values[((index + step) % n + n) % n];
  }

  /// The backdrop saved as [name], or [dark].
  static Backdrop named(String? name) {
    for (final b in Backdrop.values) {
      if (b.name == name) return b;
    }
    return Backdrop.dark;
  }

  /// Its painted art (none for the two studio ones, drawn straight).
  BackdropArt? get art => switch (this) {
    Backdrop.dark || Backdrop.light => null,
    Backdrop.pomo => const PomoArt(),
    Backdrop.swirl => const SwirlArt(),
    Backdrop.blueSkies => const BlueSkiesArt(),
    Backdrop.tagWall => const TagWallArt(),
    Backdrop.loopHills => const LoopHillsArt(),
    Backdrop.polygonDusk => const PolygonDuskArt(),
    Backdrop.arcade => const ArcadeArt(),
    Backdrop.sunsetGrid => const SunsetGridArt(),
    Backdrop.doodleFolder => const DoodleFolderArt(),
    Backdrop.testCard => const TestCardArt(),
    Backdrop.holoFoil => const HoloFoilArt(),
    Backdrop.skatePark => const SkateParkArt(),
  };

  /// The lines the plates are painted at for [look]: chunky for the low
  /// resolutions, finer for the sharp ones.
  static int linesFor(FacetLook look) {
    final low = look.render.lowRes;
    return low != 0 && low < 400 ? 270 : 540;
  }
}

/// The backdrop is remembered between runs ('dark' and 'light' are the
/// two it always had).
const backdropSetting = ChoiceSetting(
  key: 'backdrop',
  title: 'Backdrop',
  subtitle:
      'What is behind the character and the ride. Start, View, Backdrop '
      'steps through them.',
  defaultValue: 'dark',
  // Backdrop's names and labels, in its order (a test checks they match).
  choices: {
    'dark': 'Dark',
    'light': 'Light',
    'pomo': 'PoMo',
    'swirl': 'Swirl',
    'blueSkies': 'Blue Skies',
    'tagWall': 'Tag Wall',
    'loopHills': 'Loop Hills',
    'polygonDusk': 'Polygon Dusk',
    'arcade': 'Arcade',
    'sunsetGrid': 'Sunset Grid',
    'doodleFolder': 'Doodle Folder',
    'testCard': 'Test Card',
    'holoFoil': 'Holo Foil',
    'skatePark': 'Skate Park',
  },
);

Backdrop savedBackdrop(SettingsStore s) =>
    Backdrop.named(s.get(backdropSetting));

void saveBackdrop(SettingsStore s, Backdrop b) =>
    s.set(backdropSetting, b.name);

/// A backdrop's painted plates at one size.
class BackdropPlates {
  BackdropPlates._(this.size, this.lines);

  /// The design space they were painted for.
  final Size size;
  final int lines;
  List<ui.Image>? _images;
  final _done = Completer<void>();

  bool get ready => _images != null;
}

/// Paints backdrops' plates (once each) and keeps the last few.
class BackdropCache {
  static final instance = BackdropCache();

  /// How many sets of plates are kept (the one on show, the one before
  /// it, and one for a picture being saved).
  static const keep = 3;

  /// Ticks when a set of plates has been painted (repaint).
  final changed = ValueNotifier<int>(0);

  final _sets = <(Backdrop, int, int), BackdropPlates>{};

  /// The width of the design space for a stage of [size]: in steps, so a
  /// window being resized repaints the plates only now and then.
  static int widthFor(Size size) {
    if (size.height <= 0) return 480;
    final w = size.width / size.height * designHeight;
    return ((w / 24).ceil() * 24).clamp(120, 960);
  }

  /// The plates of [b] for a stage of [size] (painting starts if they
  /// are not there yet; [BackdropPlates.ready] says when they can be drawn).
  BackdropPlates? plates(Backdrop b, Size size, int lines) {
    final art = b.art;
    if (art == null) return null;
    final key = (b, widthFor(size), lines);
    var set = _sets.remove(key);
    if (set == null) {
      set = BackdropPlates._(Size(key.$2.toDouble(), designHeight), lines);
      unawaited(_paint(art, set));
    }
    _sets[key] = set;
    while (_sets.length > keep) {
      final old = _sets.remove(_sets.keys.first)!;
      old._images?.forEach(releaseImage);
      old._images = const [];
    }
    return set;
  }

  /// Completes when the plates of [b] for [size] are painted.
  Future<void> ensure(Backdrop b, Size size, int lines) async =>
      plates(b, size, lines)?._done.future;

  Future<void> _paint(BackdropArt art, BackdropPlates set) async {
    final k = set.lines / designHeight;
    final images = <ui.Image>[];
    try {
      for (final p in art.plates(set.size)) {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec)..scale(k);
        c.clipRect(Offset.zero & p.size);
        p.paint(c, p.size);
        final picture = rec.endRecording();
        try {
          images.add(
            await GraphicsSafety.gpuWork(
              () => picture.toImage(
                (p.size.width * k).ceil(),
                (p.size.height * k).ceil(),
              ),
            ),
          );
        } finally {
          ImageReleaser.instance.releaseLater(picture.dispose);
        }
      }
    } catch (e) {
      // (The wash stays up.)
      debugPrint('Backdrop: $e');
      images.forEach(releaseImage);
      if (!set._done.isCompleted) set._done.complete();
      return;
    }
    if (set._images != null) {
      // Dropped from the cache while it was painted.
      images.forEach(releaseImage);
    } else {
      set._images = images;
      changed.value++;
    }
    if (!set._done.isCompleted) set._done.complete();
  }

  /// Lets go of every plate (tests).
  void clear() {
    for (final s in _sets.values) {
      s._images?.forEach(releaseImage);
      s._images = const [];
    }
    _sets.clear();
  }
}

/// Paints [b] over [s] at [t] seconds. Painted backdrops show their wash
/// until their plates are ready ([BackdropCache.ensure] waits for them).
void paintBackdrop(
  Canvas c,
  Size s,
  Backdrop b, {
  double t = 0,
  int lines = 270,
}) {
  final art = b.art;
  if (art == null) return _paintStudio(c, s, b == Backdrop.light, t);
  final set = BackdropCache.instance.plates(b, s, lines);
  final images = set?._images;
  if (set == null || images == null || images.isEmpty) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), b.wash),
    );
    return;
  }
  final k = s.height / designHeight;
  c.save();
  c.clipRect(Offset.zero & s);
  c.translate((s.width - set.size.width * k) / 2, 0);
  c.scale(k);
  art.draw(
    c,
    set.size,
    images,
    t,
    Paint()
      ..isAntiAlias = false
      ..filterQuality = lines < 400 ? FilterQuality.none : FilterQuality.low,
  );
  c.restore();
}

/// Dark and Light: a glowing gradient with diagonal stripes, like a
/// late-90s select screen (or a pale studio one).
void _paintStudio(Canvas c, Size s, bool light, double t) {
  final rect = Offset.zero & s;
  c.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(s.width * 0.5, s.height * 0.62),
        math.max(s.width, s.height) * 0.75,
        light ? Backdrop.light.wash : Backdrop.dark.wash,
      ),
  );
  final stripe = Paint()
    ..color = (light ? Cc.night : Colors.white).withValues(alpha: 0.045)
    ..strokeWidth = 18;
  final shift = (t * 14) % 54;
  for (var x = -s.height - 54 + shift; x < s.width; x += 54) {
    c.drawLine(Offset(x, s.height), Offset(x + s.height, 0), stripe);
  }
  // A glow on the floor where the turntable stands.
  c.drawOval(
    Rect.fromCenter(
      center: Offset(s.width * 0.5, s.height * 0.86),
      width: s.width * 0.9,
      height: s.height * 0.22,
    ),
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(s.width * 0.5, s.height * 0.86),
        s.width * 0.45,
        [
          (light ? Cc.orange : Cc.cyan).withValues(alpha: 0.22),
          Colors.transparent,
        ],
      ),
  );
}
