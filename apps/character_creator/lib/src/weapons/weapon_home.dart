part of '../home.dart';

/// What the Weapon Creator keeps while the creator is elsewhere: the
/// weapon and its undo history, its camera, the page it was on, and its
/// saves.
class WeaponSession {
  WeaponSession({
    this.library,
    WeaponController? controller,
    this.category = 0,
    int page = 0,
  }) : ctl = controller ?? WeaponController() {
    if (page != 0) pages[category] = page;
  }
  final WeaponController ctl;
  final cam = WeaponCam();
  int category;
  final pages = <int, int>{};
  FacetLook look = FacetLook.ps1;
  bool lookRead = false;

  /// The name the weapon was last saved or loaded under.
  String? savedAs;
  WeaponLibrary? library;
  WeaponThumbs? thumbs;
}

/// The Weapon Creator: the same screen as the character's and the
/// ride's (categories, pages, preview), over a [WeaponSession].
class WeaponHome extends StatefulWidget {
  const WeaponHome({
    super.key,
    required this.session,
    required this.sfx,
    required this.onSubject,
    required this.onLoadCharacter,
    required this.onLoadRide,
    this.characters,
    this.rides,
  });
  final WeaponSession session;
  final Sfx sfx;

  /// Goes over to the character or a ride.
  final ValueChanged<SubjectKind> onSubject;

  /// A character or a ride was picked from the saves or the Locker.
  final ValueChanged<CharacterDesign> onLoadCharacter;
  final ValueChanged<ItemDesign> onLoadRide;

  /// What else is saved on this device (for the saves screen).
  final CharacterLibrary? characters;
  final RideLibrary? rides;

  @override
  State<WeaponHome> createState() => WeaponHomeState();
}

class WeaponHomeState extends State<WeaponHome> with CreatorInput<WeaponHome> {
  WeaponSession get s => widget.session;
  WeaponController get ctl => s.ctl;
  WeaponCam get cam => s.cam;
  Sfx get sfx => widget.sfx;

  final _stageKey = GlobalKey<WeaponStageState>();
  final _root = FocusNode(debugLabel: 'weapon creator');

  /// The page's cursor and its grids.
  late final PanelNav nav = PanelNav(sfx: sfx);

  /// Where R3 is in the camera shots (0: the page's own).
  int _shot = 0;

  List<WeaponCategory> get _cats => weaponCategoriesFor(ctl.type.kind);
  int get cat => s.category.clamp(0, _cats.length - 1);
  WeaponCategory get category => _cats[cat];
  int get _pageIndex => (s.pages[cat] ?? 0).clamp(0, category.pages.length - 1);
  WeaponPage get page => category.pages[_pageIndex];

  @override
  void initState() {
    super.initState();
    ctl.addListener(_redraw);
    nav.addListener(_redraw);
    cam.go(page.shot);
    startInput();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    s.thumbs ??= WeaponThumbs(
      Studio.of(context).weapons,
      enabled: Studio.of(context).thumbs.enabled,
    );
    if (!s.lookRead) {
      s.lookRead = true;
      s.look = savedLook(Shell.of(context).settings);
    }
    if (s.library == null) {
      s.library = WeaponLibrary(Shell.of(context).storage);
      s.library!.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    ctl.removeListener(_redraw);
    nav.removeListener(_redraw);
    stopInput();
    ctl.endPreview();
    nav.dispose();
    _root.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// What a page needs to build its rows (null until the services are
  /// made).
  WeaponCtx? get weaponCtx => s.thumbs == null
      ? null
      : WeaponCtx(
          ctl,
          s.look,
          s.thumbs!,
          library: s.library,
          onLoaded: (name) => s.savedAs = name,
        );

  void _syncNav() {
    nav.source = () {
      final c = weaponCtx;
      return c == null ? const [] : page.rows(c);
    };
    nav.showPage('weapon/${category.id}/${page.label}');
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ------------------------------------------------------------ navigation

  void _arrive() {
    ctl.endPreview();
    _syncNav();
    _shot = 0;
    cam.go(page.shot);
    sfx.play(Blip.tab);
  }

  void goCategory(int i, {int? pageIndex}) {
    final n = _cats.length;
    nav.closeLayers();
    setState(() {
      s.category = (i % n + n) % n;
      if (pageIndex != null) s.pages[s.category] = pageIndex;
    });
    _arrive();
  }

  void goPage(int i) {
    final n = category.pages.length;
    nav.closeLayers();
    setState(() => s.pages[cat] = (i % n + n) % n);
    _arrive();
  }

  void _randomise({bool all = false}) {
    switch (all ? WeaponShuffle.all : category.shuffle) {
      case WeaponShuffle.all:
        ctl.randomise(all: true);
      case WeaponShuffle.parts:
        ctl.randomiseParts();
      case WeaponShuffle.colours:
        ctl.randomise();
    }
    sfx.play(Blip.random);
  }

  static const _viewNames = <String, String>{
    'full': 'Whole weapon',
    'face': 'Flat side',
    'edge': 'Edge on',
    'high': 'From above',
  };

  /// The shots R3 steps through: the page's own, then each view.
  List<String> get _shots => [page.shot, ..._viewNames.keys];

  void _goShot(int i) {
    final order = _shots;
    _shot = i % order.length;
    cam.go(order[_shot]);
    setState(() {});
  }

  void _cycleView() => _goShot(_shot + 1);

  String get _shotName {
    if (_shot == 0) return 'This page';
    final v = _shots[_shot % _shots.length];
    return _viewNames[v] ?? v;
  }

  @override
  void toggleLook([int step = 1]) {
    setState(() => s.look = s.look.step(step));
    saveLook(Shell.of(context).settings, s.look);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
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
      _randomise(all: true);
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
  int get pageCount => category.pages.length;
  @override
  void stepCategory(int direction) => goCategory(cat + direction);
  @override
  void stepPage(int direction) => goPage(_pageIndex + direction);
  @override
  void shuffleHere() => _randomise();
  @override
  void openMenu() => _menu();
  @override
  void nextShot() => _cycleView();
  @override
  void pageShot() => _goShot(0);
  @override
  void dropPreview() => ctl.endPreview();

  // ------------------------------------------------------------ actions

  Backdrop get _backdrop => savedBackdrop(Shell.of(context).settings);

  Future<Uint8List?> picture(int size) async {
    final st = _stageKey.currentState;
    if (st == null || st.shown == null) return null;
    final img = await st.snapshot(ui.Size(size + 0.0, size + 0.0));
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  Future<void> save() async {
    final lib = s.library!;
    if (lib.has(ctl.design.name) && s.savedAs != ctl.design.name) {
      switch (await askReplace(context, ctl.design.name)) {
        case SaveOver.cancel:
          return;
        case SaveOver.keepBoth:
          ctl.rename(freeName(ctl.design.name, lib.items.map((w) => w.name)));
        case SaveOver.replace:
          break;
      }
      if (!mounted) return;
    }
    final d = ctl.design;
    final services = Shell.of(context);
    final thumb = await picture(256);
    await lib.save(d, thumb: thumb);
    s.savedAs = d.name;
    final locker = services.locker;
    if (!locker.ready && !await locker.connect()) {
      sfx.play(Blip.save);
      _snack('Saved "${d.name}" on this device');
      return;
    }
    await locker.save(
      type: AssetType.preset,
      name: d.name,
      bytes: weaponBytes(d),
      extension: 'json',
      tags: ['weapon', d.type, 'character creator'],
      thumbnail: thumb,
      extra: const {'kind': WeaponDesign.kind},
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
      if (isWeaponBytes(bytes)) {
        ctl.load(weaponFromBytes(bytes));
        sfx.play(Blip.select);
      } else if (isRideBytes(bytes)) {
        widget.onLoadRide(rideFromBytes(bytes));
      } else {
        widget.onLoadCharacter(characterFromBytes(bytes));
      }
    } on FormatException {
      _snack('"${info.name}" is not a weapon, a ride or a character');
    }
  }

  Future<void> openSaves() async {
    final pick = await showSaves(
      context,
      characters: widget.characters,
      rides: widget.rides,
      weapons: s.library,
      first: SavesTab.weapons,
      pad: inputMode == InputMode.pad ? padKind : null,
    );
    if (!mounted) return;
    switch (pick) {
      case PickWeapon(:final design):
        ctl.load(design);
        s.savedAs = design.name;
        sfx.play(Blip.select);
      case PickRide(:final design):
        widget.onLoadRide(design);
      case PickCharacter(:final design):
        widget.onLoadCharacter(design);
      case PickLocker():
        await loadFromLocker();
      case null:
        break;
    }
  }

  /// The weapon as a picture, also kept in the Locker's Pictures.
  Future<void> exportPng() async {
    final services = Shell.of(context);
    final png = await picture(1024);
    if (png == null) return;
    final d = ctl.design;
    final msg = await Exports.save(
      services.exporter,
      '${Exports.fileName(d.name, 'weapon')}.png',
      png,
      pad: inputMode == InputMode.pad,
      mimeType: 'image/png',
    );
    final locker = services.locker;
    if (locker.ready) {
      await locker.save(
        type: AssetType.picture,
        name: d.name,
        bytes: png,
        extension: 'png',
        tags: ['weapon', d.type, 'character creator'],
        thumbnail: await picture(256),
      );
    }
    if (msg != null) _snack(msg);
  }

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

  Future<void> _menu() async {
    final choice = await showCreatorMenu(
      context,
      input: this,
      pages: () => creatorMenuPages(
        context,
        subject: SubjectKind.weapons,
        name: ctl.design.name,
        canUndo: ctl.canUndo,
        canRedo: ctl.canRedo,
        look: s.look,
        backdrop: _backdrop,
        shot: _shotName,
        onLook: toggleLook,
        onBackdrop: (d) {
          saveBackdrop(Shell.of(context).settings, _backdrop.step(d));
          setState(() {});
        },
        onShot: (d) => _goShot(_shot + d + _shots.length),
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
      case 'png':
        await exportPng();
      case 'random':
        _randomise(all: true);
      case 'subject:character':
        widget.onSubject(SubjectKind.character);
      case 'subject:rides':
        widget.onSubject(SubjectKind.rides);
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
              tabs: [for (final c in _cats) (c.icon, c.label)],
              category: cat,
              onCategory: goCategory,
              pages: [for (final p in category.pages) p.label],
              page: _pageIndex,
              onPage: goPage,
              name: ctl.design.name,
              caption:
                  '${ctl.design.custom ? 'Remade ${ctl.type.label.toLowerCase()}' : ctl.type.label}'
                  ' · ${category.label} › ${page.label}',
              shot: _shotName,
              onMenu: _menu,
              onView: _cycleView,
              onRename: rename,
              onUndo: ctl.canUndo ? ctl.undo : null,
              onShuffle: _randomise,
              shuffleTip: switch (category.shuffle) {
                WeaponShuffle.all => 'Randomise the weapon',
                WeaponShuffle.parts => 'Mix random parts',
                WeaponShuffle.colours => 'Randomise the colourway',
              },
              stage: WeaponStage(
                key: _stageKey,
                controller: ctl,
                factory: Studio.of(context).weapons,
                cam: cam,
                look: s.look,
                backdrop: _backdrop,
              ),
              panel: (compact) => RowPanel(
                key: ValueKey('weapon/${category.id}/${page.label}'),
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
}
