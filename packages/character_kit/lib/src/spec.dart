/// What a character is made of: body plan, proportions, colours, hair,
/// clothes and things worn. Plain data, saved as JSON (kind `character`).
library;

/// The overall body: people, or the creature plans that still share the
/// human skeleton (so every move plays on them).
enum BodyPlan {
  human('Person'),
  mascot('Mascot'),
  robot('Robot'),
  fox('Fox'),
  cat('Cat'),
  bear('Bear'),
  dog('Dog');

  const BodyPlan(this.label);
  final String label;

  bool get animal => this == fox || this == cat || this == bear || this == dog;
}

enum HairStyle {
  none('Bald'),
  spiky('Spiky hero'),
  fade('Short fade'),
  afro('Afro'),
  locs('Braids / locs'),
  ponytail('Ponytail'),
  long('Long'),
  buns('Buns'),
  mohawk('Mohawk'),
  swept('Swept back');

  const HairStyle(this.label);
  final String label;
}

enum Top {
  none('Nothing'),
  tee('T-shirt'),
  tank('Tank top'),
  hoodie('Hoodie'),
  bomber('Bomber jacket'),
  leather('Leather jacket'),
  tracksuit('Tracksuit top'),
  armour('Armour'),
  jersey('Jersey'),
  crop('Crop top');

  const Top(this.label);
  final String label;

  /// Open jackets show [CharacterSpec.inner] down the front.
  bool get open => this == bomber || this == leather;
  bool get longSleeves =>
      this == hoodie ||
      this == bomber ||
      this == leather ||
      this == tracksuit ||
      this == armour;
}

enum Bottom {
  jeans('Jeans'),
  baggy('Baggy jeans'),
  cargo('Cargo pants'),
  track('Track pants'),
  skirt('Skirt'),
  shorts('Shorts'),
  armour('Armoured legs'),
  fur('Nothing (fur)');

  const Bottom(this.label);
  final String label;
}

enum Shoes {
  sneakers('Sneakers'),
  highTops('High-tops'),
  boots('Boots'),
  big('Big cartoon shoes'),
  paws('Bare paws');

  const Shoes(this.label);
  final String label;
}

enum Accessory {
  chain('Gold chain'),
  shades('Shades'),
  headphones('Headphones'),
  capBack('Cap (backwards)'),
  bucketHat('Bucket hat'),
  mask('Mask'),
  scarf('Scarf'),
  backpack('Backpack'),
  pauldrons('Shoulder armour'),
  gloves('Gloves'),
  fingerless('Fingerless gloves'),
  wristbands('Wristbands'),
  headband('Headband'),
  visor('Visor shades'),
  headphonesNeck('Headphones round the neck');

  const Accessory(this.label);
  final String label;

  /// Worn on the head (a hat and a cap don't go together).
  bool get hat => this == capBack || this == bucketHat;
}

/// Things held in a hand (the hand closes round them; they follow it
/// through every move).
enum HeldProp {
  none('Empty hand'),
  mic('Microphone'),
  micCable('Microphone with a cable'),
  record('Vinyl record'),
  boombox('Boombox'),
  sprayCan('Spray can');

  const HeldProp(this.label);
  final String label;
}

/// Hair on the face.
enum FacialHair {
  none('Clean shaven'),
  stubble('Stubble'),
  goatee('Goatee'),
  chinstrap('Chinstrap beard'),
  moustache('Moustache');

  const FacialHair(this.label);
  final String label;
}

/// Prints and patterns painted on the top.
enum Print {
  plain('Plain'),
  logo('Logo'),
  stripes('Stripes'),
  number('Number'),
  bolt('Lightning bolt'),
  star('Star'),
  grid('Grid');

  const Print(this.label);
  final String label;
}

/// Faces painted on the head texture.
enum Expression {
  neutral('Neutral'),
  smile('Smile'),
  shout('Shout'),
  blink('Blink'),
  cool('Cool');

  const Expression(this.label);
  final String label;
}

/// Skin tones from light to deep (pick one or use any ARGB).
const skinTones = [
  0xFFF6D7BF,
  0xFFEBBE98,
  0xFFD9A077,
  0xFFC08458,
  0xFF9C6540,
  0xFF7A4A2E,
  0xFF573421,
  0xFF3E2418,
];

/// Body proportions, all 0..1 except [height] (metres) and [limbs].
class BodyShape {
  const BodyShape({
    this.height = 1.75,
    this.build = 0.5,
    this.headSize = 0.2,
    this.limbs = 1,
    this.shape = 0,
  });

  /// Metres, ground to the top of the head.
  final double height;

  /// 0 slim, 0.5 athletic, 1 heavy.
  final double build;

  /// 0 realistic (PS2) .. 1 chibi (N64 mascot).
  final double headSize;

  /// Arm and leg length (0.85..1.15).
  final double limbs;

  /// 0 broad shoulders, narrow hips .. 1 narrow waist, wide hips, bust.
  final double shape;

  static const ranges = {
    'height': (0.8, 2.2),
    'build': (0.0, 1.0),
    'headSize': (0.0, 1.0),
    'limbs': (0.85, 1.15),
    'shape': (0.0, 1.0),
  };

  BodyShape copyWith({
    double? height,
    double? build,
    double? headSize,
    double? limbs,
    double? shape,
  }) => BodyShape(
    height: height ?? this.height,
    build: build ?? this.build,
    headSize: headSize ?? this.headSize,
    limbs: limbs ?? this.limbs,
    shape: shape ?? this.shape,
  );

  Map<String, Object?> toJson() => {
    'height': height,
    'build': build,
    'headSize': headSize,
    'limbs': limbs,
    'shape': shape,
  };

  factory BodyShape.fromJson(Object? j) {
    if (j is! Map) return const BodyShape();
    double v(String k, double d) {
      final r = ranges[k]!;
      return ((j[k] as num?)?.toDouble() ?? d).clamp(r.$1, r.$2);
    }

    return BodyShape(
      height: v('height', 1.75),
      build: v('build', 0.5),
      headSize: v('headSize', 0.2),
      limbs: v('limbs', 1),
      shape: v('shape', 0),
    );
  }
}

/// The outfit's colours: swap them all at once to recolour a character.
class Outfit {
  const Outfit({
    this.main = 0xFF3A5FB0,
    this.second = 0xFF2A3040,
    this.accent = 0xFFE8C040,
    this.trim = 0xFFF0F0F0,
  });

  /// Top.
  final int main;

  /// Bottoms.
  final int second;

  /// Prints, stripes, shoes' details, hats.
  final int accent;

  /// Soles, cuffs, collars, the inner shirt of open jackets.
  final int trim;

  List<int> get colors => [main, second, accent, trim];

  Map<String, Object?> toJson() => {
    'main': main,
    'second': second,
    'accent': accent,
    'trim': trim,
  };

  factory Outfit.fromJson(Object? j) {
    if (j is! Map) return const Outfit();
    int c(String k, int d) => (j[k] as num?)?.toInt() ?? d;
    const d = Outfit();
    return Outfit(
      main: c('main', d.main),
      second: c('second', d.second),
      accent: c('accent', d.accent),
      trim: c('trim', d.trim),
    );
  }
}

/// A whole character.
class CharacterSpec {
  const CharacterSpec({
    this.name = 'Character',
    this.plan = BodyPlan.human,
    this.body = const BodyShape(),
    this.skin = 0xFFD9A077,
    this.hair = HairStyle.fade,
    this.hairColor = 0xFF2A1C14,
    this.eyeColor = 0xFF4A3020,
    this.top = Top.tee,
    this.print = Print.plain,
    this.bottom = Bottom.jeans,
    this.shoes = Shoes.sneakers,
    this.accessories = const [],
    this.outfit = const Outfit(),
    this.lips = 0,
    this.expression = Expression.neutral,
    this.rightHand = HeldProp.none,
    this.leftHand = HeldProp.none,
    this.facialHair = FacialHair.none,
  });

  static const kind = 'character';
  static const version = 1;

  final String name;
  final BodyPlan plan;
  final BodyShape body;

  /// Skin, or fur / plating for creatures and robots.
  final int skin;
  final HairStyle hair;
  final int hairColor, eyeColor;
  final Top top;
  final Print print;
  final Bottom bottom;
  final Shoes shoes;
  final List<Accessory> accessories;
  final Outfit outfit;

  /// Lip colour (0: a darker skin tone).
  final int lips;

  /// The face it wears at rest.
  final Expression expression;

  /// What each hand holds.
  final HeldProp rightHand, leftHand;
  final FacialHair facialHair;

  /// What the hand on [side] (+1 its left, -1 its right) holds.
  HeldProp held(double side) => side > 0 ? leftHand : rightHand;

  bool has(Accessory a) => accessories.contains(a);

  CharacterSpec copyWith({
    String? name,
    BodyPlan? plan,
    BodyShape? body,
    int? skin,
    HairStyle? hair,
    int? hairColor,
    int? eyeColor,
    Top? top,
    Print? print,
    Bottom? bottom,
    Shoes? shoes,
    List<Accessory>? accessories,
    Outfit? outfit,
    int? lips,
    Expression? expression,
    HeldProp? rightHand,
    HeldProp? leftHand,
    FacialHair? facialHair,
  }) => CharacterSpec(
    name: name ?? this.name,
    plan: plan ?? this.plan,
    body: body ?? this.body,
    skin: skin ?? this.skin,
    hair: hair ?? this.hair,
    hairColor: hairColor ?? this.hairColor,
    eyeColor: eyeColor ?? this.eyeColor,
    top: top ?? this.top,
    print: print ?? this.print,
    bottom: bottom ?? this.bottom,
    shoes: shoes ?? this.shoes,
    accessories: accessories ?? this.accessories,
    outfit: outfit ?? this.outfit,
    lips: lips ?? this.lips,
    expression: expression ?? this.expression,
    rightHand: rightHand ?? this.rightHand,
    leftHand: leftHand ?? this.leftHand,
    facialHair: facialHair ?? this.facialHair,
  );

  Map<String, Object?> toJson() => {
    'kind': kind,
    'version': version,
    'name': name,
    'plan': plan.name,
    'body': body.toJson(),
    'skin': skin,
    'hair': hair.name,
    'hairColor': hairColor,
    'eyeColor': eyeColor,
    'top': top.name,
    'print': print.name,
    'bottom': bottom.name,
    'shoes': shoes.name,
    'accessories': [for (final a in accessories) a.name],
    'outfit': outfit.toJson(),
    'lips': lips,
    'expression': expression.name,
    'rightHand': rightHand.name,
    'leftHand': leftHand.name,
    'facialHair': facialHair.name,
  };

  /// Reads [toJson]'s map. Unknown names fall back to defaults; throws a
  /// [FormatException] for something that is not a character.
  factory CharacterSpec.fromJson(Object? j) {
    if (j is! Map || j['kind'] != kind) {
      throw const FormatException('Not a character');
    }
    T pick<T extends Enum>(List<T> values, Object? name, T d) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return d;
    }

    int c(String k, int d) => (j[k] as num?)?.toInt() ?? d;
    const d = CharacterSpec();
    return CharacterSpec(
      name: (j['name'] as String?) ?? d.name,
      plan: pick(BodyPlan.values, j['plan'], d.plan),
      body: BodyShape.fromJson(j['body']),
      skin: c('skin', d.skin),
      hair: pick(HairStyle.values, j['hair'], d.hair),
      hairColor: c('hairColor', d.hairColor),
      eyeColor: c('eyeColor', d.eyeColor),
      top: pick(Top.values, j['top'], d.top),
      print: pick(Print.values, j['print'], d.print),
      bottom: pick(Bottom.values, j['bottom'], d.bottom),
      shoes: pick(Shoes.values, j['shoes'], d.shoes),
      accessories: [
        for (final a in (j['accessories'] as List?) ?? const [])
          for (final v in Accessory.values)
            if (v.name == a) v,
      ],
      outfit: Outfit.fromJson(j['outfit']),
      lips: c('lips', 0),
      expression: pick(Expression.values, j['expression'], d.expression),
      rightHand: pick(HeldProp.values, j['rightHand'], d.rightHand),
      leftHand: pick(HeldProp.values, j['leftHand'], d.leftHand),
      facialHair: pick(FacialHair.values, j['facialHair'], d.facialHair),
    );
  }
}
