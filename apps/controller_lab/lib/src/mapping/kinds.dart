import '../model/controls.dart';
import '../model/guess.dart';

/// What a wizard step wants: a button (or anything that can act as one),
/// a trigger, or one axis of a stick.
enum StepKind {
  /// Any button, hat direction or half of an axis.
  button,

  /// An analog axis (full range or half) or a digital button.
  trigger,

  /// The X axis of a stick: "push it right".
  stickX,

  /// The Y axis of a stick: "push it up".
  stickY,
}

/// One "press <button>" of the wizard: the console's own name for it and
/// the SDL gamepad field it becomes in the mapping string.
class MapStep {
  const MapStep(
    this.name,
    this.field, {
    this.kind = StepKind.button,
    this.hint = '',
  });

  /// What is printed on the console's pad ("C ↑", "Z", "✕").
  final String name;

  /// The SDL mapping field ("a", "dpup", "lefttrigger", "leftx"), or a
  /// half of a stick ("-righty": a button that pushes the right stick up).
  final String field;
  final StepKind kind;

  /// Where it is, when the name alone may not say.
  final String hint;

  /// What the wizard asks.
  String get prompt => switch (kind) {
    StepKind.stickX => 'Push the $name right',
    StepKind.stickY => 'Push the $name up',
    StepKind.trigger => 'Pull $name all the way',
    StepKind.button => 'Press $name',
  };

  /// The SDL control this step lights on a drawing.
  GButton? get button => sdlButtonFields[field];
  GAxis? get axis => sdlAxisFields[field.replaceAll(RegExp('^[+-]'), '')];
}

/// SDL gamepad mapping fields for buttons (SDL's names; a/b/x/y are by
/// position: south, east, west, north).
const sdlButtonFields = <String, GButton>{
  'a': GButton.south,
  'b': GButton.east,
  'x': GButton.west,
  'y': GButton.north,
  'back': GButton.back,
  'guide': GButton.guide,
  'start': GButton.start,
  'leftstick': GButton.leftStick,
  'rightstick': GButton.rightStick,
  'leftshoulder': GButton.leftShoulder,
  'rightshoulder': GButton.rightShoulder,
  'dpup': GButton.dpadUp,
  'dpdown': GButton.dpadDown,
  'dpleft': GButton.dpadLeft,
  'dpright': GButton.dpadRight,
  'misc1': GButton.misc1,
  'paddle1': GButton.rightPaddle1,
  'paddle2': GButton.leftPaddle1,
  'paddle3': GButton.rightPaddle2,
  'paddle4': GButton.leftPaddle2,
  'touchpad': GButton.touchpad,
};

const sdlAxisFields = <String, GAxis>{
  'leftx': GAxis.leftX,
  'lefty': GAxis.leftY,
  'rightx': GAxis.rightX,
  'righty': GAxis.rightY,
  'lefttrigger': GAxis.leftTrigger,
  'righttrigger': GAxis.rightTrigger,
};

const _dpad = [
  MapStep('D-pad ↑', 'dpup'),
  MapStep('D-pad ↓', 'dpdown'),
  MapStep('D-pad ←', 'dpleft'),
  MapStep('D-pad →', 'dpright'),
];

List<MapStep> _stick(String name, String side, {String? click}) => [
  MapStep(name, '${side}x', kind: StepKind.stickX),
  MapStep(name, '${side}y', kind: StepKind.stickY),
  if (click != null) MapStep(click, '${side}stick', hint: 'press the stick in'),
];

/// The kinds of controller the wizard knows, each with its console's
/// button names and the written table of which SDL field each becomes
/// (the README has the same tables). Modern pads are by position; retro
/// pads follow the convention their USB versions (8BitDo, Retro-bit,
/// Mayflash) and RetroArch's cores use, so they behave like those.
enum PadKind {
  modern('Modern pad (any brand)', 'By position: bottom, right, left, top'),
  nintendo(
    'Wii U Pro / Switch Pro',
    "Nintendo's names: A right, B bottom, X top, Y left",
  ),
  playstation('PlayStation (PS1–PS5)', '✕ ○ □ △, L1/R1, L2/R2, L3/R3'),
  n64('Nintendo 64', 'A, B, C buttons, Z, L, R, control stick'),
  gamecube('GameCube', 'A, B, X, Y, Z, L, R, control stick, C stick'),
  snes('Super Nintendo', 'B, A, Y, X, L, R, Select, Start'),
  genesis6('Genesis / Mega Drive 6-button', 'A B C, X Y Z, Start, Mode'),
  saturn('Saturn', 'A B C, X Y Z, L, R, Start (3D pad: its stick)');

  const PadKind(this.title, this.subtitle);
  final String title, subtitle;

  List<MapStep> get steps => switch (this) {
    modern => [
      const MapStep('the bottom face button', 'a', hint: 'A / ✕'),
      const MapStep('the right face button', 'b', hint: 'B / ○'),
      const MapStep('the left face button', 'x', hint: 'X / □'),
      const MapStep('the top face button', 'y', hint: 'Y / △'),
      ..._dpad,
      const MapStep('the left shoulder', 'leftshoulder', hint: 'LB / L1 / L'),
      const MapStep('the right shoulder', 'rightshoulder', hint: 'RB / R1 / R'),
      const MapStep(
        'the left trigger',
        'lefttrigger',
        kind: StepKind.trigger,
        hint: 'LT / L2 / ZL',
      ),
      const MapStep(
        'the right trigger',
        'righttrigger',
        kind: StepKind.trigger,
        hint: 'RT / R2 / ZR',
      ),
      const MapStep('Back / Select', 'back', hint: 'View / Share / −'),
      const MapStep('Start', 'start', hint: 'Menu / Options / +'),
      const MapStep('the Guide button', 'guide', hint: 'Xbox / PS / HOME'),
      ..._stick('left stick', 'left', click: 'the left stick'),
      ..._stick('right stick', 'right', click: 'the right stick'),
    ],
    nintendo => [
      const MapStep('A', 'b', hint: 'right face button'),
      const MapStep('B', 'a', hint: 'bottom face button'),
      const MapStep('X', 'y', hint: 'top face button'),
      const MapStep('Y', 'x', hint: 'left face button'),
      ..._dpad,
      const MapStep('L', 'leftshoulder'),
      const MapStep('R', 'rightshoulder'),
      const MapStep('ZL', 'lefttrigger', kind: StepKind.trigger),
      const MapStep('ZR', 'righttrigger', kind: StepKind.trigger),
      const MapStep('−', 'back', hint: 'minus / SELECT'),
      const MapStep('+', 'start', hint: 'plus / START'),
      const MapStep('HOME', 'guide'),
      ..._stick('left stick', 'left', click: 'the left stick'),
      ..._stick('right stick', 'right', click: 'the right stick'),
      const MapStep('Capture', 'misc1', hint: 'Switch Pro only: Skip'),
    ],
    playstation => [
      const MapStep('✕', 'a', hint: 'cross'),
      const MapStep('○', 'b', hint: 'circle'),
      const MapStep('□', 'x', hint: 'square'),
      const MapStep('△', 'y', hint: 'triangle'),
      ..._dpad,
      const MapStep('L1', 'leftshoulder'),
      const MapStep('R1', 'rightshoulder'),
      const MapStep('L2', 'lefttrigger', kind: StepKind.trigger),
      const MapStep('R2', 'righttrigger', kind: StepKind.trigger),
      const MapStep('Select', 'back', hint: 'Share / Create'),
      const MapStep('Start', 'start', hint: 'Options'),
      const MapStep('PS', 'guide', hint: 'Analog button on a PS1 pad'),
      ..._stick('left stick', 'left', click: 'L3'),
      ..._stick('right stick', 'right', click: 'R3'),
    ],
    n64 => [
      const MapStep('A', 'a', hint: 'the big blue button'),
      const MapStep('B', 'x', hint: 'the green button'),
      const MapStep('C ↑', '-righty', hint: 'yellow, top'),
      const MapStep('C ↓', '+righty', hint: 'yellow, bottom'),
      const MapStep('C ←', '-rightx', hint: 'yellow, left'),
      const MapStep('C →', '+rightx', hint: 'yellow, right'),
      ..._dpad,
      const MapStep('Z', 'lefttrigger', kind: StepKind.trigger, hint: 'under'),
      const MapStep('L', 'leftshoulder'),
      const MapStep('R', 'rightshoulder'),
      const MapStep('Start', 'start'),
      ..._stick('control stick', 'left'),
    ],
    gamecube => [
      const MapStep('A', 'a', hint: 'the big green button'),
      const MapStep('B', 'x', hint: 'red, left of A'),
      const MapStep('X', 'b', hint: 'right of A'),
      const MapStep('Y', 'y', hint: 'above A'),
      ..._dpad,
      const MapStep('Z', 'rightshoulder', hint: 'above R'),
      const MapStep('L', 'lefttrigger', kind: StepKind.trigger),
      const MapStep('R', 'righttrigger', kind: StepKind.trigger),
      const MapStep('Start', 'start', hint: 'START/PAUSE'),
      ..._stick('control stick', 'left'),
      ..._stick('C stick', 'right'),
    ],
    snes => [
      const MapStep('B', 'a', hint: 'bottom'),
      const MapStep('A', 'b', hint: 'right'),
      const MapStep('Y', 'x', hint: 'left'),
      const MapStep('X', 'y', hint: 'top'),
      ..._dpad,
      const MapStep('L', 'leftshoulder'),
      const MapStep('R', 'rightshoulder'),
      const MapStep('Select', 'back'),
      const MapStep('Start', 'start'),
    ],
    genesis6 => [
      const MapStep('A', 'a', hint: 'bottom row, left'),
      const MapStep('B', 'b', hint: 'bottom row, middle'),
      const MapStep('C', 'rightshoulder', hint: 'bottom row, right'),
      const MapStep('X', 'x', hint: 'top row, left'),
      const MapStep('Y', 'y', hint: 'top row, middle'),
      const MapStep('Z', 'leftshoulder', hint: 'top row, right'),
      ..._dpad,
      const MapStep('Start', 'start'),
      const MapStep('Mode', 'back', hint: 'on the right shoulder'),
    ],
    saturn => [
      const MapStep('A', 'a', hint: 'bottom row, left'),
      const MapStep('B', 'b', hint: 'bottom row, middle'),
      const MapStep('C', 'rightshoulder', hint: 'bottom row, right'),
      const MapStep('X', 'x', hint: 'top row, left'),
      const MapStep('Y', 'y', hint: 'top row, middle'),
      const MapStep('Z', 'leftshoulder', hint: 'top row, right'),
      ..._dpad,
      const MapStep('L', 'lefttrigger', kind: StepKind.trigger),
      const MapStep('R', 'righttrigger', kind: StepKind.trigger),
      const MapStep('Start', 'start'),
      ..._stick('analog stick', 'left'),
    ],
  };

  static PadKind? byName(String n) {
    for (final k in values) {
      if (k.name == n) return k;
    }
    return null;
  }

  /// A good first guess for [info].
  static PadKind guess(ControllerInfo info) {
    final n = info.name.toLowerCase();
    if (isWiiUPro(info)) return nintendo;
    if (n.contains('n64')) return n64;
    if (n.contains('saturn')) return saturn;
    if (n.contains('genesis') ||
        n.contains('mega drive') ||
        n.contains('megadrive')) {
      return genesis6;
    }
    if (n.contains('snes') || n.contains('super famicom')) return snes;
    if (n.contains('gamecube')) return gamecube;
    return switch (info.gamepadType) {
      GamepadType.switchPro || GamepadType.joyConPair => nintendo,
      GamepadType.ps3 || GamepadType.ps4 || GamepadType.ps5 => playstation,
      GamepadType.gameCube => gamecube,
      _ => modern,
    };
  }
}
