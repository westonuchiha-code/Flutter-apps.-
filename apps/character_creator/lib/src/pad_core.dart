import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'sfx.dart';
import 'theme.dart';
import 'widgets.dart';

/// A screen on top (the on-screen keyboard) that takes controller
/// buttons first; true: it used the button.
bool Function(PadButton button)? padCapture;

/// What the creator is being driven with: it decides the hints shown
/// (a controller's own symbols, keys, or none while fingers are used).
enum InputMode { pad, keys, touch }

/// A preview camera the controller can steer: turned and tilted at a
/// rate (the right stick), zoomed at a rate (the triggers), nudged in
/// steps (camera mode's d-pad).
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
  /// Android gives them), left and right trigger.
  static PadAxes read(Object? arguments) {
    if (arguments is! List || arguments.length < 4) return PadAxes.zero;
    double n(int i) => (arguments[i] as num?)?.toDouble() ?? 0;
    return PadAxes(
      rx: PadAxes.stick(n(0), 1),
      ry: -PadAxes.stick(n(1), 1),
      lt: PadAxes.trigger(n(2), 1),
      rt: PadAxes.trigger(n(3), 1),
    );
  }
}

/// How both of the creator's screens (the character's and the ride's)
/// are driven: one controller layout, the input mode, the stick camera
/// and the button legend.
///
/// Controller: d-pad or left stick moves the cursor, south chooses, east
/// goes back; L1/R1 change category, Select the page; west shuffles;
/// the right stick turns and tilts the camera, L2/R2 zoom, R3 resets it,
/// L3 steps through the views; north is camera mode for pads without a
/// right stick (the d-pad turns the model until north or east); Start is
/// the menu.
mixin CreatorInput<T extends StatefulWidget> on State<T> {
  InputMode inputMode = defaultTargetPlatform == TargetPlatform.android
      ? InputMode.touch
      : InputMode.keys;

  /// The d-pad turns the camera instead of moving the cursor.
  bool camMode = false;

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
  FocusNode get rootFocus;
  FocusNode get panelFocus;
  ScrollController get panelScroll;

  /// False while another screen has the controller (the other mode).
  bool get inputActive => true;
  void stepCategory(int direction);
  void stepPage(int direction);
  void shuffleHere();

  /// Whether this page has a shuffle (the Moves pages do not).
  bool get canShuffle => true;
  void openMenu();
  void cycleView();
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

  /// Each frame: the right stick and triggers steer the camera.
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
    if (AndroidPadAxes.value.amount > a.amount) a = AndroidPadAxes.value;
    if ((a.rx != 0 || a.ry != 0) && inputMode != InputMode.pad) {
      setInputMode(InputMode.pad);
    }
    cam.spin = -a.rx * 2.8;
    cam.tilt = -a.ry * 1.5;
    // (A trigger that is only a button zooms at full speed.)
    final out = math.max(a.lt, _zoomHeld.contains(PadButton.l2) ? 1.0 : 0.0);
    final into = math.max(a.rt, _zoomHeld.contains(PadButton.r2) ? 1.0 : 0.0);
    cam.zoomRate = (into - out) * 1.5;
  }

  // ---- the controller

  /// A controller button (also what tests press).
  void handlePad(PadButton b) => onPad(b);

  void onPad(PadButton b) {
    setInputMode(InputMode.pad);
    if (padCapture?.call(b) ?? false) {
      inputSfx.play(Blip.move);
      return;
    }
    final cam = orbitCam;
    if (b == PadButton.l2 || b == PadButton.r2) {
      _zoomHeld.add(b);
      return;
    }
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
          cycleView();
          inputSfx.play(Blip.tab);
        case PadButton.north:
        case PadButton.east:
          setState(() => camMode = false);
          inputSfx.play(Blip.back);
        case PadButton.r3:
          cam.reset();
        case PadButton.start:
          openMenu();
        default:
          break;
      }
      return;
    }
    final focus = FocusManager.instance.primaryFocus;
    switch (b) {
      case PadButton.up:
      case PadButton.down:
      case PadButton.left:
      case PadButton.right:
        if (focus is AdjustNode &&
            (b == PadButton.left || b == PadButton.right)) {
          focus.onAdjust?.call(b == PadButton.left ? -1 : 1);
          inputSfx.play(Blip.move);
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
            focus == rootFocus) {
          focusPanel();
        } else {
          focus.focusInDirection(dir);
        }
        inputSfx.play(Blip.move);
      case PadButton.south:
        final c = focus?.context;
        if (c != null) {
          Actions.maybeInvoke(c, const ActivateIntent());
          inputSfx.play(Blip.select);
        }
      case PadButton.east:
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).maybePop();
        } else {
          dropPreview();
          if (panelScroll.hasClients) panelScroll.jumpTo(0);
          rootFocus.requestFocus();
        }
        inputSfx.play(Blip.back);
      case PadButton.l1:
        stepCategory(-1);
      case PadButton.r1:
        stepCategory(1);
      case PadButton.select:
        stepPage(1);
      case PadButton.west:
        shuffleHere();
      case PadButton.north:
        dropPreview();
        setState(() => camMode = true);
        inputSfx.play(Blip.tab);
      case PadButton.l3:
        cycleView();
      case PadButton.r3:
        cam.reset();
      case PadButton.start:
        openMenu();
      case PadButton.l2:
      case PadButton.r2:
        break;
    }
  }

  void onPadRelease(PadButton b) => _zoomHeld.remove(b);

  /// Puts the cursor on the first thing in the options panel.
  void focusPanel() {
    for (final n in panelFocus.descendants) {
      if (n.canRequestFocus && !n.skipTraversal && n.context != null) {
        n.requestFocus();
        return;
      }
    }
  }

  // ---- widgets

  /// Wraps the screen: hears the controller, and notices fingers and the
  /// mouse (which change the hints).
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
        child: child,
      ),
    ),
  );

  /// The symbol for [button] on the controller in use, or the [key] that
  /// does the same on a keyboard (nothing while fingers are used).
  Widget hint(PadButton button, String key) => switch (inputMode) {
    InputMode.pad => PadGlyph(button, padKind),
    InputMode.keys => KeyGlyph(key),
    InputMode.touch => const SizedBox.shrink(),
  };

  /// The button legend along the bottom (nothing while fingers are
  /// used). [big]: sized to be read from across a room.
  Widget legendBar({bool big = false}) {
    if (inputMode == InputMode.touch) return const SizedBox.shrink();
    final pad = inputMode == InputMode.pad;
    final kind = padKind;
    Widget item(List<PadButton> buttons, String keys, String what) => Padding(
      padding: EdgeInsets.only(right: big ? 26 : 18),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pad)
            for (final b in buttons)
              Padding(
                padding: const EdgeInsets.only(right: 3),
                child: PadGlyph(b, kind, size: big ? 28 : 22),
              )
          else
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: KeyGlyph(keys),
            ),
          const SizedBox(width: 3),
          Text(
            what,
            style: Cc.label(
              big ? (pad ? 18 : 14) : (pad ? 14 : 12),
              color: big && pad ? Cc.text : Cc.dim,
            ),
          ),
        ],
      ),
    );
    final items = camMode
        ? [
            item(const [PadButton.left, PadButton.right], '', 'Turn'),
            item(const [PadButton.up, PadButton.down], '', 'Tilt'),
            item(const [PadButton.l2, PadButton.r2], '', 'Zoom'),
            item(const [PadButton.south], '', 'Next view'),
            item(const [PadButton.r3], '', 'Reset'),
            item(const [PadButton.east], '', 'Done'),
          ]
        : [
            item(const [PadButton.south], 'Enter', 'Select'),
            item(const [PadButton.east], 'Esc', 'Back'),
            item(const [PadButton.l1, PadButton.r1], 'Q/E', 'Category'),
            item(const [PadButton.select], '[ ]', 'Page'),
            if (canShuffle) item(const [PadButton.west], 'R', 'Shuffle'),
            if (pad) ...[
              item(const [PadButton.north], '', 'Camera'),
              item(const [PadButton.l2, PadButton.r2], '', 'Zoom'),
              item(const [PadButton.start], '', 'Menu'),
            ] else ...[
              item(const [], 'Drag', 'Turn'),
              item(const [], 'Wheel', 'Zoom'),
              item(const [], 'V', 'View'),
              item(const [], 'P', 'PS1/Clean'),
              item(const [], 'Ctrl+S', 'Save'),
            ],
          ];
    return Container(
      height: big ? (pad ? 46 : 34) : (pad ? 34 : 30),
      color: camMode ? const Color(0xFF0B2A3A) : Cc.bevelLo,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (camMode)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Text(
                'CAMERA',
                style: Cc.head(big ? 20 : 15, color: Cc.cyan),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: items),
            ),
          ),
        ],
      ),
    );
  }
}

/// A keyboard key as a little key cap.
class KeyGlyph extends StatelessWidget {
  const KeyGlyph(this.text, {super.key});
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
          alignment: Alignment.center,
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
