import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'catalog.dart';
import 'controller.dart';
import 'exports.dart';
import 'library.dart';
import 'look_setting.dart';
import 'moves_picker.dart';
import 'pad_core.dart';
import 'render.dart';
import 'rides/ride_controller.dart';
import 'rides/ride_render.dart';
import 'rides/ride_stage.dart';
import 'rides/ride_tabs.dart';
import 'row_panel.dart';
import 'saves.dart';
import 'sfx.dart';
import 'stage.dart';
import 'subject.dart';
import 'tabs.dart';
import 'text_entry.dart';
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

class CreatorHomeState extends State<CreatorHome>
    with CreatorInput<CreatorHome> {
  late final CreatorController ctl = widget.controller ?? CreatorController();
  late final Sfx sfx = widget.sfx ?? Sfx();
  CharacterLibrary? _library;
  final cam = StageCam();
  final _stageKey = GlobalKey<CharacterStageState>();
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
  double _split = 0.42;
  final _root = FocusNode(debugLabel: 'creator');

  /// The page's cursor, its grids and the colour mixer.
  late final PanelNav nav = PanelNav(sfx: sfx);

  /// Where R3 is in the camera shots (0: the page's own).
  int _shot = 0;

  late final _name = TextEditingController(text: ctl.design.name);

  Category get category => categories[cat];
  SubTab get sub => category.subs[_sub[cat]];

  @override
  void initState() {
    super.initState();
    ctl.addListener(_changed);
    nav.addListener(_redraw);
    stagePlay.addListener(_redraw);
    _syncNav();
    cam.go(sub.framing, orbit: sub.orbit);
    startInput();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_lookRead) {
      _lookRead = true;
      look = savedLook(Shell.of(context).settings);
    }
    if (_library == null) {
      _library = widget.library ?? CharacterLibrary(Shell.of(context).storage);
      if (!_library!.loaded) _library!.load();
    }
  }

  @override
  void dispose() {
    ctl.removeListener(_changed);
    nav.removeListener(_redraw);
    stagePlay.removeListener(_redraw);
    stagePlay.posing = false;
    stopInput();
    nav.dispose();
    _name.dispose();
    _root.dispose();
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

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// What a page needs to build its rows.
  TabCtx get tabCtx => TabCtx(
    ctl,
    look,
    library: _library,
    onBackView: (_) => cam.go(Framing.back),
    onLoaded: (name) => savedAs = name,
    onRename: rename,
    onRandomAll: () => _randomise(Shuffle.all),
  );

  /// Points the cursor's memory at the page on show.
  void _syncNav() {
    nav.source = () => sub.rows(tabCtx);
    nav.showPage('${category.id}/${sub.label}');
    // (The Pose page holds the portrait's pose on the stage.)
    final posing =
        subject == SubjectKind.character &&
        category.id == 'moves' &&
        sub.label == 'Pose';
    if (stagePlay.posing != posing) {
      stagePlay.posing = posing;
      stagePlay.endTry();
    }
  }

  bool get _editingName =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  void _snack(String text) {
    // (A save or export still going when the screen changed.)
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ------------------------------------------------------------ navigation

  void goCategory(int i, {int? subIndex}) {
    final n = categories.length;
    nav.closeLayers();
    setState(() {
      cat = (i % n + n) % n;
      if (subIndex != null) _sub[cat] = subIndex;
    });
    _pageChanged();
  }

  void goSub(int i) {
    final n = category.subs.length;
    nav.closeLayers();
    setState(() => _sub[cat] = (i % n + n) % n);
    _pageChanged();
  }

  void _pageChanged() {
    ctl.endPreview();
    stagePlay.endTry();
    _syncNav();
    _shot = 0;
    cam.go(sub.framing, orbit: sub.orbit);
    sfx.play(Blip.tab);
  }

  /// Whether the page has a shuffle of its own (not the Moves pages:
  /// a move is not part of the character).
  @override
  bool get canShuffle => category.id != 'moves';

  void _randomise([Shuffle? what]) {
    if (what == null && !canShuffle) return;
    ctl.randomise(what ?? category.shuffle);
    sfx.play(Blip.random);
  }

  /// The camera shots R3 steps through: the page's own, closer in,
  /// then the whole body, the face and the back.
  static const shotNames = ['Page', 'Close', 'Full', 'Face', 'Back'];

  void _goShot(int i) {
    _shot = i % shotNames.length;
    switch (_shot) {
      case 0:
        cam.go(sub.framing, orbit: sub.orbit);
      case 1:
        cam
          ..go(sub.framing, orbit: sub.orbit)
          ..zoom(1.6);
      case 2:
        cam.go(Framing.full);
      case 3:
        cam.go(Framing.face);
      default:
        cam.go(Framing.back);
    }
    setState(() {});
  }

  void _cycleView() => _goShot(_shot + 1);

  bool _lookRead = false;

  @override
  void toggleLook() {
    setState(
      () => look = look == FacetLook.ps1 ? FacetLook.clean : FacetLook.ps1,
    );
    saveLook(Shell.of(context).settings, look);
  }

  bool _inText() => _editingName;

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // (A controller's buttons come through PadListener.)
    if (isPadKey(e.logicalKey)) return KeyEventResult.ignored;
    if (_inText()) return KeyEventResult.ignored;
    setInputMode(InputMode.keys);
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
    if (shift && k == LogicalKeyboardKey.keyR) {
      _randomise(Shuffle.all);
      return KeyEventResult.handled;
    }
    final b = keyButton(k);
    if (b != null) {
      dispatch(b);
      return KeyEventResult.handled;
    }
    switch (k) {
      case LogicalKeyboardKey.keyH || LogicalKeyboardKey.f1:
        setState(() => helpOpen = true);
      case LogicalKeyboardKey.keyA:
        cam.drag(-40, 0);
      case LogicalKeyboardKey.keyD:
        cam.drag(40, 0);
      case LogicalKeyboardKey.keyW:
        cam.zoom(1.15);
      case LogicalKeyboardKey.keyS:
        cam.zoom(1 / 1.15);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---- what the controller does (pad_core.dart)

  @override
  OrbitCam get orbitCam => cam;
  @override
  Sfx get inputSfx => sfx;
  @override
  PanelNav get panelNav => nav;
  @override
  int get pageCount => category.subs.length;
  @override
  bool get inputActive => subject == SubjectKind.character;
  @override
  void stepCategory(int direction) => goCategory(cat + direction);
  @override
  void stepPage(int direction) => goSub(_sub[cat] + direction);
  @override
  void shuffleHere() => _randomise();
  @override
  void openMenu() => _menu();
  @override
  void nextShot() => _cycleView();
  @override
  void pageShot() => _goShot(0);
  @override
  void dropPreview() {
    ctl.endPreview();
    stagePlay.endTry();
  }

  // ------------------------------------------------------------ actions

  Future<Uint8List?> picture(int size) async {
    final st = _stageKey.currentState;
    if (st == null) return null;
    final img = await st.snapshot(
      ui.Size(size + 0.0, size + 0.0),
      pose: stagePlay.portrait,
    );
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  /// The name the character was last saved or loaded under: saving it
  /// again replaces that save without asking.
  String? savedAs;

  Future<void> save() async {
    final lib = _library!;
    if (lib.has(ctl.design.name) && savedAs != ctl.design.name) {
      switch (await askReplace(context, ctl.design.name)) {
        case SaveOver.cancel:
          return;
        case SaveOver.keepBoth:
          ctl.rename(freeName(ctl.design.name, lib.items.map((c) => c.name)));
          _name.text = ctl.design.name;
        case SaveOver.replace:
          break;
      }
      if (!mounted) return;
    }
    final d = ctl.design;
    final services = Shell.of(context);
    final thumb = await picture(256);
    await lib.save(d, thumb: thumb);
    savedAs = d.name;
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
    final info = await pickCreation(context, locker);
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

  /// The saves screen: load or delete what is saved on this device, or
  /// go on to the Asset Locker.
  Future<void> openSaves() async {
    final pick = await showSaves(
      context,
      characters: _library,
      rides: rides.library,
    );
    if (!mounted) return;
    switch (pick) {
      case PickCharacter(:final design):
        ctl.load(design);
        savedAs = design.name;
        _name.text = design.name;
        sfx.play(Blip.select);
      case PickRide(:final design):
        rides.ctl.load(design);
        rides.savedAs = design.name;
        setSubject(SubjectKind.rides);
      case PickLocker():
        await loadFromLocker();
      case null:
        break;
    }
  }

  Future<void> exportGlb() async {
    final services = Shell.of(context);
    final d = ctl.design;
    // (Built and exported off the UI thread, as a ride's is.)
    final glb = await runInBackground(facetGlbJob, (d.toJson(), look.index));
    if (!mounted) return;
    final msg = await Exports.save(
      services.exporter,
      '${Exports.fileName(d.name, 'character')}.glb',
      glb,
      pad: inputMode == InputMode.pad,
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
        thumbnail: await picture(256),
      );
    }
    if (msg != null) _snack(msg);
  }

  Future<void> exportPng() async {
    final services = Shell.of(context);
    final png = await picture(1024);
    if (png == null) return;
    final name = ctl.design.name;
    final msg = await Exports.save(
      services.exporter,
      '${Exports.fileName(name, 'character')}.png',
      png,
      pad: inputMode == InputMode.pad,
      mimeType: 'image/png',
    );
    // (Pictures go to the Locker's Pictures too.)
    final locker = services.locker;
    if (locker.ready) {
      await locker.save(
        type: AssetType.picture,
        name: name,
        bytes: png,
        extension: 'png',
        tags: const ['character', 'character creator'],
        thumbnail: await picture(256),
      );
    }
    if (msg != null) _snack(msg);
  }

  /// Asks for the character's name (a controller: on the on-screen keyboard).
  Future<void> rename() async {
    final name = await askText(
      context,
      title: 'Name',
      initial: ctl.design.name,
      pad: inputMode == InputMode.pad ? padKind : null,
    );
    if (name == null || name.isEmpty || !mounted) return;
    ctl.rename(name);
    _name.text = ctl.design.name;
    sfx.play(Blip.select);
  }

  Future<void> _menu() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        child: PadScope(
          focusFirst: inputMode == InputMode.pad,
          child: SimpleDialog(
            title: Text('MENU', style: Cc.head(22)),
            children: [
              for (final (id, icon, label) in [
                ('resume', Icons.play_arrow_rounded, 'Resume'),
                // (Undo on a controller: a shuffle or a wrong pick can be
                // taken back without a keyboard.)
                if (ctl.canUndo) ('undo', Icons.undo, 'Undo'),
                if (ctl.canRedo) ('redo', Icons.redo, 'Redo'),
                ('name', Icons.edit_outlined, 'Name: ${ctl.design.name}'),
                ('save', Icons.save_outlined, 'Save character'),
                ('saves', Icons.collections_bookmark_outlined, 'My saves'),
                ('load', Icons.folder_open_outlined, 'Load from Asset Locker'),
                ('glb', Icons.view_in_ar_outlined, 'Export 3D model (.glb)'),
                ('png', Icons.image_outlined, 'Export picture (.png)'),
                ('random', Icons.casino_outlined, 'Randomise everything'),
                ('ride', Icons.skateboarding, 'Make a ride'),
                (
                  'look',
                  Icons.blur_on,
                  look == FacetLook.ps1 ? 'Clean look' : 'PS1 look',
                ),
                (
                  'backdrop',
                  Icons.contrast,
                  light ? 'Dark backdrop' : 'Light backdrop',
                ),
                ('help', Icons.sports_esports_outlined, 'Controls'),
                ('settings', Icons.settings_outlined, 'Settings'),
                ('about', Icons.info_outline, 'About'),
              ])
                SimpleDialogOption(
                  padding: menuOptionPadding(context),
                  onPressed: () => Navigator.pop(context, id),
                  child: Row(
                    children: [
                      Icon(icon, color: Cc.amber, size: 20),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          label,
                          style: Cc.label(15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'undo':
        ctl.undo();
        sfx.play(Blip.back);
      case 'redo':
        ctl.redo();
        sfx.play(Blip.select);
      case 'name':
        await rename();
      case 'save':
        await save();
      case 'saves':
        await openSaves();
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
      case 'look':
        toggleLook();
      case 'backdrop':
        setState(() => light = !light);
      case 'help':
        setState(() => helpOpen = true);
      case 'settings':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const PadScope(child: SettingsPage()),
          ),
        );
      case 'about':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const PadScope(child: AboutShellPage()),
          ),
        );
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
        characters: _library,
        onLoadCharacter: (d) {
          ctl.load(d);
          savedAs = d.name;
          setSubject(SubjectKind.character);
        },
      );
    }
    return inputScope(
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
    listenable: Listenable.merge([stagePlay, panelNav]),
    builder: (context, _) => CharacterStage(
      key: _stageKey,
      controller: ctl,
      cam: cam,
      look: look,
      light: light,
      move: stagePlay.shown,
      ruler: _onHeightRow,
    ),
  );

  /// The cursor is on Body › Shape's Height row (the stage shows a ruler).
  bool get _onHeightRow {
    if (category.id != 'body' || sub.label != 'Shape') return false;
    final rows = panelNav.rows();
    final i = panelNav.cursorIn(rows);
    return i >= 0 && rows[i].label == 'Height';
  }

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
        legendBar(big: s.width >= 1400),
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
              Expanded(flex: 9, child: _stageFrame(big: false, slim: true)),
            ],
          ),
        ),
      ),
      if (inputMode == InputMode.pad) legendBar(),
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
        if (inputMode == InputMode.pad) legendBar(),
      ],
    );
  }

  Widget _titleBar({bool compact = false}) => Container(
    height: compact ? 52 : 58,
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
          _iconButton(Icons.folder_open_outlined, 'My saves', openSaves),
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
        // (A controller types on the on-screen keyboard.)
        child: inputMode == InputMode.pad
            ? InkWell(
                key: const Key('nameButton'),
                onTap: rename,
                child: Container(
                  height: 40,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Cc.ink,
                    border: Border.all(color: Cc.line),
                  ),
                  child: Text(
                    ctl.design.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Cc.head(17, color: Cc.text),
                  ),
                ),
              )
            : TextField(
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
        visualDensity: fingerUi(context)
            ? VisualDensity.standard
            : VisualDensity.compact,
      );

  Widget _categoryBar({required bool big, bool tall = false}) {
    // (Fingers tap the categories themselves: the room goes to them.)
    Widget? bumper(PadButton b, String key, int dir) =>
        inputMode == InputMode.touch
        ? (big
              ? IconButton(
                  onPressed: () => goCategory(cat + dir),
                  icon: Icon(
                    dir < 0 ? Icons.chevron_left : Icons.chevron_right,
                    color: Cc.dim,
                  ),
                )
              : null)
        : InkWell(
            canRequestFocus: false,
            onTap: () => goCategory(cat + dir),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: hint(b, key),
            ),
          );
    return Container(
      height: big ? 86 : 58,
      decoration: const BoxDecoration(
        color: Cc.ink,
        border: Border(bottom: BorderSide(color: Cc.line)),
      ),
      padding: EdgeInsets.symmetric(horizontal: big ? 10 : 4, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: _CategoryStrip(
              tabs: [for (final c in categories) (c.icon, c.label)],
              selected: cat,
              big: big,
              before: bumper(PadButton.l2, 'Z', -1),
              after: bumper(PadButton.r2, 'C', 1),
              onPick: goCategory,
            ),
          ),
          if (!big && !tall) ...[
            _iconButton(
              Icons.skateboarding,
              'Make a ride',
              () => setSubject(SubjectKind.rides),
            ),
            if (canShuffle)
              _iconButton(Icons.casino_outlined, 'Randomise', _randomise),
            _iconButton(Icons.menu, 'Menu', _menu),
          ],
        ],
      ),
    );
  }

  Widget _panel({bool compact = false}) {
    _syncNav();
    return BevelPanel(
      padding: EdgeInsets.all(compact ? 6 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pageTabs(
            labels: [for (final s in category.subs) s.label],
            selected: _sub[cat],
            onPick: goSub,
            mode: inputMode,
            hint: hint,
            trailing: compact || !canShuffle || inputMode != InputMode.touch
                ? null
                : Tooltip(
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
          ),
          Container(
            height: 2,
            color: Cc.orange,
            margin: const EdgeInsets.only(top: 4),
          ),
          Expanded(
            child: RowPanel(
              key: ValueKey('${category.id}/${sub.label}'),
              nav: nav,
              rows: nav.rows(),
              showCursor: inputMode != InputMode.touch,
              compact: compact,
            ),
          ),
        ],
      ),
    );
  }

  // [slim]: a narrow preview keeps two buttons (next view, reset); the
  // look and backdrop are in the menu.
  Widget _stageFrame({required bool big, bool slim = false}) => BevelPanel(
    color: Cc.night,
    glow: camMode ? Cc.cyan : null,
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
                if (slim)
                  _StageButton(
                    icon: Icons.cameraswitch_outlined,
                    tip: 'Next view',
                    onTap: _cycleView,
                  )
                else
                  for (final (f, icon, tip) in [
                    (Framing.full, Icons.accessibility_new, 'Full body'),
                    (Framing.face, Icons.face, 'Face'),
                    (Framing.back, Icons.flip_camera_android, 'Back'),
                  ])
                    _StageButton(
                      icon: icon,
                      tip: tip,
                      on: _shot > 1 && cam.shot == f,
                      onTap: () => _goShot(switch (f) {
                        Framing.full => 2,
                        Framing.face => 3,
                        _ => 4,
                      }),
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
                  onTap: () => _goShot(0),
                ),
              ],
            ),
          ),
          if (!slim)
            Positioned(
              left: 6,
              top: 6,
              child: Row(
                children: [
                  _Toggle(
                    label: look == FacetLook.ps1 ? 'PS1' : 'CLEAN',
                    tip: 'PS1 or clean look (Select / View, or P)',
                    onTap: toggleLook,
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
}

/// The pages of a category: their tabs, with the bumpers that flip
/// them at the ends (LB/RB, or Q/E; arrows to tap on a touch screen).
Widget _pageTabs({
  required List<String> labels,
  required int selected,
  required ValueChanged<int> onPick,
  required InputMode mode,
  required Widget Function(PadButton b, String key) hint,
  Widget? trailing,
}) {
  final many = labels.length > 1;
  Widget bumper(PadButton b, String key, int dir) => InkWell(
    canRequestFocus: false,
    onTap: () => onPick(selected + dir),
    child: Container(
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: hint(b, key),
    ),
  );
  final glyphs = many && mode != InputMode.touch;
  return Row(
    children: [
      if (glyphs) bumper(PadButton.l1, 'Q', -1),
      Expanded(
        child: _SubTabStrip(labels: labels, selected: selected, onPick: onPick),
      ),
      if (glyphs) bumper(PadButton.r1, 'E', 1),
      ?trailing,
    ],
  );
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

/// The categories in a row. When they can't all be finger sized they
/// scroll, and the chosen one is brought into view.
class _CategoryStrip extends StatefulWidget {
  const _CategoryStrip({
    required this.tabs,
    required this.selected,
    required this.big,
    required this.onPick,
    this.before,
    this.after,
  });
  final List<(IconData, String)> tabs;
  final int selected;
  final bool big;
  final ValueChanged<int> onPick;
  final Widget? before, after;

  @override
  State<_CategoryStrip> createState() => _CategoryStripState();
}

class _CategoryStripState extends State<_CategoryStrip> {
  final _scroll = ScrollController();
  double _each = 0, _room = 0;

  @override
  void didUpdateWidget(_CategoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show() {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final to = (widget.selected + 0.5) * _each - _room / 2;
    _scroll.animateTo(
      to.clamp(0.0, p.maxScrollExtent),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ?widget.before,
      Flexible(
        child: LayoutBuilder(
          builder: (context, box) {
            final n = widget.tabs.length, big = widget.big;
            _room = box.maxWidth;
            _each = math.max(
              big ? 56.0 : fingerSize,
              math.min(big ? 88.0 : 56.0, _room / n),
            );
            final row = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, (icon, label)) in widget.tabs.indexed)
                  SizedBox(
                    width: _each,
                    child: _CategoryButton(
                      icon: icon,
                      label: label,
                      selected: i == widget.selected,
                      big: big,
                      onTap: () => widget.onPick(i),
                    ),
                  ),
              ],
            );
            if (_each * n <= _room + 0.5) return row;
            return EdgeFade(
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: row,
              ),
            );
          },
        ),
      ),
      ?widget.after,
    ],
  );
}

class _CategoryButton extends StatefulWidget {
  const _CategoryButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.big,
    required this.onTap,
  });
  final IconData icon;
  final String label;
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
      widget.icon,
      size: widget.big ? 28 : 20,
      color: sel ? Cc.ink : Cc.text,
    );
    return Tooltip(
      message: widget.label,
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
                          widget.label.toUpperCase(),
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

/// The pages of a category in a row that scrolls, keeping the chosen
/// one in view.
class _SubTabStrip extends StatefulWidget {
  const _SubTabStrip({
    required this.labels,
    required this.selected,
    required this.onPick,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  State<_SubTabStrip> createState() => _SubTabStripState();
}

class _SubTabStripState extends State<_SubTabStrip> {
  final _scroll = ScrollController();
  var _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(jump: true));
  }

  @override
  void didUpdateWidget(_SubTabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        !listEquals(oldWidget.labels, widget.labels)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show({bool jump = false}) {
    if (!mounted || widget.selected >= _keys.length) return;
    final c = _keys[widget.selected].currentContext;
    if (c == null) return;
    Scrollable.ensureVisible(
      c,
      alignment: 0.5,
      duration: jump ? Duration.zero : const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_keys.length != widget.labels.length) {
      _keys = [for (final _ in widget.labels) GlobalKey()];
    }
    final strip = SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, label) in widget.labels.indexed)
            _SubTabButton(
              key: _keys[i],
              label: label,
              selected: i == widget.selected,
              onTap: () => widget.onPick(i),
            ),
        ],
      ),
    );
    return EdgeFade(child: strip);
  }
}

class _SubTabButton extends StatelessWidget {
  const _SubTabButton({
    super.key,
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
        constraints: fingerUi(context)
            ? const BoxConstraints(minHeight: fingerSize, minWidth: fingerSize)
            : null,
        alignment: fingerUi(context) ? Alignment.center : null,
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
          horizontal: 14,
          vertical: compact ? 14 : 6,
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
          width: fingerUi(context) ? fingerSize : 32,
          height: fingerUi(context) ? fingerSize : 32,
          decoration: BoxDecoration(
            color: (on ? Cc.orange : Cc.ink).withValues(alpha: 0.85),
            border: Border.all(color: on ? Cc.amber : Cc.line),
          ),
          child: Icon(
            icon,
            size: fingerUi(context) ? 24 : 18,
            color: on ? Cc.ink : Cc.text,
          ),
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
        constraints: fingerUi(context)
            ? const BoxConstraints(minHeight: fingerSize, minWidth: fingerSize)
            : null,
        alignment: fingerUi(context) ? Alignment.center : null,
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
