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
  bool light = false;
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
  });
  final RideSession session;
  final Sfx sfx;

  /// Switches the creator back to the character.
  final VoidCallback onCharacter;

  /// A character was picked from the Asset Locker while in ride mode.
  final ValueChanged<CharacterDesign> onLoadCharacter;

  @override
  State<RideHome> createState() => RideHomeState();
}

class RideHomeState extends State<RideHome> {
  RideSession get s => widget.session;
  RideController get ctl => s.ctl;
  RideCam get cam => s.cam;
  Sfx get sfx => widget.sfx;

  final _stageKey = GlobalKey<RideStageState>();
  final _panelScroll = ScrollController();
  bool _padMode = false;
  double _split = 0.42;
  final _root = FocusNode(debugLabel: 'ride creator');
  final _panelFocus = FocusNode(debugLabel: 'ride panel', skipTraversal: true);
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
    cam.go(page.shot);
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
    ctl.endPreview();
    _panelScroll.dispose();
    _name.dispose();
    _root.dispose();
    _panelFocus.dispose();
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

  bool get _editingText =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _focusPanel() {
    for (final n in _panelFocus.descendants) {
      if (n.canRequestFocus && !n.skipTraversal && n.context != null) {
        n.requestFocus();
        return;
      }
    }
  }

  // ------------------------------------------------------------ navigation

  void _arrive() {
    ctl.endPreview();
    cam.go(page.shot);
    sfx.play(Blip.tab);
    if (_panelScroll.hasClients) _panelScroll.jumpTo(0);
  }

  void goCategory(int i, {int? pageIndex}) {
    final n = _cats.length;
    setState(() {
      s.category = (i % n + n) % n;
      if (pageIndex != null) s.pages[s.category] = pageIndex;
    });
    _arrive();
  }

  void goPage(int i) {
    final n = category.pages.length;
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

  void _cycleView() {
    final order = _views;
    cam.go(order[(order.indexOf(cam.shot) + 1) % order.length]);
    setState(() {});
  }

  void _toggleLook() => setState(
    () => s.look = s.look == FacetLook.ps1 ? FacetLook.clean : FacetLook.ps1,
  );

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_padMode && !e.logicalKey.keyLabel.startsWith('Game')) {
      setState(() => _padMode = false);
    }
    if (_editingText) return KeyEventResult.ignored;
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
        goPage(_pageIndex - 1);
      case LogicalKeyboardKey.bracketRight:
        goPage(_pageIndex + 1);
      case LogicalKeyboardKey.keyR:
        _randomise(all: shift);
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
        goPage(_pageIndex - 1);
      case PadButton.r2:
        goPage(_pageIndex + 1);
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
    if (st == null || st.ride == null) return null;
    final img = await st.snapshot(ui.Size(size + 0.0, size + 0.0));
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  Future<void> save() async {
    // (A name still being typed is the name it is saved under.)
    ctl.rename(_name.text);
    final d = ctl.design;
    final services = Shell.of(context);
    await s.library!.save(d);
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

  Future<void> exportPng() async {
    final services = Shell.of(context);
    final png = await _png(1024);
    if (png == null) return;
    final f = ctl.design.name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim();
    final msg = await services.exporter.exportFile(
      '${f.isEmpty ? 'ride' : f}.png',
      png,
      mimeType: 'image/png',
    );
    if (msg != null) _snack(msg);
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
              ('save', Icons.save_outlined, 'Save ride'),
              ('load', Icons.folder_open_outlined, 'Load from Asset Locker'),
              ('png', Icons.image_outlined, 'Export picture (.png)'),
              ('random', Icons.casino_outlined, 'Randomise everything'),
              ('character', Icons.person, 'Make a character'),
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
      case 'png':
        await exportPng();
      case 'random':
        _randomise(all: true);
      case 'character':
        widget.onCharacter();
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
  Widget build(BuildContext context) => PadListener(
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
        _prompts(),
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
              Expanded(flex: 9, child: _stageFrame(big: false)),
            ],
          ),
        ),
      ),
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
        visualDensity: VisualDensity.compact,
      );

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

  Widget _glyph(PadButton b, String key) =>
      _Glyph(_padMode ? padLabel(b, PadInput.instance.kind) : key);

  Widget _categoryBar({required bool big, bool tall = false}) {
    final size = big ? 58.0 : 34.0;
    final cats = _cats;
    final n = cats.length;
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
                          category: Category(
                            cats[i].id,
                            cats[i].label,
                            cats[i].icon,
                            const [],
                            Shuffle.all,
                          ),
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
            _iconButton(Icons.person, 'Make a character', widget.onCharacter),
            _iconButton(Icons.casino_outlined, 'Randomise', _randomise),
            _iconButton(Icons.menu, 'Menu', _menu),
          ],
        ],
      ),
    );
  }

  Widget _panel({bool compact = false}) {
    final ctx = RideCtx(
      ctl,
      s.look,
      s.thumbs!,
      library: s.library,
      onShot: (shot) => setState(() => cam.go(shot)),
    );
    final area = category.area;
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
                      for (var i = 0; i < category.pages.length; i++)
                        _SubTabButton(
                          label: category.pages[i].label,
                          selected: i == _pageIndex,
                          onTap: () => goPage(i),
                        ),
                    ],
                  ),
                ),
              ),
              if (!compact)
                Tooltip(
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
                      key: ValueKey('ride/${category.id}/${page.label}'),
                      child: page.build(ctx),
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

  static const _viewIcons = <String, (IconData, String)>{
    'full': (Icons.skateboarding, 'Whole ride'),
    'deck top': (Icons.vertical_align_top, 'Top'),
    'underside': (Icons.vertical_align_bottom, 'Underside'),
  };

  Widget _stageFrame({required bool big}) => BevelPanel(
    color: Cc.night,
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
                for (final v in _views)
                  _StageButton(
                    icon: _viewIcons[v]?.$1 ?? Icons.videocam_outlined,
                    tip: _viewIcons[v]?.$2 ?? v,
                    on: cam.shot == v,
                    onTap: () => setState(() => cam.go(v)),
                  ),
                _StageButton(
                  icon: Icons.center_focus_strong,
                  tip: 'Reset view (Home)',
                  onTap: () => setState(() => cam.go(page.shot)),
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
                  label: s.look == FacetLook.ps1 ? 'PS1' : 'CLEAN',
                  tip: 'PS1 or clean look (P)',
                  onTap: _toggleLook,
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
