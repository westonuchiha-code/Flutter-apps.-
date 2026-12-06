import 'dart:math' as math;

import '../body.dart';
import '../painter.dart';
import '../spec.dart';
import 'print_panel.dart';

/// What jackets share: where their rings are, and painting their bodies
/// on either of the two pictures they can be on.

/// The rings of the jacket [s] wears, hem to collar: its shell's if it
/// is worn open, or the torso's from the hem up if it is zipped (the hem:
/// the first ring with the seat's last one just under it).
List<TorsoRing> jacketRings(FacetSpec s) {
  if (s.outer.isNotEmpty) return s.outer;
  return jacketTopRings(s);
}

/// The rings of a jacket worn as the top (zipped, or as the top under
/// another jacket worn open), hem to collar: its own, as cut (under an
/// open jacket [FacetSpec.torso] has them moved to the shell's heights,
/// so they are read from [FacetSpec.topRings]), the seat below its hem
/// left out. The torso picture's painters place things by these.
List<TorsoRing> jacketTopRings(FacetSpec s) {
  final rings = s.topRings.isEmpty ? s.torso : s.topRings;
  var at = 0;
  for (var i = 1; i < rings.length && at == 0; i++) {
    if ((rings[i].y - rings[i - 1].y).abs() < 0.012) at = i;
  }
  return rings.sublist(at);
}

/// Painting the body on either picture: the whole wrap on the torso
/// picture (zipped), or one half on the shell's (open). Places round the
/// body are given as [a], the part of the way round from the middle of
/// the front (0) to the middle of the back (0.5).
class JacketLay {
  JacketLay(this.p, this.half, this.row);
  final Painter p;
  final bool half;

  /// The picture's row for a height.
  final double Function(double y) row;

  double get _fx => Tex.torsoFront * p.w;

  /// Runs [draw] for each place the picture shows a side of the jacket,
  /// with where [a] is across it.
  void each(void Function(double Function(double a) x) draw) {
    if (half) return draw((a) => p.w * (1 - 2 * a));
    for (final o in [-p.w, 0.0, p.w]) {
      draw((a) => o + _fx + a * p.w);
      draw((a) => o + _fx - a * p.w);
    }
  }

  /// How far round from the middle of the front the column [x] is.
  double around(double x) {
    if (half) return (p.w - x) / (2 * p.w);
    final d = ((x - _fx) / p.w) % 1;
    return d > 0.5 ? 1 - d : d;
  }

  void band(
    double a0,
    double a1,
    double y0,
    double y1,
    int color, {
    double opacity = 1,
  }) => each((x) {
    final x0 = x(a0), x1 = x(a1);
    p.rect(math.min(x0, x1), y0, math.max(x0, x1), y1, color, opacity: opacity);
  });

  void line(
    double a0,
    double y0,
    double a1,
    double y1,
    int color, {
    double width = 1,
  }) => each((x) => p.line(x(a0), y0, x(a1), y1, color, width: width));

  /// Paints the back print of [s] on the middle of the jacket's back
  /// about the row [cy], on cloth of the colour [ground], if it is one
  /// that is the same either way round ([jacketBackArtOf]: the open
  /// shell is one half of the jacket and its mirror image). [wide]: how
  /// much of the way round it takes.
  void backPrint(FacetSpec s, double cy, int ground, {double wide = 0.24}) {
    final art = jacketBackArtOf(s);
    if (art == null) return;
    each((x) {
      final w = (x(0.5 + wide / 2) - x(0.5 - wide / 2)).abs();
      paintPrintSmall(p, art, x(0.5), cy, ground, w: w);
    });
  }

  void tint(
    double y0,
    double y1,
    int color,
    double Function(double a, double y) amount, {
    double max = 1,
    int levels = 4,
  }) => p.tint(
    0,
    y0,
    p.w,
    y1,
    color,
    (x, y) => amount(around(x), y),
    max: max,
    levels: levels,
  );
}
