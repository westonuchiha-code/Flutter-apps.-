/// A necklace as a creator makes one: a chain, how thick and how long it
/// is, what it is made of, and what hangs on it. Plain data (built by
/// `wardrobe/necklaces.dart`); a character wears up to
/// [Necklace.most] of them, layered.
library;

/// What a necklace is strung from.
enum NecklaceChain {
  /// Flat, tight curb links.
  cuban('Cuban links'),

  /// Twisted strands.
  rope('Rope chain'),

  /// Polished balls (a capsule clasp at the back).
  ball('Ball chain'),

  /// Plain oval links.
  cable('Cable chain'),

  /// Square box links.
  box('Box chain'),

  /// A cord strung with cowrie shells.
  cowrie('Cowrie shells', isStrap: true),

  /// A stretchy woven lattice (the 90s "tattoo" choker).
  tattoo('Tattoo lattice', isStrap: true),

  /// A daisy chain of bead flowers.
  flower('Bead flowers', isStrap: true),

  /// A strap set with pyramid studs.
  studded('Studded strap', isStrap: true),

  /// A strap set with spikes.
  spiked('Spiked strap', isStrap: true),

  /// A plain strap or ribbon.
  strap('Strap', isStrap: true);

  const NecklaceChain(this.label, {this.isStrap = false});
  final String label;

  /// Whether it is a strap, a cord or beads in a colour of its own
  /// (`Necklace.color`) and not a metal chain.
  final bool isStrap;

  static NecklaceChain? named(Object? n) {
    for (final v in values) {
      if (v.name == n) return v;
    }
    return null;
  }
}

/// How far down a necklace hangs.
enum NecklaceLength {
  /// Round the neck itself.
  choker('Choker'),

  /// At the collar bones.
  collarbone('Collar bone'),

  /// On the chest.
  midChest('Mid chest'),

  /// Down to the stomach.
  long('Long');

  const NecklaceLength(this.label);
  final String label;

  static NecklaceLength? named(Object? n) {
    for (final v in values) {
      if (v.name == n) return v;
    }
    return null;
  }
}

/// What a necklace's metal is.
enum NecklaceMetal {
  gold('Gold', 0xFFD8A83A),
  silver('Silver', 0xFFC0C4CC),
  brass('Brass', 0xFFB08D57),
  copper('Copper', 0xFFC06A3C),
  gunmetal('Gunmetal', 0xFF5A5658),
  roseGold('Rose gold', 0xFFE0A08C),

  // Finishes beyond the plain metals.
  /// Heat-coloured titanium: purple through blue and teal to gold.
  oilSlick('Oil slick', 0xFF6A4FD0),
  blackChrome('Black chrome', 0xFF26262C),
  pearl('Pearl', 0xFFF2ECE4),
  anodizedPink('Hot pink anodised', 0xFFF0409A),
  anodizedBlue('Electric blue anodised', 0xFF2A7AF0),
  anodizedLime('Acid lime anodised', 0xFF9ADC28);

  const NecklaceMetal(this.label, this.color);
  final String label;

  /// Its colour in the light (ARGB).
  final int color;

  static NecklaceMetal? named(Object? n) {
    for (final v in values) {
      if (v.name == n) return v;
    }
    return null;
  }

  /// The metal nearest in colour to [color].
  static NecklaceMetal nearest(int color) {
    var best = gold;
    var bestD = 1 << 30;
    for (final m in values) {
      var d = 0;
      for (final sh in [16, 8, 0]) {
        final q = ((m.color >> sh) & 255) - ((color >> sh) & 255);
        d += q * q;
      }
      if (d < bestD) {
        bestD = d;
        best = m;
      }
    }
    return best;
  }
}

/// One necklace.
class Necklace {
  const Necklace({
    this.chain = NecklaceChain.cable,
    this.thickness = 0.3,
    this.length = NecklaceLength.midChest,
    this.metal = NecklaceMetal.gold,
    this.pendant,
    this.color,
    this.pendantMetal,
  });

  /// How many a character can wear at once.
  static const most = 5;

  /// How many different chains (kind, metal and colour) and different
  /// pendants those can be: each has a picture of its own.
  static const mostLooks = 3;

  final NecklaceChain chain;

  /// 0 (fine) .. 1 (huge).
  final double thickness;
  final NecklaceLength length;

  /// The chain's metal (and the pendant's).
  final NecklaceMetal metal;

  /// What hangs on it: an id of `necklacePendants`, or null.
  final String? pendant;

  /// The colour of a strap, cord or beads, and of a pendant's enamel or
  /// plastic (ARGB; null: the kind's own).
  final int? color;

  /// The pendant's metal, where it is not the chain's (null: the same).
  final NecklaceMetal? pendantMetal;

  Necklace copyWith({
    NecklaceChain? chain,
    double? thickness,
    NecklaceLength? length,
    NecklaceMetal? metal,
    String? pendant,
    int? color,
    NecklaceMetal? pendantMetal,
  }) => Necklace(
    pendantMetal: pendantMetal ?? this.pendantMetal,
    chain: chain ?? this.chain,
    thickness: thickness ?? this.thickness,
    length: length ?? this.length,
    metal: metal ?? this.metal,
    pendant: pendant ?? this.pendant,
    color: color ?? this.color,
  );

  Map<String, Object?> toJson() => {
    'chain': chain.name,
    'thickness': thickness,
    'length': length.name,
    'metal': metal.name,
    if (pendant != null) 'pendant': pendant,
    if (color != null) 'color': color,
    if (pendantMetal != null) 'pendantMetal': pendantMetal!.name,
  };

  /// Reads [toJson]'s map; what is missing or unknown takes its default.
  factory Necklace.fromJson(Object? j) {
    const d = Necklace();
    if (j is! Map) return d;
    return Necklace(
      chain: NecklaceChain.named(j['chain']) ?? d.chain,
      thickness: j['thickness'] is num
          ? (j['thickness'] as num).toDouble()
          : d.thickness,
      length: NecklaceLength.named(j['length']) ?? d.length,
      metal: NecklaceMetal.named(j['metal']) ?? d.metal,
      pendant: j['pendant'] is String ? j['pendant'] as String : null,
      color: j['color'] is num ? (j['color'] as num).toInt() : null,
      pendantMetal: NecklaceMetal.named(j['pendantMetal']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Necklace &&
      other.chain == chain &&
      other.thickness == thickness &&
      other.length == length &&
      other.metal == metal &&
      other.pendant == pendant &&
      other.pendantMetal == pendantMetal &&
      other.color == color;

  @override
  int get hashCode => Object.hash(
    chain,
    thickness,
    length,
    metal,
    pendant,
    color,
    pendantMetal,
  );
}
