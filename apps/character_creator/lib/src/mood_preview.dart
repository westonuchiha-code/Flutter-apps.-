// The face of the big model while a mood is tried on: the mood at its
// strength, blinking and talking if asked (a quick check of how the
// character's lip sync and blinks look in that mood). Not saved.
import 'package:character_kit/facet.dart';

/// What the Mood page has switched on for the preview.
class MoodPreview {
  /// The mouth runs through the lip-sync shapes.
  bool talking = false;

  /// The eyes blink every few seconds (they always do with no mood on).
  bool blinking = false;
}

/// The preview's switches (one stage, one page: shared by both).
final moodPreview = MoodPreview();

/// The lip-sync shapes a talking preview runs through, 6.5 a second.
const talkCycle = [
  FacetFace.mouthA,
  FacetFace.mouthClosed,
  FacetFace.mouthE,
  FacetFace.mouthO,
  FacetFace.talk,
  FacetFace.mouthClosed,
];

/// How long a blink lasts, and how often one comes (seconds).
const blinkLength = 0.12, blinkEvery = 3.7;

/// The face of [mood] at [strength], [time] seconds into the preview.
/// A blink shuts eyes that are open (drawn-on eyes and eyes already
/// squeezed shut are left alone).
FaceState moodFaceAt(
  Mood mood,
  double strength,
  double time, {
  bool talking = false,
  bool blinking = false,
}) {
  var f = FaceState.mood(mood, strength);
  if (talking) {
    final shape = talkCycle[(time * 6.5).floor() % talkCycle.length];
    f = f.withMouthOf(faceStateOf(shape));
  }
  if (blinking && time % blinkEvery < blinkLength) {
    EyeState shut(EyeState e) =>
        e.swap == EyeSwap.none && e.open > 0.25 && e.happy < 0.5
        ? e.copyWith(open: 0)
        : e;
    f = f.copyWith(eyeL: shut(f.eyeL), eyeR: shut(f.eyeR));
  }
  return f;
}
