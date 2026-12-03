import 'package:character_kit/facet.dart';
import 'package:flutter/foundation.dart';

import 'catalog.dart';

/// The character being made, with undo and redo. Every change is checked
/// ([CharacterDesign.validate]); one that cannot be built is repaired
/// ([repair]) or, failing that, refused (the reason goes to [problem]).
class CreatorController extends ChangeNotifier {
  CreatorController([CharacterDesign? start])
    : _design = start ?? junoDesign.copyWith(name: 'Juno');

  CharacterDesign _design;
  final _undo = <CharacterDesign>[];
  final _redo = <CharacterDesign>[];
  String? _group;
  DateTime _groupAt = DateTime(0);

  /// How many steps are kept.
  static const history = 100;

  /// Why the last change was refused (cleared by the next one that is not).
  String? problem;

  /// The face shown in the preview (not saved): a mood and how strong.
  Mood? mood;
  double moodStrength = 1;
  FacetFace? expression;

  CharacterDesign get design => _design;

  /// An option being looked at (the cursor or the mouse on it), shown on
  /// the big model before it is chosen.
  CharacterDesign? preview;

  /// What the preview shows: the [preview], or the design.
  CharacterDesign get shown => preview ?? _design;

  final _checked = <String, CharacterDesign?>{};

  /// Shows [d] on the big model until [endPreview] (if it can be built).
  void startPreview(CharacterDesign d) {
    final key = d.toJson().toString();
    final ok = _checked.containsKey(key)
        ? _checked[key]
        : _checked[key] = () {
            if (_checked.length > 200) _checked.clear();
            final r = d.validate().isEmpty ? d : repair(d);
            return r.validate().isEmpty ? r : null;
          }();
    if (ok == null || identical(ok, preview)) return;
    preview = ok;
    notifyListeners();
  }

  /// Stops showing [d] (any preview if not given).
  void endPreview([CharacterDesign? d]) {
    if (preview == null) return;
    preview = null;
    notifyListeners();
  }

  /// Tells the pages to read again (something beside the design, such
  /// as which necklace a page works on, changed).
  void refresh() => notifyListeners();

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Changes the design to [next]. Changes with the same [group] within a
  /// moment of each other (a slider being dragged) are one undo step.
  /// Returns whether it was taken.
  bool set(CharacterDesign next, {String? group}) {
    var d = next;
    if (d.validate().isNotEmpty) d = repair(d);
    final errors = d.validate();
    if (errors.isNotEmpty) {
      problem = errors.first;
      notifyListeners();
      return false;
    }
    problem = null;
    final now = DateTime.now();
    final merge =
        group != null &&
        group == _group &&
        now.difference(_groupAt) < const Duration(milliseconds: 900);
    if (!merge) {
      _undo.add(_design);
      if (_undo.length > history) _undo.removeAt(0);
    }
    _group = group;
    _groupAt = now;
    _redo.clear();
    _design = d;
    preview = null;
    notifyListeners();
    return true;
  }

  /// Starts again from [d] (a loaded character): history is cleared.
  void load(CharacterDesign d) {
    _undo.clear();
    _redo.clear();
    _group = null;
    _design = repair(d);
    problem = null;
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_design);
    _design = _undo.removeLast();
    _group = null;
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_design);
    _design = _redo.removeLast();
    _group = null;
    notifyListeners();
  }

  void rename(String name) {
    final n = name.trim();
    if (n.isEmpty || n == _design.name) return;
    set(_design.copyWith(name: n), group: 'name');
  }

  int _seed = DateTime.now().microsecondsSinceEpoch & 0xFFFFF;

  /// Randomises [what] (a fresh seed each time).
  void randomise(Shuffle what) {
    for (var tries = 0; tries < 6; tries++) {
      if (set(shuffle(_design, what, ++_seed))) return;
    }
  }

  (Mood?, double, FacetFace?)? _moodWas;

  /// Shows mood [m] without choosing it (a grid's cursor on it).
  void tryMood(Mood? m) {
    _moodWas ??= (mood, moodStrength, expression);
    mood = m;
    expression = null;
    notifyListeners();
  }

  /// Puts back the mood there was before [tryMood].
  void endMoodTry() {
    final w = _moodWas;
    if (w == null) return;
    _moodWas = null;
    mood = w.$1;
    moodStrength = w.$2;
    expression = w.$3;
    notifyListeners();
  }

  void showMood(Mood? m, [double strength = 1]) {
    _moodWas = null;
    mood = m;
    moodStrength = strength;
    expression = null;
    notifyListeners();
  }

  void showExpression(FacetFace? f) {
    expression = f;
    mood = null;
    notifyListeners();
  }
}
