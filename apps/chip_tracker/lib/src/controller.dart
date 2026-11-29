// Editor state: the song, the cursor and selection, undo/redo, playback
// and what's sent to the audio isolate.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:fx_kit/fx_kit.dart';

import 'audio/output.dart';
import 'model/machines.dart';
import 'model/song.dart';

/// Cursor columns inside a channel.
enum Col { note, instHi, instLo, vol, fx, paramHi, paramLo }

class Selection {
  const Selection(this.row0, this.ch0, this.row1, this.ch1);
  final int row0, ch0, row1, ch1;
  int get top => math.min(row0, row1);
  int get bottom => math.max(row0, row1);
  int get left => math.min(ch0, ch1);
  int get right => math.max(ch0, ch1);
  bool contains(int row, int ch) =>
      row >= top && row <= bottom && ch >= left && ch <= right;
}

class TrackerController extends ChangeNotifier {
  TrackerController(Song song, this.output) : _song = song {
    _sync();
    _events = output.events.listen(_onEvent);
  }

  final TrackerOutput output;
  late final StreamSubscription<Object> _events;
  Song _song;

  Song get song => _song;
  Machine get machine => machineById(_song.machine);
  int get channels => machine.channels.length;

  /// Called (debounced by the host) whenever the song changes.
  VoidCallback? onSongChanged;

  // Cursor.
  int orderPos = 0;
  int row = 0;
  int ch = 0;
  Col col = Col.note;
  int octave = 4;
  int step = 1;
  int inst = 0;
  bool follow = true;

  /// Notes typed or tapped go into the pattern (off: they only play).
  bool editMode = true;
  Selection? selection;
  List<List<Cell>>? _clip;

  // Playback.
  bool playing = false;
  bool playingPattern = false;
  int playOrder = 0, playRow = 0;
  final muted = <int>{};
  int? solo;
  List<Float32List>? scopes;

  final _undo = <Song>[];
  final _redo = <Song>[];
  static const maxUndo = 200;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  int get patternIndex =>
      _song.order[orderPos.clamp(0, _song.order.length - 1)];
  Pattern get pattern => _song.patterns[patternIndex];

  Cell get cell => pattern.at(ch, row);

  /// The order position and row on screen (the player's when following).
  int get viewOrder => playing && follow ? playOrder : orderPos;
  int get viewRow => playing && follow ? playRow : row;

  void _onEvent(Object e) {
    switch (e) {
      case PosEvent(playing: final p, :final order, :final row):
        final wasPlaying = playing;
        playing = p;
        playOrder = order;
        playRow = row;
        if (p && follow) {
          orderPos = order.clamp(0, _song.order.length - 1);
          this.row = row.clamp(0, pattern.length - 1);
        }
        if (p || wasPlaying) notifyListeners();
      case ScopeEvent(scopes: final s):
        scopes = s;
        notifyListeners();
    }
  }

  void _sync() => output.send(SongMsg(_song));

  @override
  void dispose() {
    unawaited(_events.cancel());
    super.dispose();
  }

  // ---------------------------------------------------------------- edits

  /// Changes the song with undo.
  void edit(void Function(Song s) change) {
    _undo.add(_song.clone());
    if (_undo.length > maxUndo) _undo.removeAt(0);
    _redo.clear();
    change(_song);
    _changed();
  }

  void _changed() {
    _clampCursor();
    _sync();
    onSongChanged?.call();
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_song);
    _song = _undo.removeLast();
    _changed();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_song);
    _song = _redo.removeLast();
    _changed();
  }

  /// Replaces the whole song (load / new); clears undo.
  void load(Song s) {
    stop();
    _song = s;
    _undo.clear();
    _redo.clear();
    orderPos = 0;
    row = 0;
    ch = 0;
    inst = 0;
    selection = null;
    scopes = null;
    muted.clear();
    solo = null;
    output.send(MuteMsg({}));
    _changed();
  }

  void _clampCursor() {
    orderPos = orderPos.clamp(0, _song.order.length - 1);
    row = row.clamp(0, pattern.length - 1);
    ch = ch.clamp(0, channels - 1);
    inst = inst.clamp(0, math.max(0, _song.instruments.length - 1));
  }

  void _setCell(int c, int r, Cell value) {
    edit((s) => s.patterns[patternIndex].cells[c][r] = value);
  }

  void _advance() {
    if (step > 0) row = (row + step) % pattern.length;
  }

  // --------------------------------------------------------------- cursor

  void setCursor({int? order, int? row, int? ch, Col? col}) {
    if (order != null) orderPos = order.clamp(0, _song.order.length - 1);
    if (row != null) this.row = row.clamp(0, pattern.length - 1);
    if (ch != null) this.ch = ch.clamp(0, channels - 1);
    if (col != null) this.col = col;
    notifyListeners();
  }

  void moveRow(int d, {bool select = false}) {
    _extendSelection(select);
    final len = pattern.length;
    row = (row + d) % len;
    if (row < 0) row += len;
    if (select) _selectTo();
    notifyListeners();
  }

  void moveCol(int d, {bool select = false}) {
    _extendSelection(select);
    var i = col.index + d;
    var c = ch;
    if (i < 0) {
      c--;
      i = Col.values.length - 1;
    } else if (i >= Col.values.length) {
      c++;
      i = 0;
    }
    if (c < 0) c = channels - 1;
    if (c >= channels) c = 0;
    ch = c;
    col = Col.values[i];
    if (select) _selectTo();
    notifyListeners();
  }

  void moveChannel(int d) {
    ch = (ch + d) % channels;
    if (ch < 0) ch += channels;
    col = Col.note;
    notifyListeners();
  }

  void _extendSelection(bool select) {
    if (!select) {
      selection = null;
    } else {
      selection ??= Selection(row, ch, row, ch);
    }
  }

  void _selectTo() {
    final s = selection!;
    selection = Selection(s.row0, s.ch0, row, ch);
  }

  void selectChannel() {
    selection = Selection(0, ch, pattern.length - 1, ch);
    notifyListeners();
  }

  void selectAll() {
    selection = Selection(0, 0, pattern.length - 1, channels - 1);
    notifyListeners();
  }

  void clearSelection() {
    selection = null;
    notifyListeners();
  }

  void setOctave(int o) {
    octave = o.clamp(0, 8);
    notifyListeners();
  }

  void setStep(int s) {
    step = s.clamp(0, 16);
    notifyListeners();
  }

  void setInstrument(int i) {
    inst = i.clamp(0, math.max(0, _song.instruments.length - 1));
    notifyListeners();
  }

  void setEditMode(bool v) {
    editMode = v;
    notifyListeners();
  }

  void setFollow(bool v) {
    follow = v;
    notifyListeners();
  }

  // ------------------------------------------------------------ data entry

  void enterNote(int note) {
    final c = cell;
    _setCell(
      ch,
      row,
      c.copyWith(note: note, inst: _song.instruments.isEmpty ? -1 : inst),
    );
    preview(note);
    _advance();
    notifyListeners();
  }

  void enterOff() {
    _setCell(ch, row, cell.copyWith(note: noteOff, inst: -1));
    _advance();
    notifyListeners();
  }

  void enterCut() {
    _setCell(ch, row, cell.copyWith(note: noteCut, inst: -1));
    _advance();
    notifyListeners();
  }

  void enterHex(int v) {
    final c = cell;
    switch (col) {
      case Col.note:
        return;
      case Col.instHi:
        _setCell(
          ch,
          row,
          c.copyWith(inst: (v << 4) | (math.max(0, c.inst) & 15)),
        );
        col = Col.instLo;
        notifyListeners();
        return;
      case Col.instLo:
        final i = (math.max(0, c.inst) & 0xf0) | v;
        _setCell(ch, row, c.copyWith(inst: i));
        col = Col.instHi;
      case Col.vol:
        _setCell(ch, row, c.copyWith(vol: v));
      case Col.fx:
        final l = v.toRadixString(16).toUpperCase();
        if (effectLetters.contains(l)) {
          _setCell(ch, row, c.copyWith(fx: l));
          col = Col.paramHi;
          notifyListeners();
          return;
        }
        return;
      case Col.paramHi:
        if (c.fx.isEmpty) return;
        _setCell(ch, row, c.copyWith(param: (v << 4) | (c.param & 15)));
        col = Col.paramLo;
        notifyListeners();
        return;
      case Col.paramLo:
        if (c.fx.isEmpty) return;
        _setCell(ch, row, c.copyWith(param: (c.param & 0xf0) | v));
        col = Col.paramHi;
    }
    _advance();
    notifyListeners();
  }

  /// Effect letter typed in the effect column.
  void enterFx(String letter) {
    final l = letter.toUpperCase();
    if (!effectLetters.contains(l)) return;
    _setCell(ch, row, cell.copyWith(fx: l));
    col = Col.paramHi;
    notifyListeners();
  }

  /// Sets a whole effect (from the touch effect picker).
  void setEffect(String letter, int param) {
    _setCell(ch, row, cell.copyWith(fx: letter, param: param.clamp(0, 255)));
    notifyListeners();
  }

  void setVolume(int v) {
    _setCell(ch, row, cell.copyWith(vol: v.clamp(-1, 15)));
    notifyListeners();
  }

  /// Clears what's under the cursor (the field, or the selection).
  void clear() {
    final sel = selection;
    if (sel != null) {
      edit((s) {
        final p = s.patterns[patternIndex];
        for (var c = sel.left; c <= sel.right; c++) {
          for (var r = sel.top; r <= sel.bottom; r++) {
            p.cells[c][r] = Cell.empty;
          }
        }
      });
      return;
    }
    final c = cell;
    final cleared = switch (col) {
      Col.note => c.copyWith(note: noteNone, inst: -1),
      Col.instHi || Col.instLo => c.copyWith(inst: -1),
      Col.vol => c.copyWith(vol: -1),
      _ => Cell(note: c.note, inst: c.inst, vol: c.vol),
    };
    _setCell(ch, row, cleared);
    _advance();
    notifyListeners();
  }

  /// Deletes the row in this channel and pulls the rest up.
  void pullUp() {
    if (row == 0) return;
    row--;
    edit((s) {
      final list = s.patterns[patternIndex].cells[ch];
      list
        ..removeAt(row)
        ..add(Cell.empty);
    });
  }

  /// Inserts an empty row here and pushes the rest down.
  void pushDown() {
    edit((s) {
      final list = s.patterns[patternIndex].cells[ch];
      list
        ..insert(row, Cell.empty)
        ..removeLast();
    });
  }

  Selection _block() => selection ?? Selection(row, ch, row, ch);

  void copy() {
    final b = _block();
    _clip = [
      for (var c = b.left; c <= b.right; c++)
        [for (var r = b.top; r <= b.bottom; r++) pattern.at(c, r)],
    ];
    notifyListeners();
  }

  bool get hasClip => _clip != null;

  /// The clipboard as text (cells "C-4 01 F 037", channels split by |).
  String? get clipText {
    final clip = _clip;
    if (clip == null) return null;
    final rows = clip.first.length;
    return [
      for (var r = 0; r < rows; r++)
        [for (final c in clip) c[r].toString()].join(' | '),
    ].join('\n');
  }

  void setClipText(String text) {
    final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return;
    final cols = lines.first.split('|').length;
    _clip = [
      for (var c = 0; c < cols; c++)
        [
          for (final l in lines)
            () {
              final parts = l.split('|');
              return c < parts.length ? Cell.parse(parts[c]) : Cell.empty;
            }(),
        ],
    ];
  }

  void cut() {
    copy();
    final b = _block();
    selection = b;
    clear();
  }

  void paste() {
    final clip = _clip;
    if (clip == null) return;
    edit((s) {
      final p = s.patterns[patternIndex];
      for (var c = 0; c < clip.length && ch + c < p.channels; c++) {
        for (var r = 0; r < clip[c].length && row + r < p.length; r++) {
          p.cells[ch + c][row + r] = clip[c][r];
        }
      }
    });
  }

  /// Moves notes in the selection (or the cursor's cell) by [semis].
  void transpose(int semis) {
    final b = _block();
    edit((s) {
      final p = s.patterns[patternIndex];
      for (var c = b.left; c <= b.right; c++) {
        for (var r = b.top; r <= b.bottom; r++) {
          final x = p.cells[c][r];
          if (x.note >= minNote) {
            p.cells[c][r] = x.copyWith(
              note: (x.note + semis).clamp(minNote, maxNote),
            );
          }
        }
      }
    });
  }

  // ------------------------------------------------------------- playback

  void playSong() => _play(0, 0, false);
  void playPattern() => _play(orderPos, 0, true);
  void playFromRow() => _play(orderPos, row, false);

  void _play(int order, int row, bool pattern) {
    output.send(PlayMsg(order, row, pattern));
    playing = true;
    playingPattern = pattern;
    playOrder = order;
    playRow = row;
    notifyListeners();
  }

  void stop() {
    output.send(const StopMsg());
    if (playing) {
      playing = false;
      notifyListeners();
    }
  }

  void togglePlay() => playing ? stop() : playSong();

  void preview(int note, {int? channel}) =>
      output.send(NoteMsg(channel ?? ch, note, inst));

  void previewOff({int? channel}) => output.send(OffMsg(channel ?? ch));

  bool isMuted(int c) => solo != null ? solo != c : muted.contains(c);

  void toggleMute(int c) {
    solo = null;
    muted.contains(c) ? muted.remove(c) : muted.add(c);
    _sendMutes();
  }

  void toggleSolo(int c) {
    solo = solo == c ? null : c;
    _sendMutes();
  }

  void _sendMutes() {
    output.send(
      MuteMsg({
        for (var i = 0; i < channels; i++)
          if (isMuted(i)) i,
      }),
    );
    notifyListeners();
  }

  // ----------------------------------------------------------- song setup

  void setMachine(String id) {
    if (id == _song.machine) return;
    final m = machineById(id);
    edit((s) {
      s.machine = m.id;
      for (final p in s.patterns) {
        p.setChannels(m.channels.length);
      }
      for (final i in s.instruments) {
        if (!m.hasPatch(i.patch)) i.patch = _similarPatch(m, i.patch);
      }
    });
    muted.clear();
    solo = null;
    _sendMutes();
  }

  static String _similarPatch(Machine m, String old) {
    final ids = [for (final p in m.info.patches) p.id];
    for (final word in ['noise', 'wave', 'bass', 'tri', 'pulse', 'square']) {
      if (old.contains(word)) {
        final hit = ids.where((i) => i.contains(word)).firstOrNull;
        if (hit != null) return hit;
      }
    }
    return m.channels.first.defaultPatch;
  }

  void setPatternLength(int rows) {
    final r = rows.clamp(1, 256);
    edit((s) {
      s.patterns[patternIndex].resize(r);
      s.rows = r;
    });
  }

  /// Order list: inserts a new empty pattern after the current position.
  void addOrderNew() {
    edit((s) {
      s.patterns.add(Pattern(channels, s.rows));
      s.order.insert(orderPos + 1, s.patterns.length - 1);
    });
    orderPos++;
    notifyListeners();
  }

  /// Order list: repeats the current pattern after this position.
  void addOrderSame() {
    edit((s) => s.order.insert(orderPos + 1, patternIndex));
    orderPos++;
    notifyListeners();
  }

  /// Copies the current pattern into a new one at the next position.
  void duplicatePattern() {
    edit((s) {
      s.patterns.add(s.patterns[patternIndex].clone());
      s.order.insert(orderPos + 1, s.patterns.length - 1);
    });
    orderPos++;
    notifyListeners();
  }

  void removeOrder() {
    if (_song.order.length <= 1) return;
    edit((s) {
      s.order.removeAt(orderPos);
      if (s.loopTo >= s.order.length) s.loopTo = s.order.length - 1;
    });
  }

  void moveOrder(int d) {
    final to = orderPos + d;
    if (to < 0 || to >= _song.order.length) return;
    edit((s) {
      final v = s.order.removeAt(orderPos);
      s.order.insert(to, v);
    });
    orderPos = to;
    notifyListeners();
  }

  /// Changes which pattern plays at the current order position.
  void setOrderPattern(int pattern) {
    edit((s) {
      while (pattern >= s.patterns.length) {
        s.patterns.add(Pattern(channels, s.rows));
      }
      s.order[orderPos] = math.max(0, pattern);
    });
  }

  // ---------------------------------------------------------- instruments

  void addInstrument([Instrument? i]) {
    if (_song.instruments.length >= 256) return;
    edit(
      (s) => s.instruments.add(
        i ??
            Instrument(
              name: 'Instrument ${s.instruments.length + 1}',
              patch: machine.channels[ch].defaultPatch,
            ),
      ),
    );
    inst = _song.instruments.length - 1;
    notifyListeners();
  }

  void removeInstrument(int i) {
    if (i < 0 || i >= _song.instruments.length) return;
    edit((s) {
      s.instruments.removeAt(i);
      // Renumber cells that point at later instruments.
      for (final p in s.patterns) {
        for (final list in p.cells) {
          for (var r = 0; r < list.length; r++) {
            final c = list[r];
            if (c.inst == i) list[r] = c.copyWith(inst: -1);
            if (c.inst > i) list[r] = c.copyWith(inst: c.inst - 1);
          }
        }
      }
    });
  }

  void updateInstrument(int i, void Function(Instrument x) change) {
    if (i < 0 || i >= _song.instruments.length) return;
    edit((s) => change(s.instruments[i]));
  }

  // ---------------------------------------------------------------- effects

  void addFx(EffectKind kind) {
    if (_song.fx.length >= FxChain.maxEffects) return;
    edit((s) => s.fx.add(EffectSpec(kind)));
  }

  void changeFx(EffectSpec spec) => edit((s) {
    final i = s.fx.indexWhere((f) => f.id == spec.id);
    if (i >= 0) s.fx[i] = spec;
  });

  void removeFx(EffectSpec spec) =>
      edit((s) => s.fx.removeWhere((f) => f.id == spec.id));

  void moveFx(int from, int to) => edit((s) {
    final f = s.fx.removeAt(from);
    s.fx.insert(to.clamp(0, s.fx.length), f);
  });

  void setSongValues({
    String? name,
    String? author,
    int? speed,
    int? tempo,
    int? swing,
    Region? region,
    double? timerHz,
    int? loopTo,
    int? highlight,
    int? highlightBar,
    double? master,
  }) {
    edit((s) {
      if (name != null) s.name = name;
      if (author != null) s.author = author;
      if (speed != null) s.speed = speed.clamp(1, 31);
      if (tempo != null) s.tempo = tempo.clamp(32, 255);
      if (swing != null) s.swing = swing.clamp(Song.minSwing, Song.maxSwing);
      if (region != null) s.region = region;
      if (timerHz != null) {
        s.timerHz = timerHz.clamp(Song.minTimerHz, Song.maxTimerHz);
      }
      if (loopTo != null) s.loopTo = loopTo.clamp(0, s.order.length - 1);
      if (highlight != null) s.highlight = highlight.clamp(1, 64);
      if (highlightBar != null) s.highlightBar = highlightBar.clamp(1, 256);
      if (master != null) s.master = master.clamp(0.0, 4.0);
    });
  }

  /// Beats per minute shown for the song (a beat = [Song.highlight] rows).
  double get bpm {
    final fps = machine.fps(_song.region, _song.timerHz);
    final framesPerRow = _song.speed * Song.baseTempo / _song.tempo;
    return fps * 60 / (framesPerRow * _song.highlight);
  }
}
