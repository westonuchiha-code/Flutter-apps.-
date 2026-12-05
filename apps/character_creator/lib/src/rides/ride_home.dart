part of '../home.dart';

/// What ride mode keeps while the creator is on the character: the ride
/// and its undo history, where its camera was, the page it was on, and
/// the services that build its models and pictures.
class RideSession {
  RideSession({
    this.library,
    RideController? controller,
    this.category = 0,
    int page = 0,
  }) : ctl = controller ?? RideController() {
    if (page != 0) pages[category] = page;
  }
  final RideController ctl;
  final cam = RideCam();
  int category;
  final pages = <int, int>{};
  FacetLook look = FacetLook.ps1;
  bool lookRead = false;
  bool light = false;

  /// The name the ride was last saved or loaded under.
  String? savedAs;
  RideLibrary? library;
  RideFactory? factory;
  RideThumbs? thumbs;
}

/// The creator in ride mode: the same screen as the character's (title
/// bar, categories, pages, preview), over a [RideSession].
class RideHome extends StatefulWidget {
  const RideHome({
    super.key,
    required this.session,
    required this.sfx,
    required this.onCharacter,
    required this.onLoadCharacter,
    this.characters,
  });
  final RideSession session;
  final Sfx sfx;

  /// Switches the creator back to the character.
  final VoidCallback onCharacter;

  /// A character was picked from the Asset Locker while in ride mode.
  final ValueChanged<CharacterDesign> onLoadCharacter;

  /// The characters saved on this device (for the saves screen).
  final CharacterLibrary? characters;

  @override
  State<RideHome> createState() => RideHomeState();
}

class RideHomeState extends State<RideHome> with CreatorInput<RideHome> {
  RideSession get s => widget.session;
  RideController get ctl => s.ctl;
  RideCam get cam => s.cam;
  Sfx get sfx => widget.sfx;

  final _stageKey = GlobalKey<RideStageState>();
  double _split = 0.42;
  final _root = FocusNode(debugLabel: 'ride creator');

  /// The page's cursor, its grids and the colour mixer.
  late final PanelNav nav = PanelNav(sfx: sfx);

  /// Where R3 is in the camera shots (0: the page's own).
  int _shot = 0;
  late final _name = TextEditingController(text: ctl.design.name);

  List<RideCategory> get _cats => rideCategories(ctl.type);
  int get cat => s.category.clamp(0, _cats.length - 1);
  RideCategory get category => _cats[cat];
  int get _pageIndex => (s.pages[cat] ?? 0).clamp(0, category.pages.length - 1);
  RidePage get page => category.pages[_pageIndex];

  @override
  void initState() {
    super.initState();
    ctl.addListener(_changed);
    nav.addListener(_redraw);
    cam.go(page.shot);
    startInput();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (s.factory == null) {
      // (As the character's: on this thread and without pictures in
      // widget tests.)
      final studio = Studio.of(context);
      s.factory = RideFactory(inline: studio.factory.inline);
      s.thumbs = RideThumbs(s.factory!, enabled: studio.thumbs.enabled);
    }
    if (!s.lookRead) {
      s.lookRead = true;
      s.look = savedLook(Shell.of(context).settings);
    }
    if (s.library == null) {
      s.library = RideLibrary(Shell.of(context).storage);
      s.library!.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    ctl.removeListener(_changed);
    nav.removeListener(_redraw);
    stopInput();
    ctl.endPreview();
    nav.dispose();
    _name.dispose();
    _root.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (ctl.design.name != _name.text && !_editingText) {
      _name.text = ctl.design.name;
    }
    final p = ctl.problem;
    if (p != null) {
      ctl.problem = null;
      sfx.play(Blip.error);
      _snack('Can\'t do that: $p');
    }
    setState(() {});
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// What a page needs to build its rows (null until the services are
  /// made).
  RideCtx? get rideCtx => s.thumbs == null
      ? null
      : RideCtx(
          ctl,
          s.look,
          s.thumbs!,
          library: s.library,
          onShot: (shot) => setState(() => cam.go(shot)),
          onLoaded: (name) => s.savedAs = name,
        );

  /// Points the cursor's memory at the page on show.
  void _syncNav() {
    nav.source = () {
      final c = rideCtx;
      return c == null ? const [] : page.rows(c);
    };
    nav.showPage('ride/${ctl.type.id}/${category.id}/${page.label}');
  }

  bool get _editingText =>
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
    ctl.randomise(all ? null : category.area);
    sfx.play(Blip.random);
  }

  List<String> get _views => [
    'full',
    for (final f in ctl.type.surfaces) f.shot,
  ];

  /// The shots R3 steps through: the page's own, then each view.
  List<String> get _shots => [page.shot, ..._views];

  void _goShot(int i) {
    final order = _shots;
    _shot = i % order.length;
    cam.go(order[_shot]);
    setState(() {});
  }

  void _cycleView() => _goShot(_shot + 1);

  @override
  void toggleLook() {
    setState(
      () => s.look = s.look == FacetLook.ps1 ? FacetLook.clean : FacetLook.ps1,
    );
    saveLook(Shell.of(context).settings, s.look);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // (A controller's buttons come through PadListener.)
    if (isPadKey(e.logicalKey)) return KeyEventResult.ignored;
    if (_editingText) return KeyEventResult.ignored;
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

  Future<Uint8List?> picture(int size) async {
    final st = _stageKey.currentState;
    if (st == null || st.ride == null) return null;
    final img = await st.snapshot(ui.Size(size + 0.0, size + 0.0));
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  Future<void> save() async {
    // (A name still being typed is the name it is saved under.)
    ctl.rename(_name.text);
    final lib = s.library!;
    if (lib.has(ctl.design.name) && s.savedAs != ctl.design.name) {
      switch (await askReplace(context, ctl.design.name)) {
        case SaveOver.cancel:
          return;
        case SaveOver.keepBoth:
          ctl.rename(freeName(ctl.design.name, lib.items.map((r) => r.name)));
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
      bytes: rideBytes(d),
      extension: 'json',
      tags: ['ride', d.type, 'character creator'],
      thumbnail: thumb,
      extra: const {'kind': ItemDesign.kind},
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
        ctl.load(rideFromBytes(bytes));
        sfx.play(Blip.select);
      } else {
        // (A character: the creator goes back to it.)
        widget.onLoadCharacter(characterFromBytes(bytes));
      }
    } on FormatException {
      _snack('"${info.name}" is not a ride or a character');
    }
  }

  Future<void> openSaves() async {
    final pick = await showSaves(
      context,
      characters: widget.characters,
      rides: s.library,
      ridesFirst: true,
    );
    if (!mounted) return;
    switch (pick) {
      case PickRide(:final design):
        ctl.load(design);
        s.savedAs = design.name;
        _name.text = design.name;
        sfx.play(Blip.select);
      case PickCharacter(:final design):
        widget.onLoadCharacter(design);
      case PickLocker():
        await loadFromLocker();
      case null:
        break;
    }
  }

  /// The ride as a 3D model file, also kept in the Locker's Models.
  Future<void> exportGlb() async {
    final services = Shell.of(context);
    final d = ctl.design;
    final glb = await runInBackground(rideGlbJob, (d.toJson(), s.look.index));
    if (!mounted) return;
    final msg = await Exports.save(
      services.exporter,
      '${Exports.fileName(d.name, 'ride')}.glb',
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
        tags: ['ride', d.type, 'character creator'],
        thumbnail: await picture(256),
      );
    }
    if (msg != null) _snack(msg);
  }

  Future<void> exportPng() async {
    final services = Shell.of(context);
    final png = await picture(1024);
    if (png == null) return;
    final d = ctl.design;
    final msg = await Exports.save(
      services.exporter,
      '${Exports.fileName(d.name, 'ride')}.png',
      png,
      pad: inputMode == InputMode.pad,
      mimeType: 'image/png',
    );
    // (Pictures go to the Locker's Pictures too.)
    final locker = services.locker;
    if (locker.ready) {
      await locker.save(
        type: AssetType.picture,
        name: d.name,
        bytes: png,
        extension: 'png',
        tags: ['ride', d.type, 'character creator'],
        thumbnail: await picture(256),
      );
    }
    if (msg != null) _snack(msg);
  }

  /// Asks for the ride's name (a controller: on the on-screen keyboard).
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
                ('save', Icons.save_outlined, 'Save ride'),
                ('saves', Icons.collections_bookmark_outlined, 'My saves'),
                ('load', Icons.folder_open_outlined, 'Load from Asset Locker'),
                ('glb', Icons.view_in_ar_outlined, 'Export 3D model (.glb)'),
                ('png', Icons.image_outlined, 'Export picture (.png)'),
                ('random', Icons.casino_outlined, 'Randomise everything'),
                ('character', Icons.person, 'Make a character'),
                (
                  'look',
                  Icons.blur_on,
                  s.look == FacetLook.ps1 ? 'Clean look' : 'PS1 look',
                ),
                (
                  'backdrop',
                  Icons.contrast,
                  s.light ? 'Dark backdrop' : 'Light backdrop',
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
        _randomise(all: true);
      case 'character':
        widget.onCharacter();
      case 'look':
        toggleLook();
      case 'backdrop':
        setState(() => s.light = !s.light);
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
  Widget build(BuildContext context) => inputScope(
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

  Widget _wide(Size size) {
    final panelW = (size.width * 0.42).clamp(360.0, 600.0);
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
        legendBar(big: size.width >= 1400),
      ],
    );
  }

  Widget _compact(Size size) => Column(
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

  Widget _tall(Size size) {
    final stageH = (size.height - 60) * _split;
    return Column(
      children: [
        _titleBar(compact: true),
        SizedBox(height: stageH, child: _stageFrame(big: false)),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (e) => setState(
            () => _split = (_split + e.delta.dy / (size.height - 60)).clamp(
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
          _SubjectSwitch(
            subject: SubjectKind.rides,
            onPick: (k) {
              if (k == SubjectKind.character) widget.onCharacter();
            },
          ),
          const SizedBox(width: 14),
        ] else
          _iconButton(Icons.person, 'Make a character', widget.onCharacter),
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
        _RandomButton(compact: compact, onTap: () => _randomise(all: true)),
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
                key: const Key('rideNameButton'),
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
                key: const Key('rideName'),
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

  Widget _categoryBar({required bool big, bool tall = false}) {
    final cats = _cats;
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
              tabs: [for (final c in cats) (c.icon, c.label)],
              selected: cat,
              big: big,
              before: bumper(PadButton.l2, 'Z', -1),
              after: bumper(PadButton.r2, 'C', 1),
              onPick: goCategory,
            ),
          ),
          if (!big && !tall) ...[
            _iconButton(Icons.person, 'Make a character', widget.onCharacter),
            _iconButton(Icons.casino_outlined, 'Randomise', _randomise),
            _iconButton(Icons.menu, 'Menu', _menu),
          ],
        ],
      ),
    );
  }

  Widget _panel({bool compact = false}) {
    _syncNav();
    final area = category.area;
    return BevelPanel(
      padding: EdgeInsets.all(compact ? 6 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pageTabs(
            labels: [for (final p in category.pages) p.label],
            selected: _pageIndex,
            onPick: goPage,
            mode: inputMode,
            hint: hint,
            trailing: compact || inputMode != InputMode.touch
                ? null
                : Tooltip(
                    message: area == null
                        ? 'Randomise everything'
                        : 'Randomise the ${category.label.toLowerCase()}',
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
              key: ValueKey('ride/${category.id}/${page.label}'),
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

  static const _viewIcons = <String, (IconData, String)>{
    'full': (Icons.skateboarding, 'Whole ride'),
    'deck top': (Icons.vertical_align_top, 'Top'),
    'underside': (Icons.vertical_align_bottom, 'Underside'),
  };

  Widget _stageFrame({required bool big, bool slim = false}) => BevelPanel(
    color: Cc.night,
    glow: camMode ? Cc.cyan : null,
    padding: const EdgeInsets.all(4),
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RideStage(
            key: _stageKey,
            controller: ctl,
            factory: s.factory!,
            cam: cam,
            look: s.look,
            light: s.light,
          ),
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
                  for (final v in _views)
                    _StageButton(
                      icon: _viewIcons[v]?.$1 ?? Icons.videocam_outlined,
                      tip: _viewIcons[v]?.$2 ?? v,
                      on: _shot > 0 && cam.shot == v,
                      onTap: () => _goShot(_views.indexOf(v) + 1),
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
                    label: s.look == FacetLook.ps1 ? 'PS1' : 'CLEAN',
                    tip: 'PS1 or clean look (Select / View, or P)',
                    onTap: toggleLook,
                  ),
                  const SizedBox(width: 4),
                  _Toggle(
                    label: s.light ? 'LIGHT' : 'DARK',
                    tip: 'Backdrop',
                    onTap: () => setState(() => s.light = !s.light),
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
                        '${ctl.type.label} · '
                        '${category.label} › ${page.label}',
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
