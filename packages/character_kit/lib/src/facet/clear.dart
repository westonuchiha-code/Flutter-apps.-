/// See-through materials: clear plastic and glass in a few tints (clear,
/// smoke and the bold colours of late-90s see-through electronics). They
/// are drawn with engine3d's [Clear] surfaces: what is behind shows
/// through, coloured by the tint. Weapon parts, glasses lenses and
/// jewellery offer them. Ids are saved in files: never change one.
library;

import 'package:engine3d/engine3d.dart' show Clear;

/// Clear plastic or glass: how the surface is drawn.
enum ClearKind {
  plastic('Clear plastic', Clear.plastic),
  glass('Glass', Clear.glass);

  const ClearKind(this.label, this.look);
  final String label;
  final Clear look;
}

/// One see-through material: its kind and the colour it tints with.
class ClearTint {
  const ClearTint(this.id, this.label, this.kind, this.color);
  final String id, label;
  final ClearKind kind;

  /// What shows through is multiplied by this (ARGB).
  final int color;
}

/// Every see-through material, plastics first.
const clearTints = <ClearTint>[
  ClearTint('plastic.clear', 'Clear plastic', ClearKind.plastic, 0xFFE8F4FF),
  ClearTint('plastic.smoke', 'Smoke plastic', ClearKind.plastic, 0xFF6C6878),
  ClearTint('plastic.purple', 'Atomic purple', ClearKind.plastic, 0xFFA060F0),
  ClearTint('plastic.green', 'Jungle green', ClearKind.plastic, 0xFF48D070),
  ClearTint('plastic.blue', 'Berry blue', ClearKind.plastic, 0xFF40A0FF),
  ClearTint('plastic.orange', 'Tangerine', ClearKind.plastic, 0xFFFFA030),
  ClearTint('plastic.pink', 'Strawberry', ClearKind.plastic, 0xFFFF5C9C),
  ClearTint('glass.clear', 'Clear glass', ClearKind.glass, 0xFFF0FAFF),
  ClearTint('glass.smoke', 'Smoked glass', ClearKind.glass, 0xFF54565F),
  ClearTint('glass.cobalt', 'Cobalt glass', ClearKind.glass, 0xFF3460F4),
  ClearTint('glass.emerald', 'Emerald glass', ClearKind.glass, 0xFF2CB868),
  ClearTint('glass.ruby', 'Ruby glass', ClearKind.glass, 0xFFE8304E),
  ClearTint('glass.amber', 'Amber glass', ClearKind.glass, 0xFFF4A420),
];

/// The see-through material called [id], if there is one.
ClearTint? clearTint(Object? id) {
  for (final t in clearTints) {
    if (t.id == id) return t;
  }
  return null;
}
