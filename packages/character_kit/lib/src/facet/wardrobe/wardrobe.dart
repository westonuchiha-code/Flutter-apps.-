import '../parts.dart';
import 'boots.dart';
import 'chain.dart';
import 'crop_jackets.dart';
import 'crop_tops.dart';
import 'fun_hats.dart';
import 'fun_hats2.dart';
import 'hats.dart';
import 'jeans.dart';
import 'jersey_hockey.dart';
import 'jersey_tank.dart';
import 'overalls.dart';
import 'pants.dart';
import 'shorts.dart';
import 'skirts.dart';
import 'shirt_button.dart';
import 'shooting_shirt.dart';
import 'skate_shoes.dart';
import 'sneakers.dart';
import 'socks.dart';
import 'sweats.dart';
import 'tee.dart';
import 'track_jacket.dart';
import 'track_pants.dart';
import 'windbreaker.dart';

/// The wardrobe: clothes cut from any body's form (see `fit.dart`), built
/// from WARDROBE_CATALOG.md under its ids. A new garment is a file here
/// and a line in this list.
final List<FacetPart> wardrobeParts = [
  teeBoxyOversized,
  teeLongPocket,
  jeansBaggyWide,
  sneakerWhiteChunky,
  jacketTrackStripe,
  pantsTrackSidestripe,
  hatBucketSoft,
  hatBucketScript,
  hatBucketXEyes,
  hatSnapbackFlat,
  hatSnapbackTurned,
  hatBeanieCuff,
  neckGoldMedallion,
  jacketWindbreakerColourblock,
  shoeWorkBootTimber,
  ...skateShoes,
  socksCrewWhite,
  jerseyBasketballTank,
  jerseyHockey,
  sweatCrewneckRaglan,
  hoodiePulloverKangaroo,
  hoodieTwoTone,
  knitCrewneckChunky,
  shirtShootingWarmup,
  shirtChambrayButton,
  ...funHats,
  ...funHats2,
  ...cropTops,
  ...cropJackets,
  ...pants,
  ...overalls,
  ...shorts,
  ...skirts,
  ...leggings,
];
