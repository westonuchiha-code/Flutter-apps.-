import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'row_panel.dart';
import 'sfx.dart';
import 'theme.dart';
import 'widgets.dart';

/// The screens on top (a dialog, the on-screen keyboard), newest last:
/// each takes the controller's buttons while it is open.
final padScopes = <void Function(PadButton button)>[];

/// What the creator is being driven with: it decides the hints shown
/// (a controller's own symbols, keys, or none while fingers are used).
enum InputMode { pad, keys, touch }

/// A preview camera the controller can steer: turned and tilted at a
/// rate (the right stick), zoomed at a rate (the triggers in camera
/// mode), nudged in steps (camera mode's d-pad).
abstract class OrbitCam {
  /// Radians a second to keep turning.
  double spin = 0;

  /// Radians a second to keep tilting (positive: the camera drops).
  double tilt = 0;

  /// How fast to keep zooming (positive: in; 1 doubles in under a second).
  double zoomRate = 0;

  void drag(double dx, double dy);

  /// Glides round by [yaw] and [pitch] radians (a d-pad step).
  void nudge(double yaw, double pitch);
  void zoom(double factor);
  void reset();
}

/// The right stick and triggers on Android, which hands sticks to the
/// app as motion events: MainActivity passes them on over a channel.
/// (Elsewhere pad_input reads them: `PadInput.instance.axes`.)
abstract final class AndroidPadAxes {
  static const _channel = MethodChannel('character_creator/pad');
  static PadAxes value = PadAxes.zero;
  static bool _listening = false;

  static void listen() {
    if (_listening || defaultTargetPlatform != TargetPlatform.android) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'axes') value = read(call.arguments);
    });
  }

  /// What the activity sent: right stick x and y (down is positive, as
  /// Android gives them), left and right trigger, then left stick x and
  /// y (the activity keeps the left stick from becoming d-pad keys).
  static PadAxes read(Object? arguments) {
    if (arguments is! List || arguments.length < 4) return PadAxes.zero;
    double n(int i) =>
        i < arguments.length ? (arguments[i] as num?)?.toDouble() ?? 0 : 0;
    return PadAxes(
      rx: PadAxes.stick(n(0), 1),
      ry: -PadAxes.stick(n(1), 1),
      lt: PadAxes.trigger(n(2), 1),
      rt: PadAxes.trigger(n(3), 1),
      lx: PadAxes.stick(n(4), 1),
      ly: -PadAxes.stick(n(5), 1),
    );
  }
}

/// How both of the creator's screens (the character's and the ride's)
/// are driven, console style: one controller layout, the input mode,
/// the stick camera, the help screen and the button legend.
///
/// Controller: up and down move the cursor through the page's rows;
/// left and right change the row's value on the spot; A opens the grid
/// of every choice (A picks there, B cancels); LB/RB flip the pages of
/// the category, LT/RT the categories (both wrap round); X shuffles the
/// page; only the d-pad moves through the rows: the left stick zooms (up
/// and down) and turns the model, the right stick turns and tilts it, R3
/// steps through the
/// camera shots, L3 goes back to the page's own; Y is camera mode (the
/// d-pad turns the model, the triggers zoom, for pads without a right
/// stick); Start is the menu (menu.dart: everything else is in it) and
/// Select steps the look (PS1 … Clean).
mixin CreatorInput<T extends StatefulWidget> on State<T> {
  InputMode inputMode = defaultTargetPlatform == TargetPlatform.android
      ? InputMode.touch
      : InputMode.keys;

  /// The d-pad turns the camera instead of moving the cursor.
  bool camMode = false;

  /// The help screen (Select) is up.
  bool helpOpen = false;

  /// Whose symbols the hints show; set to see another controller's
  /// (tests, screenshots).
  PadKind? padKindOverride;
  PadKind get padKind => padKindOverride ?? PadInput.instance.kind;

  Ticker? _inputTicker;
  final _zoomHeld = <PadButton>{};
  final _padKeys = PadKeys(
    android: defaultTargetPlatform == TargetPlatform.android,
  );

  // ---- what the screen provides

  OrbitCam get orbitCam;
  Sfx get inputSfx;
  PanelNav get panelNav;

  /// False while another screen has the controller (the other mode).
  bool get inputActive => true;

  /// How many pages the category on show has.
  int get pageCount;
  void stepCategory(int direction);
  void stepPage(int direction);
  void shuffleHere();

  /// Whether this page has a shuffle (the Moves pages do not).
  bool get canShuffle => true;
  void openMenu();

  /// Select / View: the next look (PS1, 360 … Clean, then PS1 again);
  /// [step] -1 goes back one.
  void toggleLook([int step = 1]);

  /// R3: the next camera shot. L3: back to the page's own.
  void nextShot();
  void pageShot();
  void dropPreview();

  // ---- life

  void startInput() {
    AndroidPadAxes.listen();
    _inputTicker = Ticker(_steer)..start();
  }

  void stopInput() {
    _inputTicker?.dispose();
    _inputTicker = null;
  }

  void setInputMode(InputMode m) {
    if (m == inputMode || !mounted) return;
    setState(() {
      inputMode = m;
      if (m != InputMode.pad) camMode = false;
    });
  }

  /// Whether [key] came from a controller (not the keyboard). Windows
  /// sends every controller press as a game-button key too; taking that
  /// for the keyboard flipped the layout and lost the cursor each press.
  bool isPadKey(LogicalKeyboardKey key) =>
      _padKeys.buttonFor(key) != null || isGameButtonKey(key);

  // (Android: a trigger pulled is seen on its axis; most pads also send
  // it as a button, so a pull reported both ways counts once.)
  final _triggerAt = <PadButton, (DateTime, bool)>{};
  final _triggerDown = <PadButton>{};

  /// Each frame: the right stick turns the camera; in camera mode the
  /// triggers zoom; on Android a trigger pulled flips the category.
  void _steer(Duration _) {
    final cam = orbitCam;
    if (!inputActive) {
      cam
        ..spin = 0
        ..tilt = 0
        ..zoomRate = 0;
      return;
    }
    var a = PadInput.instance.axes;
    final android = AndroidPadAxes.value;
    if (android.amount > a.amount) a = android;
    final sticks = a.rx != 0 || a.ry != 0 || a.lx != 0 || a.ly != 0;
    if (sticks && inputMode != InputMode.pad) setInputMode(InputMode.pad);
    // The right stick turns and tilts; the left one turns too and, up and
    // down, zooms in and out (the d-pad alone moves through the rows).
    cam.spin = -(a.rx + a.lx).clamp(-1.0, 1.0) * 2.8;
    cam.tilt = -a.ry * 1.5;
    final stickZoom = a.ly * 1.5;
    for (final (b, v) in [
      (PadButton.l2, android.lt),
      (PadButton.r2, android.rt),
    ]) {
      if (!_triggerDown.contains(b) && v > 0.6) {
        _triggerDown.add(b);
        if (!camMode) _trigger(b, fromAxis: true);
      } else if (_triggerDown.contains(b) && v < 0.3) {
        _triggerDown.remove(b);
      }
    }
    if (!camMode) {
      cam.zoomRate = stickZoom;
      return;
    }
    // (A trigger that is only a button zooms at full speed.)
    final out = math.max(a.lt, _zoomHeld.contains(PadButton.l2) ? 1.0 : 0.0);
    final into = math.max(a.rt, _zoomHeld.contains(PadButton.r2) ? 1.0 : 0.0);
    cam.zoomRate = ((into - out) * 1.5 + stickZoom).clamp(-1.5, 1.5);
  }

  void _trigger(PadButton b, {required bool fromAxis}) {
    final now = DateTime.now();
    final last = _triggerAt[b];
    if (last != null &&
        last.$2 != fromAxis &&
        now.difference(last.$1) < const Duration(milliseconds: 250)) {
      return;
    }
    _triggerAt[b] = (now, fromAxis);
    if (fromAxis) setInputMode(InputMode.pad);
    stepCategory(b == PadButton.l2 ? -1 : 1);
  }

  // ---- the controller

  /// A controller button (also what tests press).
  void handlePad(PadButton b) => onPad(b);

  void onPad(PadButton b) {
    setInputMode(InputMode.pad);
    dispatch(b);
  }

  /// What [b] does (a controller's button, or the key that stands for
  /// it: the arrows, Enter, Escape).
  void dispatch(PadButton b) {
    if (padScopes.isNotEmpty) {
      padScopes.last(b);
      return;
    }
    // (A page of its own on top, the Paint page: it listens itself.)
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      if (b == PadButton.east) Navigator.of(context).maybePop();
      return;
    }
    if (helpOpen) {
      setState(() => helpOpen = false);
      inputSfx.play(Blip.back);
      return;
    }
    if (b == PadButton.l2 || b == PadButton.r2) {
      _zoomHeld.add(b);
      if (!camMode) _trigger(b, fromAxis: false);
      return;
    }
    final cam = orbitCam;
    if (camMode) {
      switch (b) {
        case PadButton.left:
          cam.nudge(0.5, 0);
        case PadButton.right:
          cam.nudge(-0.5, 0);
        case PadButton.up:
          cam.nudge(0, -0.22);
        case PadButton.down:
          cam.nudge(0, 0.22);
        case PadButton.south:
        case PadButton.r3:
          nextShot();
          inputSfx.play(Blip.tab);
        case PadButton.l3:
          pageShot();
        case PadButton.north:
        case PadButton.east:
          setState(() => camMode = false);
          inputSfx.play(Blip.back);
        case PadButton.start:
          openMenu();
        case PadButton.select:
          toggleLook();
          inputSfx.play(Blip.tab);
        default:
          break;
      }
      return;
    }
    if (panelNav.handle(b, context)) return;
    switch (b) {
      case PadButton.east:
        // (Nothing to back out of: the page stays as it is.)
        dropPreview();
      case PadButton.l1:
        stepPage(-1);
      case PadButton.r1:
        stepPage(1);
      case PadButton.west:
        if (panelNav.layer == null) shuffleHere();
      case PadButton.north:
        dropPreview();
        setState(() => camMode = true);
        inputSfx.play(Blip.tab);
      case PadButton.r3:
        nextShot();
        inputSfx.play(Blip.tab);
      case PadButton.l3:
        pageShot();
      case PadButton.start:
        openMenu();
      case PadButton.select:
        toggleLook();
        inputSfx.play(Blip.tab);
      default:
        break;
    }
  }

  void onPadRelease(PadButton b) => _zoomHeld.remove(b);

  /// The keyboard's stand-ins for the controller: arrows, Enter or
  /// Space, Escape, Q/E for pages, Z/C (and Page Up/Down)
  /// for categories, H for the help (H opens it). Null: not one of them.
  PadButton? keyButton(LogicalKeyboardKey k) => switch (k) {
    LogicalKeyboardKey.arrowUp => PadButton.up,
    LogicalKeyboardKey.arrowDown => PadButton.down,
    LogicalKeyboardKey.arrowLeft => PadButton.left,
    LogicalKeyboardKey.arrowRight => PadButton.right,
    LogicalKeyboardKey.enter ||
    LogicalKeyboardKey.numpadEnter ||
    LogicalKeyboardKey.space => PadButton.south,
    // (Not Backspace: that key only ever rubs out a letter.)
    LogicalKeyboardKey.escape => PadButton.east,
    LogicalKeyboardKey.keyQ || LogicalKeyboardKey.bracketLeft => PadButton.l1,
    LogicalKeyboardKey.keyE || LogicalKeyboardKey.bracketRight => PadButton.r1,
    LogicalKeyboardKey.keyZ || LogicalKeyboardKey.pageUp => PadButton.l2,
    LogicalKeyboardKey.keyC || LogicalKeyboardKey.pageDown => PadButton.r2,
    LogicalKeyboardKey.keyP => PadButton.select,
    LogicalKeyboardKey.keyM => PadButton.start,
    LogicalKeyboardKey.keyR => PadButton.west,
    LogicalKeyboardKey.keyV => PadButton.r3,
    LogicalKeyboardKey.home => PadButton.l3,
    _ => null,
  };

  // ---- widgets

  /// Wraps the screen: hears the controller, and notices fingers and the
  /// mouse (which change the hints). The help screen goes over it.
  Widget inputScope({required Widget child}) => Listener(
    onPointerDown: (e) => setInputMode(
      e.kind == PointerDeviceKind.mouse ? InputMode.keys : InputMode.touch,
    ),
    child: PadListener(
      onButton: onPad,
      onRelease: onPadRelease,
      child: TouchUi(
        touch: inputMode == InputMode.touch,
        pad: inputMode == InputMode.pad ? padKind : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (helpOpen)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => helpOpen = false),
                  child: PadHelp(
                    kind: inputMode == InputMode.keys ? null : padKind,
                    items: helpItems,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// Every button and what it does (the help screen).
  List<LegendItem> get helpItems => const [
    (
      buttons: [PadButton.up, PadButton.down],
      keys: '↑ ↓',
      label: 'Move up and down the list',
    ),
    (
      buttons: [PadButton.left, PadButton.right],
      keys: '← →',
      label: 'Change the value on the spot',
    ),
    (
      buttons: [PadButton.south],
      keys: 'Enter',
      label: 'All the choices (a grid of pictures); choose there',
    ),
    (buttons: [PadButton.east], keys: 'Esc', label: 'Back / cancel'),
    (
      buttons: [PadButton.l1, PadButton.r1],
      keys: 'Q  E',
      label: 'Pages of this category',
    ),
    (buttons: [PadButton.l2, PadButton.r2], keys: 'Z  C', label: 'Categories'),
    (buttons: [PadButton.west], keys: 'R', label: 'Shuffle this page'),
    (
      buttons: [PadButton.l3],
      keys: '',
      label: 'Left stick: up and down zoom, left and right turn',
    ),
    (
      buttons: [PadButton.r3],
      keys: 'V',
      label: 'Right stick turns and tilts; click it for the next shot',
    ),
    (
      buttons: [PadButton.l3],
      keys: 'Home',
      label: 'Click the left stick: back to this page\'s shot',
    ),
    (
      buttons: [PadButton.north],
      keys: 'A D W S',
      label: 'Camera mode: the d-pad turns, triggers zoom',
    ),
    (
      buttons: [PadButton.start],
      keys: 'M',
      label: 'Menu: undo, name, save, load, export, looks, settings',
    ),
    (buttons: [PadButton.select], keys: 'P', label: 'Next look'),
    (buttons: [], keys: 'H', label: 'This help (Menu, More, Controls)'),
  ];

  /// The symbol for [button] on the controller in use, or the [key] that
  /// does the same on a keyboard (nothing while fingers are used).
  Widget hint(PadButton button, String key, {double size = 22}) =>
      switch (inputMode) {
        InputMode.pad => PadGlyph(button, padKind, size: size),
        InputMode.keys => KeyGlyph(key, size: size),
        InputMode.touch => const SizedBox.shrink(),
      };

  /// The buttons that do something now, for the prompts along the
  /// bottom. (The bumpers and triggers are drawn on the page and category
  /// tabs they flip; the sticks are in the menu's Controls.)
  List<LegendItem> get legendItems {
    if (camMode) {
      return const [
        (buttons: [PadButton.left, PadButton.right], keys: '', label: 'Turn'),
        (buttons: [PadButton.up, PadButton.down], keys: '', label: 'Tilt'),
        (buttons: [PadButton.l2, PadButton.r2], keys: '', label: 'Zoom'),
        (buttons: [PadButton.south], keys: '', label: 'Next shot'),
        (buttons: [PadButton.east], keys: '', label: 'Done'),
      ];
    }
    final layer = panelNav.layer != null;
    final pad = inputMode == InputMode.pad;
    return [
      ...panelNav.legend(),
      if (!layer) ...[
        if (canShuffle)
          (buttons: const [PadButton.west], keys: 'R', label: 'Shuffle'),
        if (pad)
          (buttons: const [PadButton.north], keys: '', label: 'Camera')
        else
          (buttons: const [PadButton.r3], keys: 'V', label: 'View'),
        (buttons: const [PadButton.start], keys: 'M', label: 'Menu'),
        (buttons: const [PadButton.select], keys: 'P', label: 'Look'),
      ],
    ];
  }

  /// [items] as a row of prompts: each button's symbol on the controller
  /// in use (or its key) and what it does. A prompt can be clicked: it
  /// does what its button does ([onPress]). The row is drawn smaller
  /// rather than cut short where there is no room for it all.
  Widget prompts(
    List<LegendItem> items, {
    bool big = false,
    void Function(PadButton b)? onPress,
  }) {
    final pad = inputMode == InputMode.pad;
    final kind = padKind;
    Widget item(LegendItem it) {
      final row = Padding(
        padding: EdgeInsets.symmetric(horizontal: big ? 12 : 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pad)
              for (final b in it.buttons)
                Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: PadGlyph(b, kind, size: big ? 30 : 22),
                )
            else if (it.keys.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 3),
                child: KeyGlyph(it.keys, size: big ? 28 : 22),
              ),
            SizedBox(width: big ? 6 : 2),
            Text(it.label, style: Cc.label(big ? 19 : 14, color: Cc.text)),
          ],
        ),
      );
      // (A pair of buttons has no one thing to do.)
      if (it.buttons.length != 1) return row;
      return InkWell(
        canRequestFocus: false,
        onTap: () => (onPress ?? dispatch)(it.buttons.single),
        child: row,
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final it in items)
            if (pad ? it.buttons.isNotEmpty : it.keys.isNotEmpty) item(it),
        ],
      ),
    );
  }

  /// The button prompts along the bottom (nothing while fingers are
  /// used). [big]: sized to be read from across a room. [inset]: the
  /// screen's safe area.
  Widget legendBar({bool big = false, EdgeInsets inset = EdgeInsets.zero}) {
    if (inputMode == InputMode.touch) return SizedBox(height: inset.bottom);
    return Container(
      height: (big ? 50 : 34) + inset.bottom,
      color: camMode ? const Color(0xFF0B2A3A) : Cc.bevelLo,
      padding: EdgeInsets.fromLTRB(
        math.max(4, inset.left - 12),
        0,
        math.max(4, inset.right - 12),
        inset.bottom,
      ),
      child: Row(
        children: [
          if (camMode)
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Text(
                'CAMERA',
                style: Cc.head(big ? 20 : 15, color: Cc.cyan),
              ),
            ),
          Expanded(
            child: prompts([
              for (final it in legendItems)
                // (A small screen has no room for what goes without
                // saying.)
                if (big || it.label != 'Move') it,
            ], big: big),
          ),
        ],
      ),
    );
  }
}

/// A dialog or page on top of the creator that a controller drives:
/// while it is open it takes the buttons (the d-pad moves the focus, A
/// presses, B closes; [onButton] first, true if it used the button).
/// [focusFirst]: put the cursor on the first thing at once.
class PadScope extends StatefulWidget {
  const PadScope({
    super.key,
    required this.child,
    this.onButton,
    this.focusFirst = false,
    this.autofocus = true,
  });
  final Widget child;
  final bool Function(PadButton b)? onButton;
  final bool focusFirst, autofocus;

  @override
  State<PadScope> createState() => _PadScopeState();
}

class _PadScopeState extends State<PadScope> {
  final _node = FocusNode(debugLabel: 'pad scope', skipTraversal: true);
  final _keys = PadKeys(
    android: defaultTargetPlatform == TargetPlatform.android,
  );

  PadHandle? _onTop;

  @override
  void initState() {
    super.initState();
    padScopes.add(_on);
    // (Its PadListener goes quiet while a route is on top of this one: a
    // drop-down it opened, which has no listener of its own, still gets
    // the controller through this.)
    _onTop = PadInput.instance.attach(
      onButton: _on,
      enabled: () => mounted && !(ModalRoute.of(context)?.isCurrent ?? true),
    );
    if (widget.focusFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _enter();
      });
    }
  }

  @override
  void dispose() {
    padScopes.remove(_on);
    _onTop?.detach();
    _node.dispose();
    super.dispose();
  }

  void _enter() {
    for (final n in _node.descendants) {
      if (n.canRequestFocus && !n.skipTraversal && n.context != null) {
        n.requestFocus();
        return;
      }
    }
  }

  void _on(PadButton b) {
    if (!mounted) return;
    // (A menu this opened on top of itself, a setting's drop-down: the
    // buttons drive that.)
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      driveFocus(b, context);
      return;
    }
    if (widget.onButton?.call(b) ?? false) return;
    final f = FocusManager.instance.primaryFocus;
    final inside = f != null && f != _node && _node.descendants.contains(f);
    switch (b) {
      case PadButton.up:
      case PadButton.down:
      case PadButton.left:
      case PadButton.right:
        if (!inside) {
          _enter();
          return;
        }
        if (f is AdjustNode && (b == PadButton.left || b == PadButton.right)) {
          f.onAdjust?.call(b == PadButton.left ? -1 : 1);
          return;
        }
        f.focusInDirection(switch (b) {
          PadButton.up => TraversalDirection.up,
          PadButton.down => TraversalDirection.down,
          PadButton.left => TraversalDirection.left,
          _ => TraversalDirection.right,
        });
      case PadButton.south:
        if (!inside) {
          _enter();
          return;
        }
        final c = f.context;
        if (c != null) Actions.maybeInvoke(c, const ActivateIntent());
      case PadButton.east:
      // (Start closes what it opened, or any page on top: nothing on top
      // of the creator can keep the pad from getting back to it.)
      case PadButton.start:
        Navigator.of(context).maybePop();
      default:
        break;
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    final pad = _keys.read(e);
    if (pad == null) return KeyEventResult.ignored;
    if (pad.fire) _on(pad.button);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => PadListener(
    keys: false,
    onButton: _on,
    child: Focus(
      focusNode: _node,
      autofocus: widget.autofocus,
      onKeyEvent: _key,
      child: widget.child,
    ),
  );
}

/// [b] on whatever has the keyboard focus in a route on top of [context]
/// that has no [PadScope] of its own (a drop-down's list): the d-pad
/// moves the focus, A presses, B and Start close it.
void driveFocus(PadButton b, BuildContext context) {
  final f = FocusManager.instance.primaryFocus;
  switch (b) {
    case PadButton.up:
    case PadButton.down:
    case PadButton.left:
    case PadButton.right:
      final dir = switch (b) {
        PadButton.up => TraversalDirection.up,
        PadButton.down => TraversalDirection.down,
        PadButton.left => TraversalDirection.left,
        _ => TraversalDirection.right,
      };
      if (f == null || f.context == null || !f.focusInDirection(dir)) {
        // (Nothing focused yet: the first thing.)
        if (f?.context case final c?) FocusScope.of(c).nextFocus();
      }
    case PadButton.south:
      if (f?.context case final c?) {
        Actions.maybeInvoke(c, const ActivateIntent());
      }
    case PadButton.east:
    case PadButton.start:
      Navigator.of(context).maybePop();
    default:
      break;
  }
}

/// A keyboard key as a little key cap.
class KeyGlyph extends StatelessWidget {
  const KeyGlyph(this.text, {super.key, this.size = 22});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minWidth: size * 1.1),
    padding: EdgeInsets.symmetric(
      horizontal: size * 0.25,
      vertical: size * 0.1,
    ),
    decoration: BoxDecoration(
      color: Cc.panelHi,
      border: Border.all(color: Cc.bevelHi),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // (Arrows are drawn: not every font has them.)
        for (final part in _parts(text))
          if (_arrows[part] case final icon?)
            Icon(icon, size: size * 0.68, color: Cc.text)
          else
            Text(part, style: Cc.label(size * 0.6, color: Cc.text)),
      ],
    ),
  );

  static const _arrows = {
    '↑': Icons.arrow_upward,
    '↓': Icons.arrow_downward,
    '←': Icons.arrow_back,
    '→': Icons.arrow_forward,
  };

  static List<String> _parts(String text) {
    final out = <String>[];
    final plain = StringBuffer();
    for (final ch in text.characters) {
      if (_arrows.containsKey(ch)) {
        if (plain.isNotEmpty) out.add(plain.toString());
        plain.clear();
        out.add(ch);
      } else {
        plain.write(ch);
      }
    }
    if (plain.isNotEmpty) out.add(plain.toString());
    return [
      for (final p in out)
        if (p.trim().isNotEmpty) p,
    ];
  }
}

/// A controller button drawn as it looks on the pad in use: the face
/// buttons as round, coloured ones (letters on an Xbox-style pad, the
/// four shapes on a PlayStation one), shoulders and triggers as tabs,
/// the d-pad as a cross with its direction lit, sticks as caps.
class PadGlyph extends StatelessWidget {
  const PadGlyph(this.button, this.kind, {super.key, this.size = 22});
  final PadButton button;
  final PadKind kind;
  final double size;

  static const _xbox = {
    PadButton.south: ('A', Color(0xFF7BE05A)),
    PadButton.east: ('B', Color(0xFFFF5A5A)),
    PadButton.west: ('X', Color(0xFF5AA8FF)),
    PadButton.north: ('Y', Color(0xFFFFD23A)),
  };
  static const _ps = {
    PadButton.south: Color(0xFF8FB8FF),
    PadButton.east: Color(0xFFFF7A7A),
    PadButton.west: Color(0xFFF0A0E0),
    PadButton.north: Color(0xFF6FE0B0),
  };

  @override
  Widget build(BuildContext context) {
    final ps = kind == PadKind.playstation;
    switch (button) {
      case PadButton.south:
      case PadButton.east:
      case PadButton.west:
      case PadButton.north:
        final color = ps ? _ps[button]! : _xbox[button]!.$2;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF14132E),
            border: Border.all(color: color, width: 1.5),
          ),
          alignment: Alignment.center,
          child: ps
              ? CustomPaint(
                  size: Size.square(size * 0.5),
                  painter: _ShapePainter(button, color),
                )
              : Text(
                  _xbox[button]!.$1,
                  style: TextStyle(
                    fontFamily: Cc.body,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.58,
                    height: 1,
                    color: color,
                  ),
                ),
        );
      case PadButton.up:
      case PadButton.down:
      case PadButton.left:
      case PadButton.right:
        return CustomPaint(
          size: Size.square(size),
          painter: _DpadPainter(button),
        );
      case PadButton.l3:
      case PadButton.r3:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Cc.panelHi,
            border: Border.all(color: Cc.text, width: 2.5),
          ),
          alignment: Alignment.center,
          child: Text(
            button == PadButton.l3 ? 'L' : 'R',
            style: TextStyle(
              fontFamily: Cc.body,
              fontWeight: FontWeight.w700,
              fontSize: size * 0.5,
              height: 1,
              color: Cc.text,
            ),
          ),
        );
      default:
        final trigger = button == PadButton.l2 || button == PadButton.r2;
        final shoulder = button == PadButton.l1 || button == PadButton.r1;
        return Container(
          height: size,
          constraints: BoxConstraints(minWidth: size * 1.3),
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: Cc.panelHi,
            border: Border.all(color: Cc.text, width: 1.5),
            borderRadius: trigger
                ? BorderRadius.vertical(
                    top: Radius.circular(size * 0.5),
                    bottom: const Radius.circular(3),
                  )
                : BorderRadius.circular(shoulder ? 5 : size * 0.5),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              padLabel(button, kind),
              style: TextStyle(
                fontFamily: Cc.body,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.5,
                height: 1,
                color: Cc.text,
              ),
            ),
          ),
        );
    }
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.button, this.color);
  final PadButton button;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final r = Offset.zero & s;
    switch (button) {
      case PadButton.south:
        canvas.drawLine(r.topLeft, r.bottomRight, p);
        canvas.drawLine(r.topRight, r.bottomLeft, p);
      case PadButton.east:
        canvas.drawCircle(r.center, s.width / 2, p);
      case PadButton.west:
        canvas.drawRect(r, p);
      default:
        canvas.drawPath(
          Path()
            ..moveTo(s.width / 2, 0)
            ..lineTo(s.width, s.height * 0.9)
            ..lineTo(0, s.height * 0.9)
            ..close(),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.button != button || old.color != color;
}

class _DpadPainter extends CustomPainter {
  _DpadPainter(this.button);
  final PadButton button;

  @override
  void paint(Canvas canvas, Size s) {
    final u = s.width / 3;
    final body = Paint()..color = Cc.panelHi;
    final edge = Paint()
      ..color = Cc.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final cross = Path()
      ..moveTo(u, 0)
      ..lineTo(2 * u, 0)
      ..lineTo(2 * u, u)
      ..lineTo(3 * u, u)
      ..lineTo(3 * u, 2 * u)
      ..lineTo(2 * u, 2 * u)
      ..lineTo(2 * u, 3 * u)
      ..lineTo(u, 3 * u)
      ..lineTo(u, 2 * u)
      ..lineTo(0, 2 * u)
      ..lineTo(0, u)
      ..lineTo(u, u)
      ..close();
    canvas.drawPath(cross, body);
    final (col, row) = switch (button) {
      PadButton.up => (1, 0),
      PadButton.down => (1, 2),
      PadButton.left => (0, 1),
      _ => (2, 1),
    };
    canvas.drawRect(
      Rect.fromLTWH(col * u, row * u, u, u).deflate(1),
      Paint()..color = Cc.amber,
    );
    canvas.drawPath(cross, edge);
  }

  @override
  bool shouldRepaint(_DpadPainter old) => old.button != button;
}
