/// Our own graphic tee prints and jersey crests (pixel art).
library;

import 'src/design.dart';
import 'src/designs/tees_a.dart';
import 'src/designs/tees_b.dart';
import 'src/designs/tees_c.dart';
import 'src/designs/tees_d.dart';
import 'src/designs/tees_e.dart';
import 'src/designs/tees_f.dart';
import 'src/designs/tees_g.dart';
import 'src/designs/tees_h.dart';
import 'src/designs/tees_i.dart';
import 'src/designs/tees_j.dart';
import 'src/designs/tees_k.dart';
import 'src/designs/tees_l.dart';
import 'src/designs/tees_m.dart';
import 'src/designs/tees_n.dart';
import 'src/designs/tees_o.dart';
import 'src/designs/tees_p.dart';
import 'src/designs/tees_q.dart';
import 'src/designs/tees_r.dart';
import 'src/designs/tees_s.dart';
import 'src/designs/tees_owner_art.dart';
import 'src/designs/tees_parody.dart';
import 'src/designs/tees_street_jp.dart';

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
  ...teesF,
  ...teesG,
  ...teesH,
  ...teesI,
  ...teesJ,
  ...teesK,
  ...teesL,
  ...teesM,
  ...teesN,
  ...teesO,
  ...teesP,
  ...teesQ,
  ...teesR,
  ...teesS,
  // (The Parody Pack: a group of its own, to take out in one step.)
  ...teesParody,
  // (Owner Art: redrawn after the owner's own pictures; a group too.)
  ...teesOwnerArt,
  // (Street JP: our own tees after ideas in the owner's street photos.)
  ...teesStreetJp,
];
