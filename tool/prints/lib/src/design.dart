/// A print: its size, its palette (with what each colour should do on a
/// garment) and the function that draws it at either resolution.
library;

import 'package:pixel_kit/pixel_kit.dart';

import 'pen.dart';

/// What a palette colour does when the print goes on a garment.
///  ink          fixed colour, never changes
///  cloth        the garment's own colour shows through (a knock-out)
///  cloth_dark   the garment colour, darker (a shadow on the cloth)
///  cloth_light  the garment colour, lighter (a highlight on the cloth)
///  contrast     its own colour on dark cloth, a dark ink on pale cloth
///               (white jersey letters that must show on a white jersey)
///  accent       the garment's accent colour (all-over tiles; its own
///               colour where a garment gives none)
///  under        the garment's third colour, likewise
class Ink {
  const Ink(this.name, this.rgb, [this.role = 'ink']);
  final String name;
  final int rgb;
  final String role;
  int get argb => rgbC(rgb);
}

class PrintDesign {
  const PrintDesign({
    required this.id,
    required this.title,
    required this.catalog,
    required this.width,
    required this.height,
    required this.inks,
    required this.draw,
    required this.bestOn,
    required this.notes,
    this.kind = 'front',
  });

  /// File name stem, e.g. `airbrush_raccoons`.
  final String id;
  final String title;

  /// The WARDROBE_CATALOG id this belongs to (or the jersey).
  final String catalog;

  /// PS1 size in texels; the clean version is 4x this.
  final int width, height;
  final List<Ink> inks;
  final void Function(Pen p) draw;

  /// Cloth colours it was drawn for: white, black (washed), cream.
  final List<String> bestOn;
  final String notes;

  /// front, back, crest, tile (32 x 32, repeated all over a top: it
  /// must join at every edge) or sleeve (12 x 32, down a long sleeve).
  final String kind;

  static const cleanScale = 4;

  Map<String, int> get palette => {for (final i in inks) i.name: i.argb};

  Pen render({required bool clean}) {
    final s = clean ? cleanScale : 1;
    final pen = Pen(width * s, height * s, s, palette);
    draw(pen);
    return pen;
  }

  Sprite sprite({required bool clean}) {
    final pen = render(clean: clean);
    final sp = Sprite.blank(pen.w, pen.h);
    sp.layers.first.name = clean ? 'print (clean 4x)' : 'print (PS1)';
    sp.cel(0, 0).setAll(0, pen.pixels());
    return sp;
  }
}
