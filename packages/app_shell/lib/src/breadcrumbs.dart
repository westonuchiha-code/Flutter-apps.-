import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// The app's last actions, kept so a crash report can say what was going
/// on: `Breadcrumbs.note('picked hat texture: denim')`.
///
/// The last [capacity] notes are kept in a ring and, once [attach]ed to a
/// file (CrashCatcher does that at start), written to it on every note
/// with one small synchronous write, so they are on disk even if the
/// process dies the next moment. The same note repeated is counted
/// ("(x3)") instead of filling the ring.
class Breadcrumbs {
  Breadcrumbs._();

  static const capacity = 60;
  static const maxLength = 140;

  static final List<_Crumb> _ring = [];
  static final _spaces = RegExp(r'\s+');
  static RandomAccessFile? _file;

  /// The clock (tests set their own).
  static DateTime Function() clock = DateTime.now;

  /// When the user last did something (a key, a tap, a controller button):
  /// set by [noteInput]. The frame watchdog uses it.
  static DateTime? lastInputAt;

  /// Adds a note.
  static void note(String what) {
    var text = what.replaceAll(_spaces, ' ').trim();
    if (text.length > maxLength) {
      text = '${text.substring(0, maxLength - 3)}...';
    }
    final now = clock();
    final last = _ring.isEmpty ? null : _ring.last;
    if (last != null && last.text == text) {
      last.time = now;
      last.count++;
    } else {
      _ring.add(_Crumb(now, text));
      if (_ring.length > capacity) _ring.removeAt(0);
    }
    _write();
  }

  /// Adds a note of something the user did (see [lastInputAt]).
  static void noteInput(String what) {
    lastInputAt = clock();
    note(what);
  }

  /// The notes, oldest first, as written to the file.
  static List<String> get lines => [for (final c in _ring) c.line];

  /// Writes the notes to [file] from now on (it is emptied first, so read
  /// the last run's notes before).
  static void attach(File file) {
    detach();
    try {
      file.parent.createSync(recursive: true);
      _file = file.openSync(mode: FileMode.write);
    } catch (_) {
      _file = null;
    }
    _write();
  }

  static void detach() {
    try {
      _file?.closeSync();
    } catch (_) {}
    _file = null;
  }

  /// What changed between two JSON values (a design before and after), as
  /// "hat.texture=denim, top.colour=#FF8800" (at most [max] changes, then
  /// "+N more"); empty if nothing did.
  static String describeChange(Object? before, Object? after, {int max = 4}) {
    final a = <String, String>{}, b = <String, String>{};
    _flatten('', before, a);
    _flatten('', after, b);
    final changed = <String>[
      for (final e in b.entries)
        if (a[e.key] != e.value) '${e.key}=${e.value}',
      for (final k in a.keys)
        if (!b.containsKey(k)) '$k removed',
    ];
    if (changed.length <= max) return changed.join(', ');
    return '${changed.take(max).join(', ')} +${changed.length - max} more';
  }

  static void _flatten(String key, Object? v, Map<String, String> out) {
    String join(Object k) => key.isEmpty ? '$k' : '$key.$k';
    if (v is Map) {
      for (final e in v.entries) {
        _flatten(join(e.key as Object), e.value, out);
      }
    } else if (v is List) {
      for (var i = 0; i < v.length; i++) {
        _flatten(join(i), v[i], out);
      }
      if (v.isEmpty) out[key] = '[]';
    } else {
      out[key] = '$v';
    }
  }

  /// The notes in a file written by [attach].
  static List<String> parse(String text) => [
    for (final l in const LineSplitter().convert(text))
      if (l.trim().isNotEmpty) l,
  ];

  static void _write() {
    final f = _file;
    if (f == null) return;
    try {
      final bytes = utf8.encode(lines.join('\n'));
      f.setPositionSync(0);
      f.writeFromSync(bytes);
      f.truncateSync(bytes.length);
    } catch (_) {
      // Breadcrumbs never get in the way.
    }
  }

  @visibleForTesting
  static void reset() {
    detach();
    _ring.clear();
    lastInputAt = null;
    clock = DateTime.now;
  }
}

class _Crumb {
  _Crumb(this.time, this.text);
  DateTime time;
  final String text;
  int count = 1;

  String get line {
    String two(int v) => v.toString().padLeft(2, '0');
    final ms = time.millisecond.toString().padLeft(3, '0');
    final t = '${two(time.hour)}:${two(time.minute)}:${two(time.second)}.$ms';
    return count > 1 ? '$t $text (x$count)' : '$t $text';
  }
}
