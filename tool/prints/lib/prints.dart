/// Our own graphic tee prints and jersey crests (pixel art).
library;

import 'src/design.dart';
import 'src/designs/tees_a.dart';
import 'src/designs/tees_b.dart';
import 'src/designs/tees_c.dart';
import 'src/designs/tees_d.dart';
import 'src/designs/tees_e.dart';

export 'src/design.dart';
export 'src/pen.dart';
export 'src/sheet.dart';

/// Every print, in catalogue order.
final List<PrintDesign> allPrints = [
  ...teesA,
  ...teesB,
  ...teesC,
  ...teesD,
  ...teesE,
];
