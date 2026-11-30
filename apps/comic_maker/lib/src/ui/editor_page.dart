import 'dart:async';

import 'package:app_shell/app_shell.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../demo.dart';
import '../editor.dart';
import '../fonts.dart';
import '../model.dart';
import 'actions.dart';
import 'inspector.dart';
import 'page_canvas.dart';

const autosaveFile = 'autosave.json';

/// Loads the last comic (or the sample page on first run) and shows the
/// editor. Changes autosave a moment after each edit.
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.editor, this.fonts});

  /// Ready-made editor / fonts (tests); otherwise loaded from storage.
  final Editor? editor;
  final FontBank? fonts;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Editor? _editor;
  late final FontBank _fonts = widget.fonts ?? FontBank();
  Timer? _save;
  AppStorage? _storage;
  late final AppLifecycleListener _life;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: _flush, onPause: _flush);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _storage = Shell.of(context).storage;
    if (widget.fonts == null) unawaited(_fonts.warmUp());
    if (widget.editor != null) {
      _attach(widget.editor!);
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    Comic comic;
    try {
      final j = await _storage!.readJson(autosaveFile);
      comic = j == null ? demoComic() : Comic.fromJson(j);
    } catch (_) {
      comic = demoComic();
    }
    if (mounted) setState(() => _attach(Editor(comic)));
  }

  void _attach(Editor e) {
    _editor = e;
    e.onChanged = () {
      _save?.cancel();
      _save = Timer(const Duration(milliseconds: 800), _flush);
    };
  }

  void _flush() {
    _save?.cancel();
    final e = _editor, s = _storage;
    if (e == null || s == null) return;
    unawaited(s.writeJson(autosaveFile, e.comic.toJson()).catchError((_) {}));
  }

  @override
  void dispose() {
    _flush();
    _life.dispose();
    if (widget.fonts == null) _fonts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _editor;
    if (e == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return EditorPage(editor: e, fonts: _fonts);
  }
}

class _K extends Intent {
  const _K(this.id, [this.dx = 0, this.dy = 0]);
  final String id;
  final int dx, dy;
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.editor, required this.fonts});
  final Editor editor;
  final FontBank fonts;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  InspectorTab _tab = InspectorTab.page;
  Selection _lastSel = Selection.none;

  Editor get e => widget.editor;

  @override
  void initState() {
    super.initState();
    e.addListener(_selectionMoved);
    _lastSel = e.selection;
    _tab = _tabFor(e.selection, _tab) ?? _tab;
  }

  static InspectorTab? _tabFor(Selection s, InspectorTab current) {
    // Painting keeps its tab while panels are picked.
    if (current == InspectorTab.paint) return null;
    if (s.kind == SelKind.sprite || s.kind == SelKind.letter) {
      return InspectorTab.item;
    }
    if ((s.kind == SelKind.panel || s.kind == SelKind.background) &&
        (current == InspectorTab.item || current == InspectorTab.page)) {
      return InspectorTab.panel;
    }
    return null;
  }

  @override
  void dispose() {
    e.removeListener(_selectionMoved);
    super.dispose();
  }

  /// Follows the selection with the inspector tab.
  void _selectionMoved() {
    final s = e.selection;
    if (s == _lastSel) return;
    _lastSel = s;
    final next = _tabFor(s, _tab);
    if (next != null && next != _tab) _setTab(next);
  }

  void _setTab(InspectorTab t) {
    e.setPainting(t == InspectorTab.paint);
    setState(() => _tab = t);
  }

  bool _typing() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null &&
        ctx.findAncestorStateOfType<EditableTextState>() != null;
  }

  void _key(_K k) {
    switch (k.id) {
      case 'undo':
        e.undo();
      case 'redo':
        e.redo();
      case 'delete':
        e.deleteSelected();
      case 'nudge':
        e.nudge(k.dx, k.dy);
      case 'dup':
        e.duplicateSelected();
      case 'save':
        saveComicFlow(context, e, widget.fonts);
      case 'prev':
        e.goToPage(e.pageIndex - 1);
      case 'next':
        e.goToPage(e.pageIndex + 1);
      case 'esc':
        e.select(Selection.none);
    }
  }

  Map<ShortcutActivator, Intent> get _shortcuts {
    const ctrl = true;
    return {
      const SingleActivator(LogicalKeyboardKey.keyZ, control: ctrl): const _K(
        'undo',
      ),
      const SingleActivator(LogicalKeyboardKey.keyY, control: ctrl): const _K(
        'redo',
      ),
      const SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: ctrl,
        shift: true,
      ): const _K(
        'redo',
      ),
      const SingleActivator(LogicalKeyboardKey.keyS, control: ctrl): const _K(
        'save',
      ),
      const SingleActivator(LogicalKeyboardKey.keyD, control: ctrl): const _K(
        'dup',
      ),
      const SingleActivator(LogicalKeyboardKey.delete): const _K('delete'),
      const SingleActivator(LogicalKeyboardKey.backspace): const _K('delete'),
      const SingleActivator(LogicalKeyboardKey.escape): const _K('esc'),
      const SingleActivator(LogicalKeyboardKey.pageUp): const _K('prev'),
      const SingleActivator(LogicalKeyboardKey.pageDown): const _K('next'),
      for (final (key, dx, dy) in [
        (LogicalKeyboardKey.arrowLeft, -1, 0),
        (LogicalKeyboardKey.arrowRight, 1, 0),
        (LogicalKeyboardKey.arrowUp, 0, -1),
        (LogicalKeyboardKey.arrowDown, 0, 1),
      ]) ...{
        SingleActivator(key): _K('nudge', dx, dy),
        SingleActivator(key, shift: true): _K('nudge', dx * 8, dy * 8),
      },
    };
  }

  bool _enabled(_K k) {
    if (_typing()) return false;
    return switch (k.id) {
      'undo' => e.canUndo,
      'redo' => e.canRedo,
      'delete' || 'dup' => e.sprite != null || e.letter != null,
      'nudge' =>
        e.sprite != null ||
            e.letter != null ||
            e.selection.kind == SelKind.background,
      _ => true,
    };
  }

  Future<void> _menu(String id) async {
    switch (id) {
      case 'new':
        await newComicFlow(context, e);
      case 'open':
        await openComicFlow(context, e);
      case 'save':
        await saveComicFlow(context, e, widget.fonts);
      case 'rename':
        final n = await askText(context, 'Comic name', 'Name', e.comic.name);
        if (n != null) e.setComic((c) => c.name = n);
      case 'sample':
        e.load(demoComic());
      case 'settings':
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
      case 'about':
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const AboutShellPage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final short = size.height < 520;
    return Shortcuts(
      shortcuts: _shortcuts,
      child: Actions(
        actions: {_K: _KeyAction(this)},
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              toolbarHeight: short ? 44 : null,
              titleSpacing: 12,
              title: ListenableBuilder(
                listenable: e,
                builder: (context, _) =>
                    Text(e.comic.name, overflow: TextOverflow.ellipsis),
              ),
              actions: [
                ListenableBuilder(
                  listenable: e,
                  builder: (context, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Undo (Ctrl+Z)',
                        onPressed: e.canUndo ? e.undo : null,
                        icon: const Icon(Icons.undo),
                      ),
                      IconButton(
                        tooltip: 'Redo (Ctrl+Y)',
                        onPressed: e.canRedo ? e.redo : null,
                        icon: const Icon(Icons.redo),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Export',
                  onPressed: () => exportFlow(context, e, widget.fonts),
                  icon: const Icon(Icons.ios_share),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: _menu,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'save',
                      child: Text('Save to Asset Locker (Ctrl+S)'),
                    ),
                    PopupMenuItem(
                      value: 'open',
                      child: Text('Open from Asset Locker…'),
                    ),
                    PopupMenuItem(value: 'new', child: Text('New comic…')),
                    PopupMenuItem(value: 'rename', child: Text('Rename…')),
                    PopupMenuItem(
                      value: 'sample',
                      child: Text('Open the sample page'),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(value: 'settings', child: Text('Settings')),
                    PopupMenuItem(value: 'about', child: Text('About')),
                  ],
                ),
              ],
            ),
            body: SafeArea(top: false, child: _body(context, size)),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Size size) {
    final canvas = ClipRect(
      child: PageCanvas(editor: e, fonts: widget.fonts),
    );
    final inspector = Inspector(
      editor: e,
      fonts: widget.fonts,
      tab: _tab,
      onTab: _setTab,
    );
    final divider = Theme.of(context).dividerColor;
    if (size.width >= 760 || size.width > size.height) {
      final w = size.width >= 760
          ? 340.0
          : (size.width * 0.46).clamp(210.0, 340.0);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: canvas),
          VerticalDivider(width: 1, color: divider),
          SizedBox(width: w, child: inspector),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 11, child: canvas),
        Divider(height: 1, color: divider),
        Expanded(flex: 9, child: inspector),
      ],
    );
  }
}

class _KeyAction extends Action<_K> {
  _KeyAction(this.page);
  final _EditorPageState page;

  @override
  bool isEnabled(_K intent) => page._enabled(intent);

  @override
  Object? invoke(_K intent) {
    page._key(intent);
    return null;
  }
}
