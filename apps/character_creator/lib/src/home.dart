import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'backdrops/backdrop.dart';
import 'catalog.dart';
import 'chrome.dart';
import 'controller.dart';
import 'exports.dart';
import 'library.dart';
import 'look_setting.dart';
import 'menu.dart';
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
import 'ui_scale.dart';
import 'weapons/weapon_controller.dart';
import 'weapons/weapon_render.dart';
import 'weapons/weapon_stage.dart';
import 'weapons/weapon_tabs.dart';

export 'chrome.dart' show Fit, fitOf;

// Ride mode's screen (RideHome), which shares this file's private widgets.
part 'rides/ride_home.dart';
// The Weapon Creator's screen (WeaponHome), the same way.
part 'weapons/weapon_home.dart';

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
    this.weaponLibrary,
    this.weaponController,
  });
  final CreatorController? controller;
  final Sfx? sfx;
  final CharacterLibrary? library;
  final int startCategory, startSub;

  /// What it opens on: the character, ride mode or the Weapon Creator
  /// (then [startCategory] and [startSub] are theirs).
  final SubjectKind startSubject;
  final RideLibrary? rideLibrary;
  final RideController? rideController;
  final WeaponLibrary? weaponLibrary;
  final WeaponController? weaponController;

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
  late final bool _startOnWeapon = widget.startSubject == SubjectKind.weapons;
  late final bool _startOnCharacter = !_startOnRide && !_startOnWeapon;
  late int cat = _startOnCharacter ? widget.startCategory : 0;
  late final List<int> _sub = [
    for (var i = 0; i < categories.length; i++)
      _startOnCharacter && i == widget.startCategory ? widget.startSub : 0,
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

  // ---- the Weapon Creator (weapons/weapon_home.dart)
  late final weapons = WeaponSession(
    library: widget.weaponLibrary,
    controller: widget.weaponController,
    category: _startOnWeapon ? widget.startCategory : 0,
    page: _startOnWeapon ? widget.startSub : 0,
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

  /// The backdrop behind the character (a setting, shared with the ride).
  Backdrop get backdrop => savedBackdrop(Shell.of(context).settings);
  final _root = FocusNode(debugLabel: 'creator');

  /// The page's cursor, its grids and the colour mixer.
  late final PanelNav nav = PanelNav(sfx: sfx);

  /// Where R3 is in the camera shots (0: the page's own).
  int _shot = 0;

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
    // (The character's Gear page lists the saved weapons.)
    if (weapons.library == null) {
      weapons.library = WeaponLibrary(Shell.of(context).storage);
      weapons.library!.load().then((_) => _redraw());
    }
    weapons.thumbs ??= WeaponThumbs(
      Studio.of(context).weapons,
      enabled: Studio.of(context).thumbs.enabled,
    );
  }

  @override
  void dispose() {
    ctl.removeListener(_changed);
    nav.removeListener(_redraw);
    stagePlay.removeListener(_redraw);
    stagePlay.posing = false;
    stopInput();
    nav.dispose();
    _root.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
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
    weapons: weapons.library,
    weaponThumbs: weapons.thumbs,
    onLockerWeapon: _weaponFromLocker,
  );

  /// Picks a weapon from the Asset Locker for the character to carry.
  Future<void> _weaponFromLocker() async {
    final locker = Shell.of(context).locker;
    if (!locker.ready && !await locker.connect()) return;
    if (!mounted) return;
    final info = await pickCreation(
      context,
      locker,
      pad: inputMode == InputMode.pad ? padKind : null,
      kinds: const {WeaponDesign.kind},
    );
    if (info == null) return;
    final bytes = await locker.read(info);
    if (bytes == null || !mounted) return;
    try {
      final w = weaponFromBytes(bytes);
      ctl.set(ctl.design.withWeapon(w.carry!, w));
      sfx.play(Blip.select);
    } on FormatException {
      _snack('"${info.name}" is not a weapon');
    }
  }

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
  /// a move is not part of the character; nor Gear, which is picked).
  @override
  bool get canShuffle => category.id != 'moves' && category.id != 'gear';

  void _randomise([Shuffle? what]) {
    if (what == null && !canShuffle) return;
    ctl.randomise(what ?? category.shuffle);
    sfx.play(Blip.random);
  }

  /// The camera shots R3 steps through: the page's own, closer in,
  /// then the whole body, the face and the back.
  static const shotNames = [
    'This page',
    'Close up',
    'Whole body',
    'Face',
    'From behind',
  ];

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

  /// Steps the look [step] places along PS1 … Clean, wrapping round.
  @override
  void toggleLook([int step = 1]) {
    setState(() => look = look.step(step));
    saveLook(Shell.of(context).settings, look);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // (A controller's buttons come through PadListener.)
    if (isPadKey(e.logicalKey)) return KeyEventResult.ignored;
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
    final info = await pickCreation(
      context,
      locker,
      pad: inputMode == InputMode.pad ? padKind : null,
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
      if (isWeaponBytes(bytes)) {
        weapons.ctl.load(weaponFromBytes(bytes));
        setSubject(SubjectKind.weapons);
        return;
      }
      ctl.load(characterFromBytes(bytes));
      sfx.play(Blip.select);
    } on FormatException catch (e) {
      _snack('Not a character, a ride or a weapon: ${e.message}');
    }
  }

  /// The saves screen: load or delete what is saved on this device, or
  /// go on to the Asset Locker.
  Future<void> openSaves() async {
    final pick = await showSaves(
      context,
      characters: _library,
      rides: rides.library,
      weapons: weapons.library,
      pad: inputMode == InputMode.pad ? padKind : null,
    );
    if (!mounted) return;
    switch (pick) {
      case PickCharacter(:final design):
        ctl.load(design);
        savedAs = design.name;
        sfx.play(Blip.select);
      case PickRide(:final design):
        rides.ctl.load(design);
        rides.savedAs = design.name;
        setSubject(SubjectKind.rides);
      case PickWeapon(:final design):
        weapons.ctl.load(design);
        weapons.savedAs = design.name;
        setSubject(SubjectKind.weapons);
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
    sfx.play(Blip.select);
  }

  /// Steps the backdrop [step] places through the list, wrapping round.
  void stepBackdrop(int step) {
    saveBackdrop(Shell.of(context).settings, backdrop.step(step));
    setState(() {});
  }

  Future<void> _menu() async {
    final moves = categories.indexWhere((c) => c.id == 'moves');
    final choice = await showCreatorMenu(
      context,
      input: this,
      pages: () => creatorMenuPages(
        context,
        subject: SubjectKind.character,
        name: ctl.design.name,
        canUndo: ctl.canUndo,
        canRedo: ctl.canRedo,
        look: look,
        backdrop: backdrop,
        shot: shotNames[_shot],
        onLook: toggleLook,
        onBackdrop: stepBackdrop,
        onShot: (d) => _goShot(_shot + d + shotNames.length),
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
      case 'subject:rides':
        setSubject(SubjectKind.rides);
      case 'subject:weapons':
        setSubject(SubjectKind.weapons);
      case 'moves':
        goCategory(moves);
      case 'help':
        setState(() => helpOpen = true);
      case 'settings':
        await openShellPage(context, const SettingsPage());
      case 'about':
        await openShellPage(context, const AboutShellPage());
    }
  }

  // ------------------------------------------------------------ building

  @override
  Widget build(BuildContext context) {
    void loadCharacter(CharacterDesign d) {
      ctl.load(d);
      savedAs = d.name;
      setSubject(SubjectKind.character);
    }

    if (subject == SubjectKind.rides) {
      return RideHome(
        session: rides,
        sfx: sfx,
        onSubject: setSubject,
        characters: _library,
        weapons: weapons.library,
        onLoadCharacter: loadCharacter,
        onLoadWeapon: (d) {
          weapons.ctl.load(d);
          weapons.savedAs = d.name;
          setSubject(SubjectKind.weapons);
        },
      );
    }
    if (subject == SubjectKind.weapons) {
      return WeaponHome(
        session: weapons,
        sfx: sfx,
        onSubject: setSubject,
        characters: _library,
        rides: rides.library,
        onLoadCharacter: loadCharacter,
        onLoadRide: (d) {
          rides.ctl.load(d);
          rides.savedAs = d.name;
          setSubject(SubjectKind.rides);
        },
      );
    }
    _syncNav();
    return inputScope(
      child: Focus(
        focusNode: _root,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: Cc.ink,
          body: SafeArea(
            child: CreatorFrame(
              input: this,
              tabs: [for (final c in categories) (c.icon, c.label)],
              category: cat,
              onCategory: goCategory,
              pages: [for (final s in category.subs) s.label],
              page: _sub[cat],
              onPage: goSub,
              name: ctl.design.name,
              caption: '${category.label} › ${sub.label}',
              shot: shotNames[_shot],
              onMenu: _menu,
              onView: _cycleView,
              onRename: rename,
              onUndo: ctl.canUndo ? ctl.undo : null,
              onShuffle: canShuffle ? _randomise : null,
              shuffleTip: 'Randomise ${category.label.toLowerCase()}',
              stage: _stage(),
              panel: (compact) => RowPanel(
                key: ValueKey('${category.id}/${sub.label}'),
                nav: nav,
                rows: nav.rows(),
                showCursor: inputMode != InputMode.touch,
                compact: compact,
              ),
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
      backdrop: backdrop,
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
}

/// The Start menu's pages, for the character, a ride or a weapon.
List<MenuPage> creatorMenuPages(
  BuildContext context, {
  required SubjectKind subject,
  required String name,
  required bool canUndo,
  required bool canRedo,
  required FacetLook look,
  required Backdrop backdrop,
  required String shot,
  required ValueChanged<int> onLook,
  required ValueChanged<int> onBackdrop,
  required ValueChanged<int> onShot,
}) {
  final settings = Shell.of(context).settings;
  final sizes = textSizes.keys.toList();
  final label = switch (subject) {
    SubjectKind.character => 'Character',
    SubjectKind.rides => 'Ride',
    SubjectKind.weapons => 'Weapon',
  };
  return [
    MenuPage(label, [
      const MenuEntry('resume', Icons.play_arrow_rounded, 'Resume'),
      // (Undo on a controller: a shuffle or a wrong pick can be taken
      // back without a keyboard.)
      if (canUndo) const MenuEntry('undo', Icons.undo, 'Undo'),
      if (canRedo) const MenuEntry('redo', Icons.redo, 'Redo'),
      MenuEntry('name', Icons.edit_outlined, 'Name: $name'),
      const MenuEntry('random', Icons.casino_outlined, 'Randomise everything'),
      // (The other creators of the suite.)
      if (subject != SubjectKind.character)
        const MenuEntry('subject:character', Icons.person, 'Character Creator'),
      if (subject != SubjectKind.rides)
        const MenuEntry('subject:rides', Icons.skateboarding, 'Ride Creator'),
      if (subject != SubjectKind.weapons)
        const MenuEntry(
          'subject:weapons',
          Icons.shield_outlined,
          'Weapon Creator',
        ),
    ]),
    MenuPage('Save', [
      MenuEntry('save', Icons.save_outlined, 'Save ${label.toLowerCase()}'),
      const MenuEntry('saves', Icons.collections_bookmark_outlined, 'My saves'),
      const MenuEntry(
        'load',
        Icons.folder_open_outlined,
        'Load from Asset Locker',
      ),
      if (subject != SubjectKind.weapons)
        const MenuEntry(
          'glb',
          Icons.view_in_ar_outlined,
          'Export 3D model (.glb)',
        ),
      const MenuEntry('png', Icons.image_outlined, 'Export picture (.png)'),
    ]),
    MenuPage('View', [
      MenuEntry(
        'look',
        Icons.blur_on,
        'Look',
        value: () => look.label,
        onStep: onLook,
      ),
      MenuEntry(
        'backdrop',
        Icons.wallpaper,
        'Backdrop',
        value: () => backdrop.label,
        onStep: onBackdrop,
      ),
      MenuEntry(
        'shot',
        Icons.cameraswitch_outlined,
        'Camera',
        value: () => shot,
        onStep: onShot,
      ),
      MenuEntry(
        'textSize',
        Icons.format_size,
        'Text size',
        value: () => textSizes[settings.get(textSizeSetting)] ?? '',
        onStep: (d) {
          final i = sizes.indexOf(settings.get(textSizeSetting));
          settings.set(
            textSizeSetting,
            sizes[(i + d + sizes.length) % sizes.length],
          );
        },
      ),
      if (subject == SubjectKind.character)
        const MenuEntry('moves', Icons.directions_run, 'Moves and poses'),
    ]),
    const MenuPage('More', [
      MenuEntry('help', Icons.sports_esports_outlined, 'Controls'),
      MenuEntry('settings', Icons.settings_outlined, 'Settings'),
      MenuEntry('about', Icons.info_outline, 'About'),
    ]),
  ];
}
