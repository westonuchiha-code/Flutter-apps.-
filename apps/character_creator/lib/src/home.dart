import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'catalog.dart';
import 'controller.dart';
import 'library.dart';
import 'moves_picker.dart';
import 'render.dart';
import 'rides/ride_controller.dart';
import 'rides/ride_render.dart';
import 'rides/ride_stage.dart';
import 'rides/ride_tabs.dart';
import 'sfx.dart';
import 'stage.dart';
import 'subject.dart';
import 'tabs.dart';
import 'theme.dart';
import 'widgets.dart';

// Ride mode's screen (RideHome), which shares this file's private widgets.
part 'rides/ride_home.dart';

/// How the screen is laid out.
enum Fit {
  /// Desktop or tablet: preview right, options left, title bar on top.
  wide,

  /// The Retroid Pocket Classic and other small landscape screens.
  compact,

  /// A phone held upright: preview on top, options in a sheet below.
  tall,
}

Fit fitOf(Size s) {
  if (s.height > s.width * 1.15) return Fit.tall;
  if (s.width < 760 || s.height < 520) return Fit.compact;
  return Fit.wide;
}

/// The Character Creator.
class CreatorHome extends StatefulWidget {
  const CreatorHome({
    super.key,
    this.controller,
    this.sfx,
    this.library,
    this.startCategory = 0,
    this.startSub = 0,
    this.startSubject = SubjectKind.character,
    this.rideLibrary,
    this.rideController,
  });
  final CreatorController? controller;
  final Sfx? sfx;
  final CharacterLibrary? library;
  final int startCategory, startSub;

  /// What it opens on: the character, or ride mode (then [startCategory]
  /// and [startSub] are the ride's).
  final SubjectKind startSubject;
  final RideLibrary? rideLibrary;
  final RideController? rideController;

  @override
  State<CreatorHome> createState() => CreatorHomeState();
}

class CreatorHomeState extends State<CreatorHome> {
  late final CreatorController ctl = widget.controller ?? CreatorController();
  late final Sfx sfx = widget.sfx ?? Sfx();
  CharacterLibrary? _library;
  final cam = StageCam();
  final _stageKey = GlobalKey<CharacterStageState>();
  final _panelScroll = ScrollController();
  late final bool _startOnRide = widget.startSubject == SubjectKind.rides;
  late int cat = _startOnRide ? 0 : widget.startCategory;
  late final List<int> _sub = [
    for (var i = 0; i < categories.length; i++)
      !_startOnRide && i == widget.startCategory ? widget.startSub : 0,
  ];

  // ---- ride mode (rides/ride_home.dart)

  /// What is being made: the character (this screen) or a ride
  /// ([RideHome], which keeps its state in [rides]).
  late SubjectKind subject = widget.startSubject;
  late final rides = RideSession(
    library: widget.rideLibrary,
    controller: widget.rideController,
    category: _startOnRide ? widget.startCategory : 0,
    page: _startOnRide ? widget.startSub : 0,
  );

  void setSubject(SubjectKind k) {
    if (k == subject) return;
    ctl.endPreview();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => subject = k);
    sfx.play(Blip.tab);
  }

  // ----
  FacetLook look = FacetLook.ps1;
  bool light = false;
  bool _padMode = false;
  double _split = 0.42;
  final _root = FocusNode(debugLabel: 'creator');
  final _panelFocus = FocusNode(debugLabel: 'panel', skipTraversal: true);

  /// Puts the cursor on the first thing in the options panel.
  void _focusPanel() {
    for (final n in _panelFocus.descendants) {
      if (n.canRequestFocus && !n.skipTraversal && n.context != null) {
        n.requestFocus();
        return;
      }
    }
  }

  late final _name = TextEditingController(text: ctl.design.name);

  Category get category => categories[cat];
  SubTab get sub => category.subs[_sub[cat]];

  @override
  void initState() {
    super.initState();
    ctl.addListener(_changed);
    cam.go(sub.framing, orbit: sub.orbit);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_library == null) {
      _library = widget.library ?? CharacterLibrary(Shell.of(context).storage);
      if (!_library!.loaded) _library!.load();
    }
  }

  @override
  void dispose() {
    ctl.removeListener(_changed);
    _panelScroll.dispose();
    _name.dispose();
    _root.dispose();
    _panelFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (ctl.design.name != _name.text && !_editingName) {
      _name.text = ctl.design.name;
    }
    final p = ctl.problem;
    if (p != null) {
      ctl.problem = null;
      sfx.play(Blip.error);
      _snack('Can\'t wear that: $p');
    }
    setState(() {});
  }

  bool get _editingName =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ------------------------------------------------------------ navigation

  void goCategory(int i, {int? subIndex}) {
    final n = categories.length;
    setState(() {
      cat = (i % n + n) % n;
      if (subIndex != null) _sub[cat] = subIndex;
    });
    ctl.endPreview();
    cam.go(sub.framing, orbit: sub.orbit);
    sfx.play(Blip.tab);
    if (_panelScroll.hasClients) _panelScroll.jumpTo(0);
  }

  void goSub(int i) {
    final n = category.subs.length;
    setState(() => _sub[cat] = (i % n + n) % n);
    ctl.endPreview();
    cam.go(sub.framing, orbit: sub.orbit);
    sfx.play(Blip.tab);
    if (_panelScroll.hasClients) _panelScroll.jumpTo(0);
  }

  void _randomise([Shuffle? what]) {
    ctl.randomise(what ?? category.shuffle);
    sfx.play(Blip.random);
  }

  void _cycleView() {
    final order = [Framing.full, Framing.face, Framing.back];
    final i = order.indexOf(cam.shot);
    cam.go(order[(i + 1) % order.length]);
    setState(() {});
  }

  void _toggleLook() => setState(
    () => look = look == FacetLook.ps1 ? FacetLook.clean : FacetLook.ps1,
  );

  bool _inText() => _editingName;

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_padMode && !_isPadKey(e.logicalKey)) setState(() => _padMode = false);
    if (_inText()) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (ctrl && k == LogicalKeyboardKey.keyZ) {
      shift ? ctl.redo() : ctl.undo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyY) {
      ctl.redo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyS) {
      save();
      return KeyEventResult.handled;
    }
    if (ctrl) return KeyEventResult.ignored;
    switch (k) {
      case LogicalKeyboardKey.keyQ:
      case LogicalKeyboardKey.pageUp:
        goCategory(cat - 1);
      case LogicalKeyboardKey.keyE:
      case LogicalKeyboardKey.pageDown:
        goCategory(cat + 1);
      case LogicalKeyboardKey.bracketLeft:
        goSub(_sub[cat] - 1);
      case LogicalKeyboardKey.bracketRight:
        goSub(_sub[cat] + 1);
      case LogicalKeyboardKey.keyR:
        _randomise(shift ? Shuffle.all : null);
      case LogicalKeyboardKey.keyV:
        _cycleView();
      case LogicalKeyboardKey.keyP:
        _toggleLook();
      case LogicalKeyboardKey.keyA:
        cam.drag(-40, 0);
      case LogicalKeyboardKey.keyD:
        cam.drag(40, 0);
      case LogicalKeyboardKey.keyW:
        cam.zoom(1.15);
      case LogicalKeyboardKey.keyS:
        cam.zoom(1 / 1.15);
      case LogicalKeyboardKey.home:
        cam.reset();
      case LogicalKeyboardKey.gameButtonLeft1:
        _pad(PadButton.l1);
      case LogicalKeyboardKey.gameButtonRight1:
        _pad(PadButton.r1);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  bool _isPadKey(LogicalKeyboardKey k) => k.keyLabel.startsWith('Game');

  /// A controller button.
  void handlePad(PadButton b) => _pad(b);

  void _pad(PadButton b) {
    if (!_padMode) setState(() => _padMode = true);
    final focus = FocusManager.instance.primaryFocus;
    switch (b) {
      case PadButton.up:
      case PadButton.down:
      case PadButton.left:
      case PadButton.right:
        if (focus is AdjustNode &&
            (b == PadButton.left || b == PadButton.right)) {
          focus.onAdjust?.call(b == PadButton.left ? -1 : 1);
          sfx.play(Blip.move);
          return;
        }
        final dir = switch (b) {
          PadButton.up => TraversalDirection.up,
          PadButton.down => TraversalDirection.down,
          PadButton.left => TraversalDirection.left,
          _ => TraversalDirection.right,
        };
        if (focus == null ||
            focus.context == null ||
            focus is FocusScopeNode ||
            focus == _root) {
          _focusPanel();
        } else {
          focus.focusInDirection(dir);
        }
        sfx.play(Blip.move);
      case PadButton.south:
        final c = focus?.context;
        if (c != null) {
          Actions.maybeInvoke(c, const ActivateIntent());
          sfx.play(Blip.select);
        }
      case PadButton.east:
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).maybePop();
        } else {
          ctl.endPreview();
          if (_panelScroll.hasClients) _panelScroll.jumpTo(0);
          _root.requestFocus();
        }
        sfx.play(Blip.back);
      case PadButton.l1:
        goCategory(cat - 1);
      case PadButton.r1:
        goCategory(cat + 1);
      case PadButton.l2:
        goSub(_sub[cat] - 1);
      case PadButton.r2:
        goSub(_sub[cat] + 1);
      case PadButton.west:
        _randomise();
      case PadButton.north:
        _cycleView();
      case PadButton.l3:
        cam.drag(-80, 0);
      case PadButton.r3:
        cam.drag(80, 0);
      case PadButton.select:
        _toggleLook();
      case PadButton.start:
        _menu();
    }
  }

  // ------------------------------------------------------------ actions

  Future<Uint8List?> _png(int size) async {
    final st = _stageKey.currentState;
    if (st == null) return null;
    final img = await st.snapshot(
      ui.Size(size + 0.0, size + 0.0),
      pose: stagePlay.portrait,
    );
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  Future<void> save() async {
    final d = ctl.design;
    final services = Shell.of(context);
    await _library!.save(d);
    final thumb = await _png(256);
    final locker = services.locker;
    if (!locker.ready && !await locker.connect()) {
      sfx.play(Blip.save);
      _snack('Saved "${d.name}" on this device');
      return;
    }
    await locker.save(
      type: AssetType.preset,
      name: d.name,
      bytes: characterBytes(d),
      extension: 'json',
      tags: const ['character', 'character creator'],
      thumbnail: thumb,
      extra: const {'kind': CharacterDesign.kind},
    );
    sfx.play(Blip.save);
    _snack('Saved "${d.name}" (Asset Locker: Presets)');
  }

  Future<void> loadFromLocker() async {
    final locker = Shell.of(context).locker;
    if (!locker.ready && !await locker.connect()) return;
    if (!mounted) return;
    final info = await pickFromLocker(
      context,
      locker,
      types: const [AssetType.preset],
    );
    if (info == null) return;
    final bytes = await locker.read(info);
    if (bytes == null) return;
    try {
      if (isRideBytes(bytes)) {
        // (A ride: the creator goes over to it.)
        rides.ctl.load(rideFromBytes(bytes));
        setSubject(SubjectKind.rides);
        return;
      }
      ctl.load(characterFromBytes(bytes));
      sfx.play(Blip.select);
    } on FormatException catch (e) {
      _snack('Not a character or a ride: ${e.message}');
    }
  }

  Future<void> exportGlb() async {
    final services = Shell.of(context);
    final d = ctl.design;
    final model = await Studio.of(context).factory.build(d, look);
    final glb = exportFacetGlb(model);
    final msg = await services.exporter.exportFile(
      '${_fileName(d.name)}.glb',
      glb,
      mimeType: 'model/gltf-binary',
    );
    final locker = services.locker;
    if (locker.ready) {
      await locker.save(
        type: AssetType.model,
        name: d.name,
        bytes: glb,
        extension: 'glb',
        tags: const ['character', 'character creator'],
        thumbnail: await _png(256),
      );
    }
    if (msg != null) _snack(msg);
  }

  Future<void> exportPng() async {
    final services = Shell.of(context);
    final png = await _png(1024);
    if (png == null) return;
    final msg = await services.exporter.exportFile(
      '${_fileName(ctl.design.name)}.png',
      png,
      mimeType: 'image/png',
    );
    if (msg != null) _snack(msg);
  }

  String _fileName(String s) {
    final f = s.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim();
    return f.isEmpty ? 'character' : f;
  }

  Future<void> _menu() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        child: SimpleDialog(
          title: Text('MENU', style: Cc.head(22)),
          children: [
            for (final (id, icon, label) in [
              ('save', Icons.save_outlined, 'Save character'),
              ('load', Icons.folder_open_outlined, 'Load from Asset Locker'),
              ('glb', Icons.view_in_ar_outlined, 'Export 3D model (.glb)'),
              ('png', Icons.image_outlined, 'Export picture (.png)'),
              ('random', Icons.casino_outlined, 'Randomise everything'),
              ('ride', Icons.skateboarding, 'Make a ride'),
              ('settings', Icons.settings_outlined, 'Settings'),
              ('about', Icons.info_outline, 'About'),
            ])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, id),
                child: Row(
                  children: [
                    Icon(icon, color: Cc.amber, size: 20),
                    const SizedBox(width: 12),
                    Text(label, style: Cc.label(15)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'save':
        await save();
      case 'load':
        await loadFromLocker();
      case 'glb':
        await exportGlb();
      case 'png':
        await exportPng();
      case 'random':
        _randomise(Shuffle.all);
      case 'ride':
        setSubject(SubjectKind.rides);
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

  // ------------------------------------------------------------ building

  @override
  Widget build(BuildContext context) {
    if (subject == SubjectKind.rides) {
      return RideHome(
        session: rides,
        sfx: sfx,
        onCharacter: () => setSubject(SubjectKind.character),
        onLoadCharacter: (d) {
          ctl.load(d);
          setSubject(SubjectKind.character);
        },
      );
    }
    return PadListener(
      onButton: _pad,
      child: Focus(
        focusNode: _root,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: Cc.ink,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => switch (fitOf(box.biggest)) {
                Fit.wide => _wide(box.biggest),
                Fit.compact => _compact(box.biggest),
                Fit.tall => _tall(box.biggest),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _stage() => ListenableBuilder(
    listenable: stagePlay,
    builder: (context, _) => CharacterStage(
      key: _stageKey,
      controller: ctl,
      cam: cam,
      look: look,
      light: light,
      move: stagePlay.move,
    ),
  );

  Widget _wide(Size s) {
    final panelW = (s.width * 0.42).clamp(360.0, 600.0);
    return Column(
      children: [
        _titleBar(),
        _categoryBar(big: true),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: panelW, child: _panel()),
                const SizedBox(width: 10),
                Expanded(child: _stageFrame(big: true)),
              ],
            ),
          ),
        ),
        _prompts(),
      ],
    );
  }

  Widget _compact(Size s) => Column(
    children: [
      _categoryBar(big: false),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 11, child: _panel(compact: true)),
              const SizedBox(width: 4),
              Expanded(flex: 9, child: _stageFrame(big: false)),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _tall(Size s) {
    final stageH = (s.height - 60) * _split;
    return Column(
      children: [
        _titleBar(compact: true),
        SizedBox(height: stageH, child: _stageFrame(big: false)),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (e) => setState(
            () => _split = (_split + e.delta.dy / (s.height - 60)).clamp(
              0.22,
              0.66,
            ),
          ),
          child: SizedBox(
            height: 18,
            child: Center(
              child: Container(
                width: 56,
                height: 5,
                decoration: BoxDecoration(
                  color: Cc.bevelHi,
                  border: Border.all(color: Cc.bevelLo),
                ),
              ),
            ),
          ),
        ),
        _categoryBar(big: false, tall: true),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
            child: _panel(compact: true),
          ),
        ),
      ],
    );
  }

  Widget _titleBar({bool compact = false}) => Container(
    height: compact ? 48 : 58,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFF2C2B78), Cc.ink],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      border: Border(bottom: BorderSide(color: Cc.orange, width: 2)),
    ),
    child: Row(
      children: [
        if (!compact) ...[
          const _Logo(),
          const SizedBox(width: 18),
          _SubjectSwitch(subject: subject, onPick: setSubject),
          const SizedBox(width: 14),
        ] else
          _iconButton(
            Icons.skateboarding,
            'Make a ride',
            () => setSubject(SubjectKind.rides),
          ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: _nameField(),
          ),
        ),
        // (On a phone the name takes the room there is.)
        if (!compact) const Spacer(),
        const SizedBox(width: 8),
        _iconButton(Icons.undo, 'Undo (Ctrl+Z)', ctl.canUndo ? ctl.undo : null),
        _iconButton(Icons.redo, 'Redo (Ctrl+Y)', ctl.canRedo ? ctl.redo : null),
        const SizedBox(width: 6),
        _RandomButton(compact: compact, onTap: () => _randomise(Shuffle.all)),
        const SizedBox(width: 6),
        if (!compact) ...[
          _iconButton(Icons.save_outlined, 'Save (Ctrl+S)', save),
          _iconButton(
            Icons.folder_open_outlined,
            'Load from Asset Locker',
            loadFromLocker,
          ),
        ],
        _iconButton(Icons.menu, 'Menu', _menu),
      ],
    ),
  );

  Widget _nameField() => Row(
    children: [
      if (MediaQuery.sizeOf(context).width > 420)
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text('NAME', style: Cc.label(12, color: Cc.amber)),
        ),
      Expanded(
        child: TextField(
          key: const Key('name'),
          controller: _name,
          style: Cc.head(17, color: Cc.text),
          maxLength: 24,
          decoration: const InputDecoration(counterText: ''),
          onSubmitted: ctl.rename,
          onTapOutside: (_) {
            ctl.rename(_name.text);
            FocusManager.instance.primaryFocus?.unfocus();
          },
        ),
      ),
    ],
  );

  Widget _iconButton(IconData icon, String tip, VoidCallback? onTap) =>
      IconButton(
        tooltip: tip,
        onPressed: onTap,
        icon: Icon(icon),
        color: Cc.text,
        disabledColor: Cc.line,
        visualDensity: VisualDensity.compact,
      );

  Widget _glyph(PadButton b, String key) {
    final kind = PadInput.instance.kind;
    return _Glyph(_padMode ? padLabel(b, kind) : key);
  }

  Widget _categoryBar({required bool big, bool tall = false}) {
    final size = big ? 58.0 : 34.0;
    final n = categories.length;
    Widget bumper(PadButton b, String key, int dir) => InkWell(
      canRequestFocus: false,
      onTap: () => goCategory(cat + dir),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: _glyph(b, key),
      ),
    );
    return Container(
      height: big ? 86 : 42,
      decoration: const BoxDecoration(
        color: Cc.ink,
        border: Border(bottom: BorderSide(color: Cc.line)),
      ),
      padding: EdgeInsets.symmetric(horizontal: big ? 10 : 4, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final room = box.maxWidth - (big ? 90 : 76);
                final w = math.min(size + (big ? 30 : 8), room / n);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    bumper(PadButton.l1, 'Q', -1),
                    for (var i = 0; i < n; i++)
                      SizedBox(
                        width: w,
                        child: _CategoryButton(
                          category: categories[i],
                          selected: i == cat,
                          big: big,
                          onTap: () => goCategory(i),
                        ),
                      ),
                    bumper(PadButton.r1, 'E', 1),
                  ],
                );
              },
            ),
          ),
          if (!big && !tall) ...[
            _iconButton(
              Icons.skateboarding,
              'Make a ride',
              () => setSubject(SubjectKind.rides),
            ),
            _iconButton(Icons.casino_outlined, 'Randomise', _randomise),
            _iconButton(Icons.menu, 'Menu', _menu),
          ],
        ],
      ),
    );
  }

  Widget _panel({bool compact = false}) {
    final ctx = TabCtx(
      ctl,
      look,
      library: _library,
      onBackView: (_) => cam.go(Framing.back),
    );
    return BevelPanel(
      padding: EdgeInsets.all(compact ? 6 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < category.subs.length; i++)
                        _SubTabButton(
                          label: category.subs[i].label,
                          selected: i == _sub[cat],
                          onTap: () => goSub(i),
                        ),
                    ],
                  ),
                ),
              ),
              if (!compact)
                Tooltip(
                  message: 'Randomise ${category.label.toLowerCase()}',
                  child: TextButton.icon(
                    onPressed: _randomise,
                    icon: const Icon(Icons.casino_outlined, size: 18),
                    label: Text(
                      'Shuffle',
                      style: Cc.label(13, color: Cc.amber),
                    ),
                  ),
                ),
            ],
          ),
          Container(
            height: 2,
            color: Cc.orange,
            margin: const EdgeInsets.only(top: 4),
          ),
          Expanded(
            child: FocusTraversalGroup(
              child: Focus(
                focusNode: _panelFocus,
                child: Scrollbar(
                  controller: _panelScroll,
                  child: SingleChildScrollView(
                    controller: _panelScroll,
                    padding: const EdgeInsets.fromLTRB(2, 6, 8, 12),
                    child: KeyedSubtree(
                      key: ValueKey('${category.id}/${sub.label}'),
                      child: sub.build(ctx),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stageFrame({required bool big}) => BevelPanel(
    color: Cc.night,
    padding: const EdgeInsets.all(4),
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _stage(),
          Positioned(
            right: 6,
            top: 6,
            child: Column(
              children: [
                for (final (f, icon, tip) in [
                  (Framing.full, Icons.accessibility_new, 'Full body'),
                  (Framing.face, Icons.face, 'Face'),
                  (Framing.back, Icons.flip_camera_android, 'Back'),
                ])
                  _StageButton(
                    icon: icon,
                    tip: tip,
                    on: cam.shot == f,
                    onTap: () => setState(() => cam.go(f)),
                  ),
                _StageButton(
                  icon: Icons.directions_run,
                  tip: 'Moves and poses',
                  on: category.id == 'moves',
                  onTap: () =>
                      goCategory(categories.indexWhere((c) => c.id == 'moves')),
                ),
                _StageButton(
                  icon: Icons.center_focus_strong,
                  tip: 'Reset view (Home)',
                  onTap: () => setState(() {
                    cam.go(sub.framing, orbit: sub.orbit);
                  }),
                ),
              ],
            ),
          ),
          Positioned(
            left: 6,
            top: 6,
            child: Row(
              children: [
                _Toggle(
                  label: look == FacetLook.ps1 ? 'PS1' : 'CLEAN',
                  tip: 'PS1 or clean look (P)',
                  onTap: _toggleLook,
                ),
                const SizedBox(width: 4),
                _Toggle(
                  label: light ? 'LIGHT' : 'DARK',
                  tip: 'Backdrop',
                  onTap: () => setState(() => light = !light),
                ),
              ],
            ),
          ),
          if (big)
            Positioned(
              left: 10,
              bottom: 10,
              child: IgnorePointer(
                child: BevelPanel(
                  color: Cc.panel,
                  padding: const EdgeInsets.fromLTRB(14, 6, 18, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ctl.design.name.toUpperCase(),
                        style: Cc.head(26, color: Cc.amber),
                      ),
                      Text(
                        '${FacetParts.body(ctl.design.body)?.label ?? ''} · '
                        '${category.label} › ${sub.label}',
                        style: Cc.label(12, color: Cc.dim),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _prompts() {
    Widget item(PadButton b, String key, String what) => Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _glyph(b, key),
          const SizedBox(width: 5),
          Text(what, style: Cc.label(12, color: Cc.dim)),
        ],
      ),
    );
    return Container(
      height: 30,
      color: Cc.bevelLo,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            item(PadButton.south, 'Enter', 'Select'),
            item(PadButton.east, 'Esc', 'Back'),
            item(PadButton.l1, 'Q/E', 'Category'),
            item(PadButton.l2, '[ ]', 'Page'),
            item(PadButton.west, 'R', 'Shuffle'),
            item(PadButton.north, 'V', 'View'),
            item(PadButton.select, 'P', 'PS1/Clean'),
            item(PadButton.start, 'Ctrl+S', _padMode ? 'Menu' : 'Save'),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: Cc.orange,
            border: Border.all(color: Cc.amber, width: 2),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CHARACTER', style: Cc.head(15, color: Cc.cyan)),
          Text('CREATOR', style: Cc.head(22, color: Cc.amber)),
        ],
      ),
    ],
  );
}

/// What is being made: the character, or a ride.
class _SubjectSwitch extends StatelessWidget {
  const _SubjectSwitch({required this.subject, required this.onPick});
  final SubjectKind subject;
  final ValueChanged<SubjectKind> onPick;

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, IconData icon, SubjectKind k) {
      final on = k == subject;
      return InkWell(
        canRequestFocus: false,
        onTap: on ? null : () => onPick(k),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: on ? Cc.cyan : Colors.transparent,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: on ? Cc.ink : Cc.dim),
              const SizedBox(width: 5),
              Text(label, style: Cc.label(12, color: on ? Cc.ink : Cc.dim)),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(border: Border.all(color: Cc.cyan)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          seg('CHARACTER', Icons.person, SubjectKind.character),
          seg('RIDE', Icons.skateboarding, SubjectKind.rides),
        ],
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 24),
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    decoration: BoxDecoration(
      color: Cc.panelHi,
      border: Border.all(color: Cc.bevelHi),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Cc.label(12, color: Cc.text),
    ),
  );
}

class _CategoryButton extends StatefulWidget {
  const _CategoryButton({
    required this.category,
    required this.selected,
    required this.big,
    required this.onTap,
  });
  final Category category;
  final bool selected, big;
  final VoidCallback onTap;

  @override
  State<_CategoryButton> createState() => _CategoryButtonState();
}

class _CategoryButtonState extends State<_CategoryButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final icon = Icon(
      widget.category.icon,
      size: widget.big ? 28 : 20,
      color: sel ? Cc.ink : Cc.text,
    );
    return Tooltip(
      message: widget.category.label,
      child: InkWell(
        canRequestFocus: false,
        onTap: widget.onTap,
        onHover: (h) => setState(() => _hover = h),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.big ? 4 : 2),
          child: BevelPanel(
            color: sel ? Cc.orange : (_hover ? Cc.panelHi : Cc.panel),
            cut: widget.big ? 8 : 5,
            depth: widget.big ? 3 : 2,
            glow: sel ? Cc.orange : null,
            child: Center(
              child: widget.big
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(height: 2),
                        Text(
                          widget.category.label.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: Cc.label(11, color: sel ? Cc.ink : Cc.dim),
                        ),
                      ],
                    )
                  : icon,
            ),
          ),
        ),
      ),
    );
  }
}

class _SubTabButton extends StatelessWidget {
  const _SubTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Cc.orange : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: selected ? Cc.amber : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: Cc.head(
            14,
            color: selected ? Cc.ink : Cc.text,
          ).copyWith(shadows: selected ? const [] : null),
        ),
      ),
    ),
  );
}

class _RandomButton extends StatelessWidget {
  const _RandomButton({required this.compact, required this.onTap});
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Randomise everything (Shift+R)',
    child: InkWell(
      onTap: onTap,
      child: BevelPanel(
        color: Cc.pink,
        cut: 6,
        glow: Cc.pink,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 14,
          vertical: 6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.casino, color: Cc.text, size: 20),
            if (!compact) ...[
              const SizedBox(width: 6),
              Text('RANDOMIZE', style: Cc.head(16)),
            ],
          ],
        ),
      ),
    ),
  );
}

class _StageButton extends StatelessWidget {
  const _StageButton({
    required this.icon,
    required this.tip,
    required this.onTap,
    this.on = false,
  });
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Tooltip(
      message: tip,
      child: InkWell(
        canRequestFocus: false,
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: (on ? Cc.orange : Cc.ink).withValues(alpha: 0.85),
            border: Border.all(color: on ? Cc.amber : Cc.line),
          ),
          child: Icon(icon, size: 18, color: on ? Cc.ink : Cc.text),
        ),
      ),
    ),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.tip, required this.onTap});
  final String label, tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tip,
    child: InkWell(
      canRequestFocus: false,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Cc.ink.withValues(alpha: 0.85),
          border: Border.all(color: Cc.cyan),
        ),
        child: Text(label, style: Cc.label(12, color: Cc.cyan)),
      ),
    ),
  );
}
