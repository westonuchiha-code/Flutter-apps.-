/// A page of the creator is a list of rows (console style): up and down
/// move between them, left and right change the row's value on the spot,
/// and A opens a big grid of pictures (or swatches) for rows with many
/// choices. These are the rows; `row_panel.dart` draws them and moves the
/// cursor.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// One row of a page.
abstract class PageRow {
  PageRow(this.label, {String? id, this.help}) : ownId = id;

  /// What the row is called ("Skin tone", "Top").
  final String label;

  /// The id given (null: the label is the id).
  final String? ownId;

  /// A line about the row, shown while the cursor is on it.
  final String? help;

  /// What the cursor remembers the row by (unique on its page).
  String get id => ownId ?? label;

  /// Whether the cursor stops on it (headings and notes: no).
  bool get selectable => true;

  /// Whether left and right change it.
  bool get steps => false;

  /// Left ([dir] -1) or right (1): true if the value changed.
  bool step(int dir) => false;
}

/// A heading over the rows that follow (the cursor passes it by).
class HeadingRow extends PageRow {
  HeadingRow(super.label) : super(id: 'heading:$label');

  @override
  bool get selectable => false;
}

/// A line of text between rows (the cursor passes it by). [warn]: in
/// amber (something was not done).
class NoteRow extends PageRow {
  NoteRow(super.text, {this.warn = false}) : super(id: 'note:$text');
  final bool warn;

  @override
  bool get selectable => false;
}

/// One choice of a [ChoiceRow].
class Choice {
  const Choice(
    this.label, {
    required this.selected,
    required this.pick,
    this.preview,
    this.picture,
    this.swatch,
    this.tip,
    this.blocked,
  });
  final String label;

  /// Whether it is the one chosen now (or, in a [ChoiceKind.many] row,
  /// one of those on).
  final bool selected;

  /// Chooses it.
  final VoidCallback pick;

  /// Shows it on the model without choosing it (the grid's cursor on it).
  final VoidCallback? preview;

  /// Its picture in the grid (the character wearing it, a print...).
  final Widget Function()? picture;

  /// A colour to show beside its name (a jewel's metal).
  final int? swatch;
  final String? tip;

  /// Why it cannot be chosen with the rest of the design as it is ("Too
  /// bulky with this jacket"), or null when it can.
  final String? Function()? blocked;

  /// [blocked]'s note (null: it can be chosen).
  String? get note => blocked?.call();
}

/// What choosing does in a [ChoiceRow].
enum ChoiceKind {
  /// One of the choices is on; left and right step through them.
  one,

  /// Any number are on; A in the grid switches one, and the grid stays.
  many,

  /// Each choice adds something (a sticker); nothing is "on".
  add,
}

/// "Top ◀ Hoodie ▶": a choice from a list. Left and right step through
/// it (wrapping); A opens the grid when there are pictures or many
/// choices.
class ChoiceRow extends PageRow {
  ChoiceRow(
    super.label,
    this.choices, {
    super.id,
    super.help,
    this.endPreview,
    this.kind = ChoiceKind.one,
    this.tile = 1,
    this.none = '—',
    bool? grid,
    this.gridTitle,
  }) : gridChoice = grid;
  final List<Choice> choices;

  /// Puts the model back as the design is (after a grid's preview).
  final VoidCallback? endPreview;
  final ChoiceKind kind;

  /// The grid's tiles, as a share of the usual size.
  final double tile;

  /// The value shown while nothing is chosen.
  final String none;

  /// Whether A opens the grid, if said (null: when it has pictures or
  /// many choices).
  final bool? gridChoice;

  /// The grid's heading (default: the row's label).
  final String? gridTitle;

  /// Where the chosen one is (-1: none).
  int get at => choices.indexWhere((c) => c.selected);

  /// Whether A opens the grid (otherwise it steps on).
  bool get opensGrid =>
      kind != ChoiceKind.one ||
      (gridChoice ??
          (choices.any((c) => c.picture != null) || choices.length > 4));

  /// The value as shown on the row.
  String get value => switch (kind) {
    ChoiceKind.one => at < 0 ? none : choices[at].label,
    ChoiceKind.many => () {
      final on = choices.where((c) => c.selected).length;
      return on == 0 ? none : '$on on';
    }(),
    ChoiceKind.add => none,
  };

  /// "4/12" (null where it means nothing).
  String? get position => kind == ChoiceKind.one && choices.length > 1
      ? '${at < 0 ? '–' : at + 1}/${choices.length}'
      : null;

  // (A single choice not on yet can be stepped onto: one saved
  // character.)
  @override
  bool get steps =>
      kind == ChoiceKind.one &&
      (choices.length > 1 || (choices.length == 1 && at < 0));

  @override
  bool step(int dir) {
    if (!steps) return false;
    final n = choices.length;
    final i = at;
    // (Choices that cannot be worn with the rest are stepped over, so one
    // never stops the row.)
    var next = i;
    for (var k = 1; k <= n; k++) {
      final j = i < 0 ? (dir > 0 ? k - 1 : n - k) : ((i + dir * k) % n + n) % n;
      if (j == i) break;
      if (choices[j].note == null) {
        next = j;
        break;
      }
    }
    if (next == i || next < 0) return false;
    choices[next].pick();
    return true;
  }
}

/// "Colour ◀ ■ Cobalt ▶": a colour from a palette. Left and right step
/// through it; A opens the swatches with a custom colour of one's own.
class ColourRow extends PageRow {
  ColourRow(
    super.label, {
    required this.value,
    required this.palette,
    required this.onPick,
    this.onPreview,
    this.endPreview,
    this.allowNone = false,
    this.noneLabel = 'Auto',
    this.custom = true,
    this.others = const [],
    this.noneShows,
    super.id,
    super.help,
  });
  final int? value;

  /// The colour on show while the value is "none" (taken from elsewhere),
  /// if known: left and right step over a cell that would look the same.
  final int? noneShows;

  /// Colours another row offers (the value is one of those: not custom).
  final List<int> others;

  /// Named colours (a name may be empty).
  final List<(String, int)> palette;
  final ValueChanged<int?> onPick;

  /// Shows a colour on the model without choosing it.
  final ValueChanged<int?>? onPreview;
  final VoidCallback? endPreview;

  /// Whether "none" (the part's own colour) is one of the choices.
  final bool allowNone;
  final String noneLabel;

  /// Whether a colour of one's own can be mixed.
  final bool custom;

  /// The colours stepped through (null: none).
  List<int?> get cells => [if (allowNone) null, for (final p in palette) p.$2];

  int get at => cells.indexOf(value);

  bool get isCustom => value != null && at < 0 && !others.contains(value);

  /// The name of the value.
  String get valueName {
    final v = value;
    if (v == null) return noneLabel;
    for (final (name, c) in palette) {
      if (c == v && name.isNotEmpty) return name;
    }
    if (others.contains(v)) return '—';
    // (A colour off the swatches, the preset's own or one mixed, is named
    // in words, as a console names what's on screen: "Custom" on every
    // row of a preset read as if something had been changed.)
    return colourWords(v);
  }

  String? get position => at < 0 ? null : '${at + 1}/${cells.length}';

  @override
  bool get steps => cells.length > 1;

  @override
  bool step(int dir) {
    final c = cells;
    if (c.length < 2) return false;
    final i = at;
    final looks = value ?? noneShows;
    // (From a colour off the swatches, a preset's own, "none" is skipped
    // too: it is most likely what is on already.)
    var next = i < 0
        ? (dir > 0 ? (allowNone && c.length > 2 ? 1 : 0) : c.length - 1)
        : ((i + dir) % c.length + c.length) % c.length;
    // (A cell that would look just as it does now is stepped over: the
    // press always shows a change.)
    for (var k = 0; k < c.length && looks != null; k++) {
      if ((c[next] ?? noneShows) != looks) break;
      next = ((next + dir) % c.length + c.length) % c.length;
    }
    if (next == i) return false;
    onPick(c[next]);
    return true;
  }
}

/// A colour in plain words ("Hot pink", "Pale yellow", "Charcoal") for
/// palette colours without a name of their own: a console screen names
/// what's on it, it doesn't show a hex code.
String colourWords(int c) {
  final r = (c >> 16 & 0xFF) / 255, g = (c >> 8 & 0xFF) / 255;
  final b = (c & 0xFF) / 255;
  final mx = [r, g, b].reduce((a, x) => a > x ? a : x);
  final mn = [r, g, b].reduce((a, x) => a < x ? a : x);
  final l = (mx + mn) / 2, d = mx - mn;
  final s = d == 0 ? 0.0 : d / (1 - (2 * l - 1).abs());
  if (s < 0.12 || d < 0.06) {
    return l > 0.92
        ? 'White'
        : l > 0.7
        ? 'Silver'
        : l > 0.4
        ? 'Grey'
        : l > 0.15
        ? 'Charcoal'
        : 'Black';
  }
  var h = d == 0
      ? 0.0
      : mx == r
      ? 60 * (((g - b) / d) % 6)
      : mx == g
      ? 60 * ((b - r) / d + 2)
      : 60 * ((r - g) / d + 4);
  if (h < 0) h += 360;
  // Low-colour warm shades have names of their own.
  if (h >= 15 && h < 50 && s < 0.55) {
    return l > 0.75
        ? 'Cream'
        : l > 0.5
        ? 'Tan'
        : 'Brown';
  }
  if (h >= 10 && h < 40 && l < 0.35) return 'Brown';
  const hues = [
    (10, 'Red'), (20, 'Coral'), (40, 'Orange'), (52, 'Amber'), //
    (68, 'Yellow'), (90, 'Lime'), (150, 'Green'), (175, 'Teal'),
    (195, 'Cyan'), (215, 'Sky blue'), (245, 'Blue'), (265, 'Indigo'),
    (285, 'Violet'), (305, 'Purple'), (325, 'Magenta'), (345, 'Pink'),
    (354, 'Rose'), (361, 'Red'),
  ];
  var name = hues.firstWhere((e) => h < e.$1).$2;
  if (name == 'Pink' || name == 'Magenta') {
    if (l > 0.55 && s > 0.6) return 'Hot pink';
    if (l > 0.75) return 'Pale pink';
  }
  if (name == 'Coral' && l < 0.45) name = 'Rust';
  final word = l > 0.82
      ? 'Pale'
      : l > 0.64
      ? 'Light'
      : l < 0.22
      ? 'Dark'
      : l < 0.36
      ? 'Deep'
      : '';
  return word.isEmpty ? name : '$word ${name.toLowerCase()}';
}

/// "#RRGGBB" of an ARGB colour.
String hexOf(int c) =>
    '#${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// "Height ◀ ━━━● 104% ▶": a number between [min] and [max], moved in
/// [steps] steps from end to end.
class NumberRow extends PageRow {
  NumberRow(
    super.label, {
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    int steps = 20,
    this.format,
    this.rest,
    super.id,
    super.help,
  }) : count = steps;
  final double value, min, max;
  final ValueChanged<double> onChanged;

  /// Steps from one end to the other.
  final int count;
  final String Function(double v)? format;

  /// Where it is at rest (shown as 0 by the default format).
  final double? rest;

  double get shownValue => value.clamp(min, max).toDouble();

  /// Where it is, 0 to 1.
  double get fraction => max > min ? (shownValue - min) / (max - min) : 0;

  String get text =>
      format?.call(shownValue) ??
      () {
        final r = rest ?? (min + max) / 2;
        final n = ((shownValue - r) / (max - min) * count).round();
        return n > 0 ? '+$n' : '$n';
      }();

  @override
  bool get steps => true;

  @override
  bool step(int dir) {
    final next = (shownValue + dir * (max - min) / count)
        .clamp(min, max)
        .toDouble();
    if ((next - shownValue).abs() < 1e-9) return false;
    onChanged(next);
    return true;
  }

  /// Sets it to [t] (0 to 1) along (a finger on the bar).
  void setFraction(double t) {
    final v = (min + t.clamp(0.0, 1.0) * (max - min)).toDouble();
    if ((v - shownValue).abs() > 1e-9) onChanged(v);
  }
}

/// "Lashes ◀ ON ▶": on or off. Left, right and A all switch it.
class SwitchRow extends PageRow {
  SwitchRow(
    super.label, {
    required this.value,
    required this.onChanged,
    super.id,
    super.help,
  });
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  bool get steps => true;

  @override
  bool step(int dir) {
    onChanged(!value);
    return true;
  }
}

/// A button as a row ("Reset eyes", "Paint your chest print"): A does
/// it.
class ActionRow extends PageRow {
  ActionRow(
    super.label, {
    required this.run,
    this.icon,
    this.value,
    this.enabled = true,
    this.key,
    super.id,
    super.help,
  });
  final FutureOr<void> Function(BuildContext context) run;
  final IconData? icon;

  /// Something to show at its end (a name, a word).
  final String? value;
  final bool enabled;

  /// A key for tests and screenshots to find it by.
  final Key? key;
}

/// The page's rows with each id made unique (a second "Colour" becomes
/// "Colour#2").
List<PageRow> uniqueRows(List<PageRow> rows) {
  final seen = <String, int>{};
  for (final r in rows) {
    final n = seen[r.id] = (seen[r.id] ?? 0) + 1;
    if (n > 1) r._suffix = '#$n';
  }
  return rows;
}

extension on PageRow {
  set _suffix(String s) => _suffixes[this] = s;
}

final _suffixes = Expando<String>();

/// A row's id with its page-unique suffix.
String rowKey(PageRow r) => '${r.id}${_suffixes[r] ?? ''}';
