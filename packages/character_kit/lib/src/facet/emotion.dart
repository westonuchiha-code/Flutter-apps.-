import 'dart:math' as math;

/// One eyebrow: [raise] lifts it (texels of the PS1 face page), [tilt]
/// turns it (above 0 the inner end comes down: a frown; below, it goes up:
/// worry), [arch] bows its middle up (below 0: flattens it).
class BrowState {
  const BrowState({this.raise = 0, this.tilt = 0, this.arch = 0});
  final double raise, tilt, arch;

  BrowState lerp(BrowState o, double t) => BrowState(
    raise: _mix(raise, o.raise, t),
    tilt: _mix(tilt, o.tilt, t),
    arch: _mix(arch, o.arch, t),
  );

  List<double> get _values => [raise, tilt, arch];
}

/// A gag drawing an eye can be swapped for (comedy and chibi faces), in
/// place of the style's own eye: [dot] a tiny dot, [plate] a flat-topped
/// white plate with a speck of pupil, [blank] a big white eye with no
/// pupil, [cross] a squeezed ">" / "<", [line] a flat shut line, [ring]
/// a blank eye in scribbled rings.
enum EyeSwap { none, dot, plate, blank, cross, line, ring }

/// One eye. [open]: 0 shut, 1 at rest, above 1 wide (to 1.25). [lidIn] and
/// [lidOut] lower the upper lid over the inner / outer end (0..1 of the
/// eye's height: a glare, a droop), [lower] raises the lower lid (a
/// squint). [pupil] scales the iris (small: fright). [smile] is the
/// style's own smiling eye, [happy] shuts it in a happy arch, [spiral]
/// turns it into a dizzy whirl, [sparkle] puts stars in it (each on from
/// 0.5), [gloss] gives it the big wet highlights of a cel close-up (on
/// from 0.5), [swap] draws a gag eye in its place.
class EyeState {
  const EyeState({
    this.open = 1,
    this.lidIn = 0,
    this.lidOut = 0,
    this.lower = 0,
    this.pupil = 1,
    this.smile = 0,
    this.happy = 0,
    this.spiral = 0,
    this.sparkle = 0,
    this.gloss = 0,
    this.swap = EyeSwap.none,
  });
  final double open, lidIn, lidOut, lower, pupil, smile, happy, spiral, sparkle;
  final double gloss;
  final EyeSwap swap;

  EyeState copyWith({
    double? open,
    double? lidIn,
    double? lidOut,
    double? lower,
    double? pupil,
    double? smile,
    double? happy,
    double? spiral,
    double? sparkle,
    double? gloss,
    EyeSwap? swap,
  }) => EyeState(
    open: open ?? this.open,
    lidIn: lidIn ?? this.lidIn,
    lidOut: lidOut ?? this.lidOut,
    lower: lower ?? this.lower,
    pupil: pupil ?? this.pupil,
    smile: smile ?? this.smile,
    happy: happy ?? this.happy,
    spiral: spiral ?? this.spiral,
    sparkle: sparkle ?? this.sparkle,
    gloss: gloss ?? this.gloss,
    swap: swap ?? this.swap,
  );

  EyeState lerp(EyeState o, double t) => EyeState(
    open: _mix(open, o.open, t),
    lidIn: _mix(lidIn, o.lidIn, t),
    lidOut: _mix(lidOut, o.lidOut, t),
    lower: _mix(lower, o.lower, t),
    pupil: _mix(pupil, o.pupil, t),
    smile: _mix(smile, o.smile, t),
    happy: _mix(happy, o.happy, t),
    spiral: _mix(spiral, o.spiral, t),
    sparkle: _mix(sparkle, o.sparkle, t),
    gloss: _mix(gloss, o.gloss, t),
    swap: t < 0.5 ? swap : o.swap,
  );

  List<double> get _values => [
    open,
    lidIn,
    lidOut,
    lower,
    pupil,
    smile,
    happy,
    spiral,
    sparkle,
  ];

  /// What was added after the first faces: left out of a face's key
  /// while all at rest, so the first faces keep their keys.
  List<double> get _more => [gloss, swap.index.toDouble()];
}

/// What the mouth is drawn as. [curve] is the one made from numbers
/// ([FaceState.mouthCurve], [FaceState.mouthOpen], ...): any smile, frown
/// or open mouth, and it blends smoothly. The others are fixed drawings:
/// [rest], [smile] and [talk] are each face style's own (the base faces),
/// the rest special shapes.
enum MouthShape {
  rest,
  smile,
  talk,
  curve,
  frown,
  smirk,
  pout,
  wavy,
  grit,
  round,
  wide,
  teeth,
  shut,
  laugh,
  wail,
  yuck,
  aside,

  /// Gag mouths: [shark] bared pointed teeth, [bigGrin] a huge grin of
  /// square teeth, [bleh] the tongue stuck out, [pressed] lips pressed
  /// into a long flat line, [box] a tall rectangle of shock, [tiny] a
  /// speck of an "o", [wobble] an open mouth with a trembling lip.
  shark,
  bigGrin,
  bleh,
  pressed,
  box,
  tiny,
  wobble,
}

double _mix(double a, double b, double t) => a + (b - a) * t;

/// A whole face, part by part: each brow, each eye, the gaze, the mouth
/// and what is drawn over the face. Every painted face is one of these;
/// the named ones ([Mood], [FacetFace]) are presets. Two states blend
/// ([lerp]), so a face can move from one to the other or show an emotion
/// at part strength.
///
/// Sides are the character's own: [browL] / [eyeL] are its left (the
/// right of the picture).
class FaceState {
  const FaceState({
    this.browL = const BrowState(),
    this.browR = const BrowState(),
    this.eyeL = const EyeState(),
    this.eyeR = const EyeState(),
    this.gazeX = 0,
    this.gazeY = 0,
    this.mouth = MouthShape.rest,
    this.mouthCurve = 0,
    this.mouthOpen = 0,
    this.mouthWidth = 1,
    this.mouthSkew = 0,
    this.teeth = 0,
    this.tongue = 0,
    this.blush = 0,
    this.tears = 0,
    this.sweat = 0,
    this.anger = 0,
    this.gloom = 0,
    this.shine = 0,
    this.shadow = 0,
    this.hatch = 0,
    this.bags = 0,
    this.grime = 0,
    this.chew = 0,
    this.shake = 0,
    this.cel = 0,
  });

  /// The same brows and eyes on both sides.
  const FaceState.both({
    BrowState brows = const BrowState(),
    EyeState eyes = const EyeState(),
    double gazeX = 0,
    double gazeY = 0,
    MouthShape mouth = MouthShape.rest,
    double mouthCurve = 0,
    double mouthOpen = 0,
    double mouthWidth = 1,
    double mouthSkew = 0,
    double teeth = 0,
    double tongue = 0,
    double blush = 0,
    double tears = 0,
    double sweat = 0,
    double anger = 0,
    double gloom = 0,
    double shine = 0,
    double shadow = 0,
    double hatch = 0,
    double bags = 0,
    double grime = 0,
    double chew = 0,
    double shake = 0,
    double cel = 0,
  }) : this(
         browL: brows,
         browR: brows,
         eyeL: eyes,
         eyeR: eyes,
         gazeX: gazeX,
         gazeY: gazeY,
         mouth: mouth,
         mouthCurve: mouthCurve,
         mouthOpen: mouthOpen,
         mouthWidth: mouthWidth,
         mouthSkew: mouthSkew,
         teeth: teeth,
         tongue: tongue,
         blush: blush,
         tears: tears,
         sweat: sweat,
         anger: anger,
         gloom: gloom,
         shine: shine,
         shadow: shadow,
         hatch: hatch,
         bags: bags,
         grime: grime,
         chew: chew,
         shake: shake,
         cel: cel,
       );

  static const neutral = FaceState();

  final BrowState browL, browR;
  final EyeState eyeL, eyeR;

  /// Where the eyes look, in texels of the PS1 face page: [gazeX] above 0
  /// toward the character's left, [gazeY] above 0 down.
  final double gazeX, gazeY;

  final MouthShape mouth;

  /// For [MouthShape.curve]: [mouthCurve] turns the corners up (1: a big
  /// smile) or down (-1: a deep frown); [mouthOpen] 0 is a line, 1 wide
  /// open; [mouthWidth] scales it; [mouthSkew] lifts the character's left
  /// corner and drops the right (a smirk; below 0 the other way);
  /// [teeth] shows the upper teeth (0..1), [tongue] the tongue.
  final double mouthCurve, mouthOpen, mouthWidth, mouthSkew, teeth, tongue;

  /// Over the face. [blush]: 0 the everyday touch, 1 rosy, 2 burning, 3
  /// burning right across the nose. [tears]: 1 a drop welling, 2 streams.
  /// [sweat]: 1 a bead, 2 two. [anger]: 1 a vein, 2 a big one. [gloom]:
  /// 1 cold lines on the brow, 2 more of them. [shine]: sparkles beside
  /// the face. [shadow] (0..1): shade over the eyes.
  final double blush, tears, sweat, anger, gloom, shine, shadow;

  /// More over the face (added later). [tears] 3: waterfalls. [hatch]:
  /// 1 strokes of hatching on the cheeks, 2 a zigzag of blush. [bags]:
  /// 1 tired lines under the eyes, 2 dark smudges. [grime]: 1 scuffs of
  /// dirt, 2 more of them. [chew]: a cheek stuffed full (above 0 the
  /// character's left, below 0 its right). [shake]: 1 trembling lines
  /// beside the face, 2 more. [cel]: a hard two-tone shadow, 1 falling
  /// across one side of the face, 2 over all of the upper face.
  final double hatch, bags, grime, chew, shake, cel;

  FaceState copyWith({
    BrowState? browL,
    BrowState? browR,
    EyeState? eyeL,
    EyeState? eyeR,
    double? gazeX,
    double? gazeY,
    MouthShape? mouth,
    double? mouthCurve,
    double? mouthOpen,
    double? mouthWidth,
    double? mouthSkew,
    double? teeth,
    double? tongue,
    double? blush,
    double? tears,
    double? sweat,
    double? anger,
    double? gloom,
    double? shine,
    double? shadow,
    double? hatch,
    double? bags,
    double? grime,
    double? chew,
    double? shake,
    double? cel,
  }) => FaceState(
    browL: browL ?? this.browL,
    browR: browR ?? this.browR,
    eyeL: eyeL ?? this.eyeL,
    eyeR: eyeR ?? this.eyeR,
    gazeX: gazeX ?? this.gazeX,
    gazeY: gazeY ?? this.gazeY,
    mouth: mouth ?? this.mouth,
    mouthCurve: mouthCurve ?? this.mouthCurve,
    mouthOpen: mouthOpen ?? this.mouthOpen,
    mouthWidth: mouthWidth ?? this.mouthWidth,
    mouthSkew: mouthSkew ?? this.mouthSkew,
    teeth: teeth ?? this.teeth,
    tongue: tongue ?? this.tongue,
    blush: blush ?? this.blush,
    tears: tears ?? this.tears,
    sweat: sweat ?? this.sweat,
    anger: anger ?? this.anger,
    gloom: gloom ?? this.gloom,
    shine: shine ?? this.shine,
    shadow: shadow ?? this.shadow,
    hatch: hatch ?? this.hatch,
    bags: bags ?? this.bags,
    grime: grime ?? this.grime,
    chew: chew ?? this.chew,
    shake: shake ?? this.shake,
    cel: cel ?? this.cel,
  );

  /// This face with another's mouth (lip sync over any emotion).
  FaceState withMouthOf(FaceState o) => copyWith(
    mouth: o.mouth,
    mouthCurve: o.mouthCurve,
    mouthOpen: o.mouthOpen,
    mouthWidth: o.mouthWidth,
    mouthSkew: o.mouthSkew,
    teeth: o.teeth,
    tongue: o.tongue,
  );

  /// The face [t] of the way from this one to [o] (0..1). Every number
  /// moves evenly; a different mouth drawing takes over half way.
  FaceState lerp(FaceState o, double t) {
    final k = t.clamp(0.0, 1.0).toDouble();
    if (k == 0) return this;
    if (k == 1) return o;
    return FaceState(
      browL: browL.lerp(o.browL, k),
      browR: browR.lerp(o.browR, k),
      eyeL: eyeL.lerp(o.eyeL, k),
      eyeR: eyeR.lerp(o.eyeR, k),
      gazeX: _mix(gazeX, o.gazeX, k),
      gazeY: _mix(gazeY, o.gazeY, k),
      mouth: k < 0.5 ? mouth : o.mouth,
      mouthCurve: _mix(mouthCurve, o.mouthCurve, k),
      mouthOpen: _mix(mouthOpen, o.mouthOpen, k),
      mouthWidth: _mix(mouthWidth, o.mouthWidth, k),
      mouthSkew: _mix(mouthSkew, o.mouthSkew, k),
      teeth: _mix(teeth, o.teeth, k),
      tongue: _mix(tongue, o.tongue, k),
      blush: _mix(blush, o.blush, k),
      tears: _mix(tears, o.tears, k),
      sweat: _mix(sweat, o.sweat, k),
      anger: _mix(anger, o.anger, k),
      gloom: _mix(gloom, o.gloom, k),
      shine: _mix(shine, o.shine, k),
      shadow: _mix(shadow, o.shadow, k),
      hatch: _mix(hatch, o.hatch, k),
      bags: _mix(bags, o.bags, k),
      grime: _mix(grime, o.grime, k),
      chew: _mix(chew, o.chew, k),
      shake: _mix(shake, o.shake, k),
      cel: _mix(cel, o.cel, k),
    );
  }

  /// [mood] at [intensity] (0: neutral .. 1: in full).
  factory FaceState.mood(Mood mood, [double intensity = 1]) =>
      neutral.lerp(mood.face, intensity);

  /// A place on the list of moods as one number (0 .. [Mood.values] - 1):
  /// whole numbers are the moods, between them the face blends from one
  /// to the next.
  factory FaceState.onWheel(double position) {
    final last = Mood.values.length - 1;
    final p = position.clamp(0, last).toDouble();
    final i = math.min(p.floor(), last - 1);
    return Mood.values[i].face.lerp(Mood.values[i + 1].face, p - i);
  }

  List<double> get _values => [
    ...browL._values,
    ...browR._values,
    ...eyeL._values,
    ...eyeR._values,
    gazeX,
    gazeY,
    mouthCurve,
    mouthOpen,
    mouthWidth,
    mouthSkew,
    teeth,
    tongue,
    blush,
    tears,
    sweat,
    anger,
    gloom,
    shine,
    shadow,
  ];

  /// What was added after the first faces (see [EyeState._more]).
  List<double> get _more => [
    ...eyeL._more,
    ...eyeR._more,
    hatch,
    bags,
    grime,
    chew,
    shake,
    cel,
  ];

  /// Steps per unit the numbers are rounded to before a face is painted
  /// (so nearby faces share one picture).
  static const steps = 8;

  /// What tells one painted face from another: the mouth drawing and
  /// every number rounded to 1/[steps]. Faces with the same key are the
  /// same picture.
  String get key {
    final b = StringBuffer(mouth.index);
    for (final v in _values) {
      b
        ..write(',')
        ..write((v * steps).round());
    }
    final more = _more;
    if (more.any((v) => v != 0)) {
      for (final v in more) {
        b
          ..write(';')
          ..write((v * steps).round());
      }
    }
    return b.toString();
  }

  /// This face with every number rounded as [key] rounds it (what is
  /// actually painted).
  FaceState get quantised {
    double q(double v) => (v * steps).round() / steps;
    BrowState b(BrowState x) =>
        BrowState(raise: q(x.raise), tilt: q(x.tilt), arch: q(x.arch));
    EyeState e(EyeState x) => EyeState(
      open: q(x.open),
      lidIn: q(x.lidIn),
      lidOut: q(x.lidOut),
      lower: q(x.lower),
      pupil: q(x.pupil),
      smile: q(x.smile),
      happy: q(x.happy),
      spiral: q(x.spiral),
      sparkle: q(x.sparkle),
      gloss: q(x.gloss),
      swap: x.swap,
    );
    return FaceState(
      browL: b(browL),
      browR: b(browR),
      eyeL: e(eyeL),
      eyeR: e(eyeR),
      gazeX: q(gazeX),
      gazeY: q(gazeY),
      mouth: mouth,
      mouthCurve: q(mouthCurve),
      mouthOpen: q(mouthOpen),
      mouthWidth: q(mouthWidth),
      mouthSkew: q(mouthSkew),
      teeth: q(teeth),
      tongue: q(tongue),
      blush: q(blush),
      tears: q(tears),
      sweat: q(sweat),
      anger: q(anger),
      gloom: q(gloom),
      shine: q(shine),
      shadow: q(shadow),
      hatch: q(hatch),
      bags: q(bags),
      grime: q(grime),
      chew: q(chew),
      shake: q(shake),
      cel: q(cel),
    );
  }

  /// How unlike two faces are (0: the same picture); for finding the
  /// nearest face already painted.
  double distanceTo(FaceState o) {
    final a = [..._values, ..._more], b = [...o._values, ...o._more];
    var d = mouth == o.mouth ? 0.0 : 2.0;
    for (var i = 0; i < a.length; i++) {
      d += (a[i] - b[i]).abs();
    }
    return d;
  }

  @override
  bool operator ==(Object other) => other is FaceState && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

const _curve = MouthShape.curve;

/// Named emotions, in an order that walks round the wheel of feelings
/// (joy to calm, wonder, doubt, weariness, shyness, sorrow, fear, pain,
/// disgust, anger, will, mischief): a slider over [Mood.values] passes
/// through neighbours that look alike. Each is a preset [FaceState]
/// ([face]); [FaceState.mood] gives it at part strength.
enum Mood {
  joy(
    FaceState.both(
      eyes: EyeState(smile: 1),
      brows: BrowState(raise: 0.8, arch: 0.4),
      mouth: _curve,
      mouthCurve: 0.9,
      mouthOpen: 0.45,
      teeth: 1,
      blush: 1,
    ),
  ),
  contentment(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 0.4, arch: 0.3),
      mouth: _curve,
      mouthCurve: 0.55,
      blush: 1,
    ),
  ),
  amusement(
    FaceState.both(
      eyes: EyeState(lower: 0.5, smile: 1),
      brows: BrowState(raise: 0.8),
      mouth: _curve,
      mouthCurve: 0.8,
      mouthOpen: 0.25,
      mouthSkew: 0.25,
      teeth: 1,
    ),
  ),
  laughter(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 1.4, arch: 0.5),
      mouth: _curve,
      mouthCurve: 1,
      mouthOpen: 0.9,
      mouthWidth: 1.15,
      teeth: 1,
      tongue: 1,
      blush: 1,
      tears: 1,
    ),
  ),
  love(
    FaceState.both(
      eyes: EyeState(lidIn: 0.12, lidOut: 0.12, pupil: 1.1, sparkle: 1),
      brows: BrowState(raise: 0.6, tilt: -0.4),
      mouth: _curve,
      mouthCurve: 0.6,
      mouthWidth: 0.8,
      blush: 2,
    ),
  ),
  adoration(
    FaceState.both(
      eyes: EyeState(open: 1.1, pupil: 1.12, sparkle: 1),
      brows: BrowState(raise: 1.6, tilt: -0.5, arch: 0.4),
      mouth: _curve,
      mouthCurve: 0.7,
      mouthOpen: 0.5,
      mouthWidth: 0.8,
      blush: 2,
      shine: 1,
    ),
  ),
  pride(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 1.2, tilt: 0.3),
      mouth: _curve,
      mouthCurve: 0.75,
      mouthWidth: 1.1,
      shine: 1,
    ),
  ),
  relief(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 0.6, tilt: -0.7),
      mouth: _curve,
      mouthCurve: 0.3,
      mouthOpen: 0.3,
      mouthWidth: 0.7,
      sweat: 1,
    ),
  ),
  excitement(
    FaceState.both(
      eyes: EyeState(open: 1.1, pupil: 1.08, sparkle: 1),
      brows: BrowState(raise: 1.8, arch: 0.5),
      mouth: _curve,
      mouthCurve: 1,
      mouthOpen: 0.8,
      teeth: 1,
      tongue: 1,
      blush: 1,
      shine: 1,
    ),
  ),
  hope(
    FaceState.both(
      eyes: EyeState(open: 1.06, sparkle: 1),
      brows: BrowState(raise: 1.2, tilt: -0.6),
      gazeY: -0.9,
      mouth: _curve,
      mouthCurve: 0.4,
      mouthOpen: 0.2,
      mouthWidth: 0.8,
    ),
  ),
  triumph(
    FaceState.both(
      eyes: EyeState(lidIn: 0.2, lower: 0.3),
      brows: BrowState(raise: -0.6, tilt: 0.8),
      mouth: _curve,
      mouthCurve: 1,
      mouthOpen: 0.7,
      mouthWidth: 1.2,
      teeth: 1,
      shine: 1,
    ),
  ),
  surprise(
    FaceState.both(
      eyes: EyeState(open: 1.14, pupil: 0.76),
      brows: BrowState(raise: 2.4, arch: 0.5),
      mouth: MouthShape.round,
    ),
  ),
  awe(
    FaceState.both(
      eyes: EyeState(open: 1.16, pupil: 1.05, sparkle: 1),
      brows: BrowState(raise: 2.2, tilt: -0.3, arch: 0.4),
      gazeY: -0.6,
      mouth: _curve,
      mouthOpen: 0.55,
      mouthWidth: 0.6,
    ),
  ),
  shock(
    FaceState.both(
      eyes: EyeState(open: 1.22, pupil: 0.45),
      brows: BrowState(raise: 2.8),
      mouth: _curve,
      mouthCurve: -0.2,
      mouthOpen: 1,
      mouthWidth: 0.9,
      teeth: 0.6,
      gloom: 1,
    ),
  ),
  disbelief(
    FaceState(
      browL: BrowState(raise: 2.2, arch: 0.4),
      browR: BrowState(raise: -0.6, tilt: 0.6),
      eyeL: EyeState(open: 1.1, pupil: 0.8),
      eyeR: EyeState(lidIn: 0.2, lidOut: 0.2, pupil: 0.8),
      mouth: _curve,
      mouthCurve: -0.3,
      mouthOpen: 0.3,
      mouthWidth: 0.7,
      mouthSkew: -0.4,
      sweat: 1,
    ),
  ),
  confusion(
    FaceState(
      browL: BrowState(raise: 1.8, tilt: -0.4),
      browR: BrowState(raise: -0.4, tilt: 0.5),
      eyeL: EyeState(open: 1.05),
      eyeR: EyeState(lidIn: 0.14, lower: 0.2),
      gazeX: -0.6,
      mouth: MouthShape.wavy,
      sweat: 1,
    ),
  ),
  curiosity(
    FaceState(
      browL: BrowState(raise: 1.8, arch: 0.4),
      browR: BrowState(raise: 0.4),
      eyeL: EyeState(open: 1.1, pupil: 1.06),
      eyeR: EyeState(open: 1.04, pupil: 1.06),
      gazeX: 0.8,
      mouth: _curve,
      mouthCurve: 0.25,
      mouthOpen: 0.25,
      mouthWidth: 0.6,
    ),
  ),
  thinking(
    FaceState(
      browL: BrowState(raise: 1.6),
      browR: BrowState(tilt: 0.3),
      eyeL: EyeState(),
      eyeR: EyeState(lidIn: 0.1),
      gazeX: 1.3,
      gazeY: -1.1,
      mouth: MouthShape.aside,
    ),
  ),
  boredom(
    FaceState.both(
      eyes: EyeState(lidIn: 0.42, lidOut: 0.42),
      brows: BrowState(raise: -0.6, arch: -0.5),
      gazeX: -1,
      mouth: _curve,
      mouthCurve: -0.25,
      mouthWidth: 0.8,
    ),
  ),
  sleepiness(
    FaceState.both(
      eyes: EyeState(lidIn: 0.52, lidOut: 0.56),
      brows: BrowState(tilt: -0.3),
      gazeY: 0.6,
      mouth: MouthShape.round,
    ),
  ),
  exhaustion(
    FaceState.both(
      eyes: EyeState(lidIn: 0.46, lidOut: 0.6, lower: 0.3, pupil: 0.9),
      brows: BrowState(raise: -0.4, tilt: -0.8),
      gazeY: 0.9,
      mouth: _curve,
      mouthCurve: -0.4,
      mouthOpen: 0.4,
      mouthWidth: 0.8,
      sweat: 2,
      shadow: 0.5,
    ),
  ),
  shyness(
    FaceState.both(
      eyes: EyeState(lidOut: 0.16),
      brows: BrowState(raise: 0.5, tilt: -0.6),
      gazeX: 1,
      gazeY: 0.8,
      mouth: _curve,
      mouthCurve: 0.3,
      mouthWidth: 0.55,
      blush: 2,
    ),
  ),
  embarrassment(
    FaceState.both(
      eyes: EyeState(open: 1.04, pupil: 0.86),
      brows: BrowState(raise: 0.6, tilt: -0.7),
      gazeX: 1,
      gazeY: 0.7,
      mouth: MouthShape.wavy,
      blush: 3,
      sweat: 1,
    ),
  ),
  guilt(
    FaceState.both(
      eyes: EyeState(lidOut: 0.24, pupil: 0.92),
      brows: BrowState(raise: 0.5, tilt: -0.9),
      gazeX: -1.1,
      gazeY: 1,
      mouth: _curve,
      mouthCurve: -0.45,
      mouthWidth: 0.7,
      sweat: 1,
    ),
  ),
  shame(
    FaceState.both(
      eyes: EyeState(lidIn: 0.34, lidOut: 0.44),
      brows: BrowState(tilt: -1),
      gazeY: 1.3,
      mouth: _curve,
      mouthCurve: -0.6,
      mouthWidth: 0.7,
      blush: 2,
      shadow: 0.6,
    ),
  ),
  nostalgia(
    FaceState.both(
      eyes: EyeState(lidIn: 0.2, lidOut: 0.26),
      brows: BrowState(raise: 0.4, tilt: -0.5),
      gazeX: -0.8,
      gazeY: -0.5,
      mouth: _curve,
      mouthCurve: 0.35,
      mouthWidth: 0.8,
    ),
  ),
  longing(
    FaceState.both(
      eyes: EyeState(lidOut: 0.2, sparkle: 1),
      brows: BrowState(raise: 0.8, tilt: -0.9),
      gazeX: 0.9,
      gazeY: -0.7,
      mouth: _curve,
      mouthCurve: -0.15,
      mouthOpen: 0.2,
      mouthWidth: 0.55,
    ),
  ),
  loneliness(
    FaceState.both(
      eyes: EyeState(lidOut: 0.3, pupil: 0.92),
      brows: BrowState(raise: 0.3, tilt: -0.8),
      gazeX: -0.9,
      gazeY: 1,
      mouth: _curve,
      mouthCurve: -0.4,
      mouthWidth: 0.7,
      shadow: 0.4,
    ),
  ),
  sadness(
    FaceState.both(
      eyes: EyeState(lidOut: 0.22),
      brows: BrowState(raise: 0.6, tilt: -1),
      gazeY: 0.8,
      mouth: _curve,
      mouthCurve: -0.7,
      mouthWidth: 0.9,
      tears: 1,
    ),
  ),
  grief(
    FaceState.both(
      eyes: EyeState(lidIn: 0.2, lidOut: 0.4, lower: 0.5),
      brows: BrowState(raise: 0.8, tilt: -1.2),
      gazeY: 1,
      mouth: _curve,
      mouthCurve: -1,
      mouthOpen: 0.4,
      teeth: 0.6,
      tears: 2,
      shadow: 0.4,
    ),
  ),
  crying(
    FaceState.both(
      eyes: EyeState(open: 0),
      brows: BrowState(raise: 0.4, tilt: -1.1),
      mouth: MouthShape.wail,
      blush: 1,
      tears: 2,
    ),
  ),
  worry(
    FaceState.both(
      brows: BrowState(raise: 0.9, tilt: -0.8),
      gazeX: -0.8,
      mouth: MouthShape.wavy,
      sweat: 1,
    ),
  ),
  anxiety(
    FaceState.both(
      eyes: EyeState(open: 1.08, pupil: 0.72),
      brows: BrowState(raise: 1.2, tilt: -1),
      gazeX: 0.9,
      mouth: MouthShape.grit,
      sweat: 2,
    ),
  ),
  nervousLaugh(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 0.9, tilt: -0.9),
      mouth: _curve,
      mouthCurve: 0.5,
      mouthOpen: 0.5,
      mouthSkew: 0.3,
      teeth: 1,
      blush: 1,
      sweat: 2,
    ),
  ),
  fear(
    FaceState.both(
      eyes: EyeState(open: 1.16, pupil: 0.52),
      brows: BrowState(raise: 1.8, tilt: -0.9),
      mouth: MouthShape.wail,
      sweat: 1,
      gloom: 1,
    ),
  ),
  terror(
    FaceState.both(
      eyes: EyeState(open: 1.25, pupil: 0.34),
      brows: BrowState(raise: 2.4, tilt: -1.2),
      mouth: _curve,
      mouthCurve: -0.5,
      mouthOpen: 1,
      mouthWidth: 1.15,
      teeth: 1,
      tongue: 1,
      tears: 1,
      sweat: 2,
      gloom: 2,
    ),
  ),
  pain(
    FaceState(
      browL: BrowState(raise: -0.8, tilt: 0.9),
      browR: BrowState(raise: -1.2, tilt: 1.1),
      eyeL: EyeState(lidIn: 0.3, lower: 0.9),
      eyeR: EyeState(open: 0),
      mouth: MouthShape.grit,
      tears: 1,
      sweat: 1,
    ),
  ),
  dizzy(
    FaceState.both(
      eyes: EyeState(spiral: 1),
      brows: BrowState(raise: 0.6, tilt: -0.6),
      mouth: MouthShape.wavy,
      sweat: 1,
    ),
  ),
  disgust(
    FaceState(
      browL: BrowState(raise: -1.2, tilt: 0.5),
      browR: BrowState(tilt: 0.5),
      eyeL: EyeState(lidIn: 0.3, lidOut: 0.3, lower: 0.4),
      eyeR: EyeState(lidIn: 0.3, lidOut: 0.3, lower: 0.4),
      mouth: MouthShape.yuck,
      gloom: 1,
    ),
  ),
  contempt(
    FaceState(
      browL: BrowState(raise: 1.2, tilt: 0.3),
      browR: BrowState(raise: -0.8, tilt: 0.6),
      eyeL: EyeState(lidIn: 0.3, lidOut: 0.3),
      eyeR: EyeState(lidIn: 0.36, lidOut: 0.3),
      gazeX: -1.1,
      mouth: _curve,
      mouthCurve: -0.3,
      mouthSkew: 0.7,
      mouthWidth: 0.9,
    ),
  ),
  annoyance(
    FaceState.both(
      eyes: EyeState(lidIn: 0.24, lidOut: 0.1),
      brows: BrowState(raise: -0.8, tilt: 0.6),
      gazeX: -0.8,
      mouth: _curve,
      mouthCurve: -0.4,
      mouthWidth: 0.8,
      mouthSkew: -0.3,
    ),
  ),
  frustration(
    FaceState.both(
      eyes: EyeState(lidIn: 0.3, lower: 0.5),
      brows: BrowState(raise: -1.2, tilt: 0.9),
      mouth: MouthShape.grit,
      sweat: 1,
      anger: 1,
    ),
  ),
  anger(
    FaceState.both(
      eyes: EyeState(lidIn: 0.36, lidOut: 0.04),
      brows: BrowState(raise: -1.6, tilt: 1.1),
      mouth: _curve,
      mouthCurve: -0.8,
      mouthOpen: 0.3,
      teeth: 1,
      anger: 1,
    ),
  ),
  rage(
    FaceState.both(
      eyes: EyeState(open: 1.08, lidIn: 0.44, pupil: 0.6),
      brows: BrowState(raise: -2, tilt: 1.5),
      mouth: _curve,
      mouthCurve: -1,
      mouthOpen: 0.9,
      mouthWidth: 1.2,
      teeth: 1,
      tongue: 0.6,
      blush: 1,
      anger: 2,
      shadow: 0.7,
    ),
  ),
  determination(
    FaceState.both(
      eyes: EyeState(lidIn: 0.24),
      brows: BrowState(raise: -1, tilt: 0.8),
      mouth: MouthShape.shut,
    ),
  ),
  smug(
    FaceState.both(
      eyes: EyeState(lidIn: 0.3, lidOut: 0.3, lower: 0.3),
      brows: BrowState(raise: 0.8, tilt: 0.4),
      gazeX: -0.9,
      mouth: _curve,
      mouthCurve: 0.6,
      mouthSkew: 0.6,
      mouthWidth: 1.1,
    ),
  ),
  mischief(
    FaceState(
      browL: BrowState(raise: 1.4, tilt: 0.5),
      browR: BrowState(raise: -0.8, tilt: 0.8),
      eyeL: EyeState(lidIn: 0.2, lower: 0.3),
      eyeR: EyeState(lidIn: 0.26, lower: 0.3),
      gazeX: 1,
      mouth: _curve,
      mouthCurve: 0.9,
      mouthOpen: 0.3,
      mouthSkew: 0.4,
      mouthWidth: 1.15,
      teeth: 1,
    ),
  ),
  flirtyWink(
    FaceState(
      browL: BrowState(raise: -0.4),
      browR: BrowState(raise: 1.2, arch: 0.4),
      eyeL: EyeState(open: 0),
      eyeR: EyeState(lidIn: 0.14, lidOut: 0.14, sparkle: 1),
      mouth: _curve,
      mouthCurve: 0.7,
      mouthSkew: 0.4,
      blush: 1,
      shine: 1,
    ),
  ),
  pout(
    FaceState.both(
      eyes: EyeState(lidIn: 0.18),
      brows: BrowState(raise: -0.6, tilt: 0.6),
      gazeX: 1,
      mouth: MouthShape.pout,
      blush: 1,
    ),
  ),
  sulk(
    FaceState.both(
      eyes: EyeState(lidIn: 0.3, lidOut: 0.36),
      brows: BrowState(raise: -0.9, tilt: 0.3, arch: -0.4),
      gazeX: -1.2,
      gazeY: 0.8,
      mouth: MouthShape.pout,
      shadow: 0.4,
    ),
  ),
  // Gag faces (comedy and chibi drawings).
  deadpan(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.dot),
      brows: BrowState(raise: -0.4, arch: -0.6),
      mouth: MouthShape.pressed,
    ),
  ),
  unimpressed(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.plate),
      brows: BrowState(raise: -0.8, arch: -0.6),
      mouth: _curve,
      mouthCurve: -0.3,
      mouthWidth: 0.7,
      sweat: 1,
    ),
  ),
  wonder(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.blank),
      brows: BrowState(raise: 1.8, arch: 0.5),
      mouth: MouthShape.tiny,
    ),
  ),
  aghast(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.blank),
      brows: BrowState(raise: 2.6, tilt: -0.5),
      mouth: MouthShape.box,
      gloom: 2,
    ),
  ),
  stunned(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.ring),
      brows: BrowState(raise: 2.2),
      mouth: MouthShape.box,
      sweat: 1,
    ),
  ),
  cheer(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.cross),
      brows: BrowState(raise: 1.4, arch: 0.4),
      mouth: MouthShape.bigGrin,
      blush: 1,
    ),
  ),
  strain(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.cross),
      brows: BrowState(raise: -1.2, tilt: 0.9),
      mouth: MouthShape.wobble,
      blush: 2,
      sweat: 2,
    ),
  ),
  serene(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.line),
      brows: BrowState(raise: 0.5, arch: 0.3),
      mouth: _curve,
      mouthCurve: 0.4,
      mouthWidth: 0.7,
    ),
  ),
  manicGrin(
    FaceState.both(
      eyes: EyeState(open: 1.2, pupil: 0.5),
      brows: BrowState(raise: 1.6, tilt: 0.6),
      mouth: MouthShape.bigGrin,
      shadow: 0.5,
    ),
  ),
  sharkRage(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.blank),
      brows: BrowState(raise: -2, tilt: 1.6),
      mouth: MouthShape.shark,
      anger: 2,
      shadow: 0.6,
    ),
  ),
  tease(
    FaceState(
      browL: BrowState(raise: -0.4),
      browR: BrowState(raise: 1.2, arch: 0.4),
      eyeL: EyeState(open: 0),
      eyeR: EyeState(lidIn: 0.1, lower: 0.2),
      mouth: MouthShape.bleh,
      blush: 1,
    ),
  ),
  resolve(
    FaceState.both(
      eyes: EyeState(lidIn: 0.2, lower: 0.35, gloss: 1),
      brows: BrowState(raise: -1.2, tilt: 0.9),
      mouth: MouthShape.shut,
    ),
  ),
  // Faces with marks over them (hatching, cel shadows, grime, tears).
  spirited(
    FaceState.both(
      eyes: EyeState(lidIn: 0.14, lower: 0.4, gloss: 1),
      brows: BrowState(raise: -0.9, tilt: 0.8),
      mouth: _curve,
      mouthCurve: 0.6,
      mouthOpen: 0.3,
      mouthSkew: 0.3,
      teeth: 1,
      hatch: 1,
    ),
  ),
  smugGlow(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 0.9, tilt: 0.3),
      mouth: _curve,
      mouthCurve: 0.7,
      mouthWidth: 1.1,
      hatch: 2,
    ),
  ),
  suspicious(
    FaceState.both(
      eyes: EyeState(lidIn: 0.34, lidOut: 0.3, lower: 0.3),
      brows: BrowState(raise: -0.7, tilt: 0.4),
      gazeX: 1.3,
      mouth: MouthShape.aside,
      hatch: 1,
    ),
  ),
  sly(
    FaceState.both(
      eyes: EyeState(lidIn: 0.38, lidOut: 0.34),
      brows: BrowState(raise: 0.3, tilt: 0.5),
      gazeX: -0.8,
      mouth: _curve,
      mouthCurve: 0.5,
      mouthSkew: 0.7,
      mouthWidth: 1.1,
      cel: 1,
    ),
  ),
  menace(
    FaceState.both(
      eyes: EyeState(lidIn: 0.4, lower: 0.3, pupil: 0.7),
      brows: BrowState(raise: -1.8, tilt: 1.3),
      mouth: MouthShape.grit,
      cel: 2,
    ),
  ),
  glower(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.blank, lidIn: 0.3),
      brows: BrowState(raise: -1.6, tilt: 1.2),
      mouth: _curve,
      mouthCurve: -0.5,
      mouthWidth: 0.8,
      cel: 2,
      gloom: 1,
    ),
  ),
  haggard(
    FaceState.both(
      eyes: EyeState(lidIn: 0.36, lidOut: 0.46, pupil: 0.88),
      brows: BrowState(raise: -0.2, tilt: -0.6),
      gazeY: 0.5,
      mouth: _curve,
      mouthCurve: -0.3,
      mouthWidth: 0.7,
      bags: 2,
    ),
  ),
  grubby(
    FaceState.both(
      eyes: EyeState(lidIn: 0.42, lidOut: 0.42),
      brows: BrowState(raise: -0.5, arch: -0.5),
      mouth: MouthShape.pressed,
      grime: 2,
      bags: 1,
    ),
  ),
  munching(
    FaceState.both(
      eyes: EyeState(happy: 1),
      brows: BrowState(raise: 0.8, arch: 0.4),
      mouth: _curve,
      mouthCurve: 0.5,
      mouthWidth: 0.6,
      blush: 1,
      chew: 1,
    ),
  ),
  joyTears(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.line),
      brows: BrowState(raise: 1, tilt: -0.6),
      mouth: _curve,
      mouthCurve: 1,
      mouthOpen: 0.8,
      teeth: 1,
      tongue: 1,
      blush: 1,
      tears: 3,
    ),
  ),
  bawling(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.cross),
      brows: BrowState(raise: 0.6, tilt: -1.2),
      mouth: MouthShape.wail,
      blush: 1,
      tears: 3,
      shake: 1,
    ),
  ),
  jitters(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.blank),
      brows: BrowState(raise: 2, tilt: -0.9),
      mouth: MouthShape.wobble,
      sweat: 2,
      shake: 2,
      gloom: 1,
    ),
  ),
  startled(
    FaceState.both(
      eyes: EyeState(open: 1.2, pupil: 0.5),
      brows: BrowState(raise: 2.2, arch: 0.3),
      mouth: MouthShape.tiny,
      sweat: 1,
      shake: 1,
    ),
  ),
  blankStare(
    FaceState.both(
      eyes: EyeState(open: 1.16, pupil: 0.7),
      brows: BrowState(raise: 0.6, arch: -0.4),
      mouth: MouthShape.pressed,
    ),
  ),
  nervousSmile(
    FaceState.both(
      eyes: EyeState(swap: EyeSwap.blank),
      brows: BrowState(raise: 1.2, tilt: -0.8),
      mouth: _curve,
      mouthCurve: 0.5,
      mouthWidth: 1.1,
      mouthSkew: 0.2,
      sweat: 1,
      bags: 1,
    ),
  );

  const Mood(this.face);

  /// The face in full.
  final FaceState face;

  /// The mood called [name] (as [Enum.name]), or null.
  static Mood? named(String name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}
