// The main screen: pattern grid, transport, touch pad and the side panels
// (song + order list, instruments, master effects, help), laid out for a
// desktop window, the Retroid Pocket (~450×390 dp, landscape) and phones.
import 'dart:async';

import 'package:app_shell/app_shell.dart';
import 'package:audio_kit/audio_kit.dart';

import 'dart:io' show Platform;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import '../audio/output.dart';
import '../controller.dart';
import '../demos.dart';
import '../keys.dart';
import '../library.dart';
import '../model/machines.dart';
import '../model/song.dart';
import '../song_files.dart';
import 'edit_pad.dart';
import 'instrument_panel.dart';
import 'pattern_view.dart';
import 'song_panel.dart';

const autosaveFile = 'song.json';

enum Pane {
  pattern('Pattern', 'Pattern', Icons.grid_on),
  song('Song', 'Song', Icons.queue_music),
  instruments('Instruments', 'Inst.', Icons.piano),
  effects('Effects', 'FX', Icons.tune),
  help('Help', 'Help', Icons.help_outline);

  const Pane(this.label, this.short, this.icon);
  final String label, short;
  final IconData icon;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.controller, this.output});

  /// For tests: a ready controller (its output is used).
  final TrackerController? controller;
  final TrackerOutput? output;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  TrackerController? _c;
  late TrackerOutput _output;
  AssetInfo? _savedAs;

  /// The open song came from a file or example, not the Locker.
  bool _fromFile = false;
  Pane _pane = Pane.pattern;
  Pane _side = Pane.song;
  Timer? _autosave;
  final _focus = FocusNode(debugLabel: 'pattern');
  final _held = <PhysicalKeyboardKey>{};
  bool _southHeld = false;
  bool _ownsOutput = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _c = widget.controller;
      _output = widget.controller!.output;
      _c!.onSongChanged = _scheduleAutosave;
    } else {
      _output = widget.output ?? SoLoudTrackerOutput();
      _ownsOutput = widget.output == null;
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    final storage = Shell.of(context).storage;
    Song song;
    try {
      final j = await storage.readJson(autosaveFile);
      song = j == null ? gameBoyDemo() : Song.fromJson(j, channelsFor);
    } catch (_) {
      song = gameBoyDemo();
    }
    if (!mounted) return;
    setState(() {
      _c = TrackerController(song, _output)..onSongChanged = _scheduleAutosave;
    });
    try {
      await _output.init();
    } catch (e) {
      _snack('No sound: $e');
    }
  }

  void _scheduleAutosave() {
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 1500), _saveNow);
  }

  Future<void> _saveNow() async {
    final c = _c;
    if (c == null || !mounted) return;
    try {
      await Shell.of(context).storage.writeJson(autosaveFile, c.song.toJson());
    } catch (_) {}
  }

  @override
  void dispose() {
    _autosave?.cancel();
    if (_c != null && widget.controller == null) {
      unawaited(_saveNow());
      _c!.dispose();
    }
    if (_ownsOutput) unawaited(_output.dispose());
    _focus.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  TrackerLibrary get _lib => TrackerLibrary(Shell.of(context).locker);

  Future<bool> _locker() async {
    final l = Shell.of(context).locker;
    return l.ready || await l.connect();
  }

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      _snack('Something went wrong: $e');
    }
  }

  // ------------------------------------------------------------- actions

  Future<String?> _ask(String title, String value, {String label = 'Name'}) {
    final ctl = TextEditingController(text: value);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctl.text),
            child: const Text('OK'),
          ),
        ],
      ),
    ).whenComplete(ctl.dispose);
  }

  Future<void> _rename() async {
    final c = _c!;
    final n = await _ask('Song name', c.song.name);
    if (n == null || n.trim().isEmpty) return;
    final a = await _ask('Author', c.song.author, label: 'Author (optional)');
    c.setSongValues(name: n.trim(), author: a?.trim());
  }

  Future<void> _save({bool asNew = false}) => _guard(() async {
    if (!await _locker()) return;
    final c = _c!;
    if (_savedAs == null || asNew) {
      final n = await _ask('Save song to the Asset Locker', c.song.name);
      if (n == null || n.trim().isEmpty) return;
      c.setSongValues(name: n.trim());
      _savedAs = await _lib.saveSong(c.song);
      _fromFile = false;
    } else {
      _savedAs = await _lib.saveSong(c.song, over: _savedAs);
    }
    _snack('Saved "${c.song.name}"');
  });

  Future<void> _open() => _guard(() async {
    if (!await _locker() || !mounted) return;
    final list = await _lib.songs();
    if (!mounted) return;
    if (list.isEmpty) {
      _snack('No Chip Tracker songs in the Asset Locker yet.');
      return;
    }
    final info = await showDialog<AssetInfo>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Open song'),
        children: [
          for (final a in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, a),
              child: ListTile(
                title: Text(a.name),
                subtitle: Text(
                  '${machineById(a.extra['machine'] as String? ?? 'gb').name}'
                  ' · ${a.created.toLocal().toString().substring(0, 16)}',
                ),
              ),
            ),
        ],
      ),
    );
    if (info == null) return;
    _c!.load(await _lib.loadSong(info));
    _savedAs = info;
    _fromFile = false;
    _snack('Opened "${info.name}"');
  });

  /// Opens a `.chip_song` from anywhere on the device.
  Future<void> _openFile() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          // Android's picker can't filter by an unknown extension.
          if (!Platform.isAndroid)
            const XTypeGroup(
              label: 'Chip Tracker songs',
              extensions: ['chip_song', 'json'],
            ),
        ],
      );
      if (file == null || !mounted) return;
      _adopt(songFromBytes(await file.readAsBytes()), file.name);
    } on FormatException catch (e) {
      _snack("Can't open that file: ${e.message}");
    } catch (e) {
      _snack("Can't open that file: $e");
    }
  }

  Future<void> _openExample() async {
    try {
      final list = await listExamples();
      if (!mounted) return;
      final pick = await showDialog<ExampleSong>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Open example'),
          children: [
            for (final e in list)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, e),
                child: ListTile(
                  title: Text(e.title),
                  subtitle: Text('${e.album} · ${e.track}'),
                ),
              ),
          ],
        ),
      );
      if (pick == null) return;
      _adopt(await loadExample(pick), pick.title);
    } on FormatException catch (e) {
      _snack("Can't open that song: ${e.message}");
    } catch (e) {
      _snack("Can't open that song: $e");
    }
  }

  void _adopt(Song s, String source) {
    _c!.load(s);
    _savedAs = null;
    _fromFile = true;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Opened "${s.name}"'),
          action: SnackBarAction(
            label: 'Import into Locker',
            onPressed: () => unawaited(_import()),
          ),
        ),
      );
  }

  /// Saves the song opened from a file into the Asset Locker.
  Future<void> _import() => _guard(() async {
    if (!await _locker()) return;
    final c = _c!;
    _savedAs = await _lib.saveSong(c.song);
    _fromFile = false;
    _snack('Imported "${c.song.name}" into the Asset Locker');
  });

  Future<void> _newSong() async {
    final id = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('New song for…'),
        children: [
          for (final m in machines)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, m.id),
              child: ListTile(
                title: Text(m.name),
                subtitle: Text(
                  '${m.info.chip}\n${m.channels.map((c) => c.name).join(' · ')}',
                ),
              ),
            ),
        ],
      ),
    );
    if (id == null) return;
    _c!.load(machineById(id).newSong());
    _savedAs = null;
    _fromFile = false;
  }

  void _demo(Song Function() build) {
    _c!.load(build());
    _savedAs = null;
    _fromFile = false;
    _snack('Loaded "${_c!.song.name}"');
  }

  Future<void> _export({required bool mp3, bool share = false}) =>
      _guard(() async {
        if (!await _locker() || !mounted) return;
        final c = _c!;
        c.stop();
        final done = Completer<void>();
        unawaited(
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (context) {
              unawaited(
                done.future.then((_) {
                  if (context.mounted) Navigator.pop(context);
                }),
              );
              return AlertDialog(
                content: Row(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Rendering "${c.song.name}" to ${mp3 ? 'MP3' : 'WAV'}…',
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
        try {
          final (info, e) = await _lib.exportSong(c.song, mp3: mp3);
          done.complete();
          _snack(
            'Saved "${info.name}" (${e.seconds.toStringAsFixed(1)} s) to '
            'Recordings',
          );
          if (share && mounted) {
            await Shell.of(context).exporter.exportFile(
              '${c.song.name}.${mp3 ? 'mp3' : 'wav'}',
              e.bytes,
              mimeType: mp3 ? 'audio/mpeg' : 'audio/wav',
            );
          }
        } finally {
          if (!done.isCompleted) done.complete();
        }
      });

  InstrumentActions get _instActions => InstrumentActions(
    pickWave: () => _guard(() async {
      if (!await _locker() || !mounted) return;
      final list = await _lib.waves();
      if (!mounted) return;
      final info = await _pickFrom('Pick a drawn wave', list);
      if (info == null) return;
      final w = await _lib.loadWave(info);
      _c!.updateInstrument(_c!.inst, (i) => i.wave = w);
    }),
    pickSample: () => _guard(() async {
      if (!await _locker() || !mounted) return;
      final list = await _lib.samples();
      if (!mounted) return;
      final info = await _pickFrom('Pick a WAV sample', list);
      if (info == null) return;
      final s = await _lib.loadSample(info);
      _c!.updateInstrument(_c!.inst, (i) => i.sample = s);
    }),
    save: () => _guard(() async {
      if (!await _locker()) return;
      final c = _c!;
      if (c.song.instruments.isEmpty) return;
      final i = c.song.instruments[c.inst];
      await _lib.saveInstrument(i, c.song.machine);
      _snack('Saved instrument "${i.name}" to Presets');
    }),
    load: () => _guard(() async {
      if (!await _locker() || !mounted) return;
      final list = await _lib.instruments();
      if (!mounted) return;
      final info = await _pickFrom('Load an instrument', list);
      if (info == null) return;
      final i = await _lib.loadInstrument(info);
      _c!.addInstrument(i);
    }),
  );

  Future<AssetInfo?> _pickFrom(String title, List<AssetInfo> list) {
    if (list.isEmpty) {
      _snack('Nothing of that kind in the Asset Locker yet.');
      return Future.value();
    }
    return showDialog<AssetInfo>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: [
          for (final a in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, a),
              child: Text('${a.name}  ·  ${a.app}'),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ keyboard

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final c = _c;
    if (c == null) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final hw = HardwareKeyboard.instance;
    final ctrl = hw.isControlPressed || hw.isMetaPressed;
    final shift = hw.isShiftPressed;
    if (e is KeyUpEvent) {
      if (_held.remove(e.physicalKey)) c.previewOff();
      return KeyEventResult.ignored;
    }
    final down = e is KeyDownEvent;
    if (_southHeld) {
      // Android sends the d-pad as arrow keys: A + direction edits values.
      final dir = switch (k) {
        LogicalKeyboardKey.arrowUp => PadButton.up,
        LogicalKeyboardKey.arrowDown => PadButton.down,
        LogicalKeyboardKey.arrowLeft => PadButton.left,
        LogicalKeyboardKey.arrowRight => PadButton.right,
        _ => null,
      };
      if (dir != null) {
        _onPad(dir);
        return KeyEventResult.handled;
      }
    }
    bool done(void Function() f) {
      f();
      return true;
    }

    final handled = switch (k) {
      _ when ctrl && k == LogicalKeyboardKey.keyZ =>
        down && done(shift ? c.redo : c.undo),
      _ when ctrl && k == LogicalKeyboardKey.keyY => down && done(c.redo),
      _ when ctrl && k == LogicalKeyboardKey.keyC => down && done(c.copy),
      _ when ctrl && k == LogicalKeyboardKey.keyX => down && done(c.cut),
      _ when ctrl && k == LogicalKeyboardKey.keyV => down && done(c.paste),
      _ when ctrl && k == LogicalKeyboardKey.keyA =>
        down && done(shift ? c.selectAll : c.selectChannel),
      _ when ctrl && k == LogicalKeyboardKey.keyS =>
        down && done(() => unawaited(_save())),
      _ when ctrl && k == LogicalKeyboardKey.arrowUp => done(
        () => c.transpose(shift ? 12 : 1),
      ),
      _ when ctrl && k == LogicalKeyboardKey.arrowDown => done(
        () => c.transpose(shift ? -12 : -1),
      ),
      LogicalKeyboardKey.arrowUp => done(() => c.moveRow(-1, select: shift)),
      LogicalKeyboardKey.arrowDown => done(() => c.moveRow(1, select: shift)),
      LogicalKeyboardKey.arrowLeft => done(() => c.moveCol(-1, select: shift)),
      LogicalKeyboardKey.arrowRight => done(() => c.moveCol(1, select: shift)),
      LogicalKeyboardKey.tab => done(() => c.moveChannel(shift ? -1 : 1)),
      LogicalKeyboardKey.pageUp => done(() => c.moveRow(-16, select: shift)),
      LogicalKeyboardKey.pageDown => done(() => c.moveRow(16, select: shift)),
      LogicalKeyboardKey.home => done(() => c.setCursor(row: 0)),
      LogicalKeyboardKey.end => done(
        () => c.setCursor(row: c.pattern.length - 1),
      ),
      LogicalKeyboardKey.delete => done(c.clear),
      LogicalKeyboardKey.backspace => done(c.pullUp),
      LogicalKeyboardKey.insert => done(c.pushDown),
      LogicalKeyboardKey.escape => done(c.clearSelection),
      LogicalKeyboardKey.space => down && done(c.togglePlay),
      LogicalKeyboardKey.f5 => down && done(c.playSong),
      LogicalKeyboardKey.f6 => down && done(c.playPattern),
      LogicalKeyboardKey.f7 => down && done(c.playFromRow),
      LogicalKeyboardKey.f8 => down && done(c.stop),
      LogicalKeyboardKey.numpadDivide ||
      LogicalKeyboardKey.f1 => down && done(() => c.setOctave(c.octave - 1)),
      LogicalKeyboardKey.numpadMultiply ||
      LogicalKeyboardKey.f2 => down && done(() => c.setOctave(c.octave + 1)),
      _ => false,
    };
    if (handled) return KeyEventResult.handled;
    if (ctrl || !down) return KeyEventResult.ignored;
    if (c.col == Col.note) {
      if (k == LogicalKeyboardKey.digit1) {
        c.enterOff();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.backslash ||
          k == LogicalKeyboardKey.backquote) {
        c.enterCut();
        return KeyEventResult.handled;
      }
      final n = noteForKey(e.physicalKey, c.octave);
      if (n != null) {
        _held.add(e.physicalKey);
        c.editMode && !c.playing ? c.enterNote(n) : c.preview(n);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (c.col == Col.fx) {
      final l = k.keyLabel.toUpperCase();
      if (l.length == 1 && effectLetters.contains(l)) {
        c.enterFx(l);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    final h = hexForKey(k);
    if (h != null) {
      c.enterHex(h);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ---------------------------------------------------------- controller

  int _lastNote = 60;

  void _onPad(PadButton b) {
    final c = _c;
    if (c == null) return;
    if (_southHeld && b.isDirection) {
      // Hold A (✕) and press a direction to change the value under the
      // cursor, like a handheld tracker.
      final cell = c.cell;
      final up = b == PadButton.up || b == PadButton.right;
      final big = b == PadButton.left || b == PadButton.right;
      switch (c.col) {
        case Col.note:
          final base = cell.note >= minNote ? cell.note : _lastNote;
          final n = (base + (up ? 1 : -1) * (big ? 12 : 1)).clamp(
            minNote,
            maxNote,
          );
          _lastNote = n;
          final row = c.row;
          final step = c.step;
          c.step = 0;
          c.enterNote(n);
          c.step = step;
          c.setCursor(row: row);
        case Col.vol:
          c.setVolume(
            ((cell.vol < 0 ? 15 : cell.vol) + (up ? 1 : -1)).clamp(0, 15),
          );
        case Col.instHi || Col.instLo:
          final i =
              (cell.inst < 0 ? c.inst : cell.inst) +
              (up ? 1 : -1) * (big ? 16 : 1);
          final clamped = i.clamp(0, c.song.instruments.length - 1);
          c.setInstrument(clamped);
          c.edit(
            (s) => s.patterns[c.patternIndex].cells[c.ch][c.row] = cell
                .copyWith(inst: clamped),
          );
        case Col.fx:
          final letters = effectLetters;
          final at = cell.fx.isEmpty ? -1 : letters.indexOf(cell.fx);
          final next = (at + (up ? 1 : -1)) % letters.length;
          c.setEffect(
            letters[next < 0 ? letters.length - 1 : next],
            cell.param,
          );
        case Col.paramHi || Col.paramLo:
          if (cell.fx.isEmpty) return;
          c.setEffect(
            cell.fx,
            (cell.param + (up ? 1 : -1) * (big ? 16 : 1)).clamp(0, 255),
          );
      }
      return;
    }
    switch (b) {
      case PadButton.up:
        c.moveRow(-1);
      case PadButton.down:
        c.moveRow(1);
      case PadButton.left:
        c.moveCol(-1);
      case PadButton.right:
        c.moveCol(1);
      case PadButton.south:
        _southHeld = true;
        if (c.col == Col.note && c.cell.note == noteNone) {
          c.enterNote(_lastNote);
          c.moveRow(-c.step);
        } else if (c.cell.note >= minNote) {
          _lastNote = c.cell.note;
          c.preview(c.cell.note);
        }
      case PadButton.east:
        c.clear();
      case PadButton.west:
        c.togglePlay();
      case PadButton.north:
        c.enterOff();
      case PadButton.l1:
        c.moveChannel(-1);
      case PadButton.r1:
        c.moveChannel(1);
      case PadButton.l2:
        c.moveRow(-16);
      case PadButton.r2:
        c.moveRow(16);
      case PadButton.start:
        c.playing ? c.stop() : c.playSong();
      case PadButton.select:
        c.playing ? c.stop() : c.playPattern();
      default:
        break;
    }
  }

  void _onPadRelease(PadButton b) {
    if (b == PadButton.south) {
      _southHeld = false;
      _c?.previewOff();
    }
  }

  // ---------------------------------------------------------------- build

  List<Widget> _menu(TrackerController c) => [
    IconButton(
      tooltip: 'Undo (Ctrl+Z)',
      icon: const Icon(Icons.undo),
      onPressed: c.canUndo ? c.undo : null,
    ),
    IconButton(
      tooltip: 'Redo (Ctrl+Y)',
      icon: const Icon(Icons.redo),
      onPressed: c.canRedo ? c.redo : null,
    ),
    _songMenu(),
  ];

  Widget _songMenu() => PopupMenuButton<String>(
    tooltip: 'Song menu',
    onSelected: (v) {
      switch (v) {
        case 'new':
          unawaited(_newSong());
        case 'open':
          unawaited(_open());
        case 'openfile':
          unawaited(_openFile());
        case 'example':
          unawaited(_openExample());
        case 'import':
          unawaited(_import());
        case 'save':
          unawaited(_save());
        case 'saveas':
          unawaited(_save(asNew: true));
        case 'wav':
          unawaited(_export(mp3: false));
        case 'mp3':
          unawaited(_export(mp3: true));
        case 'sharewav':
          unawaited(_export(mp3: false, share: true));
        case 'sharemp3':
          unawaited(_export(mp3: true, share: true));
        case 'settings':
          unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          );
        case 'about':
          unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutShellPage()),
            ),
          );
        default:
          if (v.startsWith('demo')) {
            _demo(demoSongs[int.parse(v.substring(4))].$3);
          }
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(value: 'new', child: Text('New song…')),
      const PopupMenuItem(value: 'open', child: Text('Open from Locker…')),
      const PopupMenuItem(value: 'openfile', child: Text('Open song file…')),
      const PopupMenuItem(value: 'example', child: Text('Open example…')),
      if (_fromFile)
        const PopupMenuItem(value: 'import', child: Text('Import into Locker')),
      const PopupMenuItem(value: 'save', child: Text('Save (Ctrl+S)')),
      const PopupMenuItem(value: 'saveas', child: Text('Save as new…')),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'wav', child: Text('Export WAV to Locker')),
      const PopupMenuItem(value: 'mp3', child: Text('Export MP3 to Locker')),
      const PopupMenuItem(value: 'sharewav', child: Text('Share WAV…')),
      const PopupMenuItem(value: 'sharemp3', child: Text('Share MP3…')),
      const PopupMenuDivider(),
      for (var i = 0; i < demoSongs.length; i++)
        PopupMenuItem(
          value: 'demo$i',
          child: Text('Demo: ${demoSongs[i].$1} (${demoSongs[i].$2})'),
        ),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'settings', child: Text('Settings')),
      const PopupMenuItem(value: 'about', child: Text('About')),
    ],
  );

  Widget _transport(
    TrackerController c, {
    required bool compact,
    bool undo = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final dense = VisualDensity(
      horizontal: compact ? -4 : -2,
      vertical: compact ? -4 : -2,
    );
    IconButton btn(
      IconData i,
      String tip,
      VoidCallback? f, {
      bool on = false,
    }) => IconButton(
      tooltip: tip,
      visualDensity: dense,
      isSelected: on,
      color: on ? scheme.primary : null,
      icon: Icon(i, size: compact ? 20 : 24),
      onPressed: f,
    );
    final instName = c.song.instruments.isEmpty
        ? '—'
        : '${hex(c.inst, 2)} ${c.song.instruments[c.inst].name}';
    return Material(
      color: scheme.surfaceContainer,
      child: SizedBox(
        height: compact ? 36 : 48,
        child: Row(
          children: [
            btn(
              Icons.play_arrow,
              'Play song (F5)',
              c.playSong,
              on: c.playing && !c.playingPattern,
            ),
            btn(
              Icons.repeat_one,
              'Loop this pattern (F6)',
              c.playPattern,
              on: c.playing && c.playingPattern,
            ),
            if (!compact)
              btn(Icons.redo, 'Play from this row (F7)', c.playFromRow),
            btn(Icons.stop, 'Stop (F8)', c.playing ? c.stop : null),
            if (undo) ...[
              btn(Icons.undo, 'Undo', c.canUndo ? c.undo : null),
              btn(Icons.redo, 'Redo', c.canRedo ? c.redo : null),
            ],
            btn(
              Icons.fiber_manual_record,
              c.editMode
                  ? 'Editing: keys write notes'
                  : 'Jamming: keys only play',
              () => c.setEditMode(!c.editMode),
              on: c.editMode,
            ),
            btn(
              Icons.swap_vert,
              c.follow ? 'Following the playback' : 'Not following',
              () => c.setFollow(!c.follow),
              on: c.follow,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: PopupMenuButton<int>(
                tooltip: 'Instrument for new notes',
                initialValue: c.inst,
                onSelected: c.setInstrument,
                itemBuilder: (context) => [
                  for (var i = 0; i < c.song.instruments.length; i++)
                    PopupMenuItem(
                      value: i,
                      child: Text('${hex(i, 2)} ${c.song.instruments[i].name}'),
                    ),
                ],
                // Tight toolbars (and wider fonts) may leave less room than
                // the icon needs: clip rather than overflow.
                child: ClipRect(
                  child: Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Icon(Icons.piano, size: compact ? 16 : 18),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        flex: 8,
                        child: Text(
                          instName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: compact ? 12 : 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!compact) ...[
              Text('Oct ${c.octave}'),
              btn(Icons.remove, 'Octave down', () => c.setOctave(c.octave - 1)),
              btn(Icons.add, 'Octave up', () => c.setOctave(c.octave + 1)),
              Text('Step ${c.step}'),
              btn(Icons.remove, 'Step less', () => c.setStep(c.step - 1)),
              btn(Icons.add, 'Step more', () => c.setStep(c.step + 1)),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '${hex(c.viewOrder, 2)}/${hex(c.song.order.length - 1, 2)}'
                ' · ${hex(c.viewRow, 2)}',
                style: TextStyle(
                  fontFamily: monoFamily,
                  fontFamilyFallback: monoFallback,
                  fontSize: compact ? 12 : 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paneBody(TrackerController c, Pane p) => switch (p) {
    Pane.pattern => PatternView(c: c),
    Pane.song => SongPanel(c: c, onRename: _rename),
    Pane.instruments => InstrumentPanel(c: c, actions: _instActions),
    Pane.effects => ListenableBuilder(
      listenable: c,
      builder: (context, _) => EffectChainEditor(
        effects: c.song.fx,
        onAdd: c.addFx,
        onChanged: c.changeFx,
        onRemove: c.removeFx,
        onMove: c.moveFx,
      ),
    ),
    Pane.help => const _Help(),
  };

  Widget _patternArea(
    TrackerController c, {
    required bool compact,
    required double piano,
    required double buttons,
    int octaves = 2,
    bool pad = true,
  }) {
    return PadListener(
      onButton: _onPad,
      onRelease: _onPadRelease,
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _focus.requestFocus(),
          child: Column(
            children: [
              Expanded(
                child: PatternView(c: c, compact: compact),
              ),
              if (pad)
                EditPad(
                  c: c,
                  pianoHeight: piano,
                  buttonHeight: buttons,
                  octaves: octaves,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 1000;
          final handheld = !wide && box.maxWidth > box.maxHeight;
          final compact = handheld || box.maxWidth < 600;
          final title = Text(
            c.song.name,
            overflow: TextOverflow.ellipsis,
            style: handheld ? const TextStyle(fontSize: 16) : null,
          );
          final subtitle =
              '${c.machine.name} · ${c.machine.channels.length} ch';
          final appBar = AppBar(
            toolbarHeight: handheld ? 40 : null,
            title: handheld
                ? title
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
            actions: _menu(c),
          );
          if (wide) {
            return Scaffold(
              appBar: appBar,
              body: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _transport(c, compact: false),
                        Expanded(
                          child: _patternArea(
                            c,
                            compact: false,
                            piano: 88,
                            buttons: 40,
                            octaves: 3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  SizedBox(
                    width: 380,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: SegmentedButton<Pane>(
                            showSelectedIcon: false,
                            segments: [
                              for (final p in Pane.values.skip(1))
                                ButtonSegment(
                                  value: p,
                                  icon: Icon(p.icon, size: 18),
                                  tooltip: p.label,
                                  label: Text(
                                    p.short,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                            selected: {_side},
                            onSelectionChanged: (v) =>
                                setState(() => _side = v.first),
                          ),
                        ),
                        Expanded(child: _paneBody(c, _side)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          final body = _pane == Pane.pattern
              ? _patternArea(
                  c,
                  compact: compact,
                  piano: handheld ? 56 : 110,
                  buttons: handheld ? 30 : 46,
                  octaves: handheld ? 2 : 1,
                )
              : _paneBody(c, _pane);
          if (handheld) {
            // The Retroid's screen is only ~390 dp tall: no app bar, the
            // song menu sits on the rail and undo/redo in the transport.
            return Scaffold(
              body: SafeArea(
                child: Row(
                  children: [
                    NavigationRail(
                      minWidth: 44,
                      selectedIndex: _pane.index,
                      labelType: NavigationRailLabelType.none,
                      groupAlignment: -1,
                      leading: _songMenu(),
                      onDestinationSelected: (i) =>
                          setState(() => _pane = Pane.values[i]),
                      destinations: [
                        for (final p in Pane.values)
                          NavigationRailDestination(
                            icon: Icon(p.icon, size: 20),
                            label: Text(p.label),
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Column(
                        children: [
                          _transport(c, compact: true, undo: true),
                          Expanded(child: body),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return Scaffold(
            appBar: appBar,
            body: Column(
              children: [
                _transport(c, compact: compact),
                Expanded(child: body),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              height: 60,
              selectedIndex: _pane.index,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) =>
                  setState(() => _pane = Pane.values[i]),
              destinations: [
                for (final p in Pane.values)
                  NavigationDestination(icon: Icon(p.icon), label: p.label),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Help extends StatelessWidget {
  const _Help();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const mono = TextStyle(
      fontFamily: monoFamily,
      fontFamilyFallback: monoFallback,
      fontSize: 13,
    );
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text('Effects', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        for (final l in effectLetters.split(''))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(effectHelp[l]!, style: mono),
          ),
        const SizedBox(height: 4),
        const Text(
          'Effects keep going until set to 00. Everything runs once per '
          'video frame, and pitch and volume land on what the chip\'s '
          'registers can really do.',
        ),
        const Divider(),
        Text('Keyboard', style: theme.textTheme.titleSmall),
        for (final (k, what) in keyHelp)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: k,
                    style: mono.copyWith(fontWeight: FontWeight.bold),
                  ),
                  TextSpan(text: '  $what'),
                ],
              ),
            ),
          ),
        const Divider(),
        Text('Controller', style: theme.textTheme.titleSmall),
        const Text(
          'D-pad moves · A (✕) on an empty note puts the last note, hold A '
          'and press up/down (±1) or left/right (±12 / ±16) to change the '
          'value · B (○) clears · Y (△) note release · X (□) play/stop · '
          'L1/R1 channel · L2/R2 jump 16 rows · Start plays the song, '
          'Select loops the pattern.',
        ),
      ],
    );
  }
}
