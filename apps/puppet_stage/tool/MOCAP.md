# Dance steps from reference videos (motion capture)

The hip hop steps in `lib/src/moves_dance_data.dart` were measured from
videos of dancers and fitted to our skeleton. The reference is only
measured (where the joints are, frame by frame); what is stored is our own
move data for Puppet Stage's skeleton, cleaned up and exaggerated for the
low-poly characters. The owner approved MediaPipe pose tracking for the
measuring.

## The pipeline

1. **Track** (Python + MediaPipe `PoseLandmarker`, heavy model; outside the
   repo, with the reference videos). `track.py VIDEO OUT.npz --crop x0,x1
   [--start s --end s] [--scale 2]` runs the landmarker on every frame at
   full frame rate. One run per dancer, cropped to that dancer's strip of
   the picture: that is what keeps two dancers apart (one run with two
   poses dropped a dancer for seconds at a time). `--scale 2` enlarges
   small pictures (360p) first.
2. **Prepare** (`prep.py STEPS.json OUTDIR [--sheets]`): drops frames where
   a track left its dancer or the camera cut, fills the gaps, smooths
   (One-Euro filter run forwards and backwards: no lag, snaps stay), turns
   the landmarks upright (a camera looking down tips them forward), takes
   out the tracker's lean to one side (`"bias": "estimate"` measures it
   over `biasRange` seconds of varied dancing and saves `bias.json`; the
   3D landmarks had the left shoulder and knee a few cm low in every
   video, which twisted the chest and pulled one arm into the body) and
   writes one JSON per step and dancer. `--sheets` draws the skeleton over
   frames of each step: look at them before going on. `shots.py` lists a
   video's shots and who is in them full-body (pick wide shots, skip
   close-ups).
3. **Retarget** (Dart, this folder):

       flutter test tool/mocap_retarget_test.dart \
         --dart-define=STEPS=/path/a/steps.json,/path/b/steps.json \
         [--dart-define=ONLY=wop,fila] [--dart-define=SCAN=true]

   For each step: 3D landmarks -> world orientations of pelvis, chest,
   head, arms and feet (left stays left: the dancer faces the camera like
   our characters); one cycle on the beat (best start and exact period
   near `beats` beats, the seam closed); the loop turned to face the
   front; exaggeration; then the legs: which feet stand on the floor,
   which stand still (planted) and which slide, the hips' height, sway
   and travel from that, planted feet locked, and two-bone leg IK for
   Juno's own leg lengths. Last, the **self-collision pass**
   (`tool/self_collision.dart`: capsules and balls on Juno's joints,
   sized from her spec): every key and seven poses on the way to the next
   are checked on the real character, and what goes through something is
   pushed out and solved again until nothing over a few mm is left: a foot
   or shin away from the other leg (the planted foot stays, the other gives
   way; a planted foot moves by one amount for as long as it stands), knees
   apart, a hand or fore arm out of the torso, hips, head or thigh along
   the surface's normal (arm IK from the shoulder), elbows out of the chest,
   two crossing arms apart. Pushes ease in and out over neighbouring keys.
   The run prints the deepest overlap before and after per step
   (`"collide": false` skips the pass, `collideRounds` limits it). It
   checks on the real character that the keys
   put the ankles where intended, and writes the keys (8 per beat) to
   `lib/src/moves_dance_data.dart` plus `cycles.json` beside each
   `steps.json`. Moves not made again in a run stay in the data file.
   `SCAN=true` only prints how well 1/2/4/8-beat cycles close.
4. **Look**: `flutter test tool/juno_clips_test.dart
   --dart-define=SET=dances --dart-define=CYCLES=<cycles.json,...>
   --dart-define=OUT=<dir>` renders each step (GIF, contact sheet and one
   cycle with a frame per reference frame); `compare.py CYCLES.json
   RENDERS OUT` stacks that cycle under the dancer's frames.

## steps.json

    {
      "video": "ref.mp4", "bpm": 116.3,
      "tracks": {"B": {"file": "rawB.npz", "x": [540, 1080]}},
      "steps": [
        {"id": "runningMan", "label": "Running Man", "file": "01_running_man",
         "start": 5.6, "end": 8.1, "dancer": "B", "beats": 4, "cycles": 1,
         "gain": {"arms": 1.15, "chest": 1.3, "hips": 1.25, "bounce": 1.4}}
      ]
    }

`start`/`end`: seconds to look for the cycle in (one wide shot). Per step
(all optional): `beats` (cycle length, also the move's length at 100 BPM),
`cycles` (how many to average), `at` (start of the cycle, seconds),
`period` (seconds, instead of `beats`), `mirror` (second half = first half
on the other side), `jumps`, `plant: false`, `face: false`, `skip`, and
`gain`: `arms`, `chest`, `hips`, `head` (turns about the loop's middle
pose), `bounce`, `slide`, `travel`, `spread` (feet apart), `step` (foot
lift), `footPitch`.

The landmark JSON per step: `fps`, `start`, `world` (frames x 33 MediaPipe
landmarks, metres, hips at 0; x: the dancer's left, y: up, z: the way the
dancer faces), `image` (pixels), `lost` (frames to keep out of a cycle).

## Polish

First the step settings (which shot and cycle, gains), then by hand in
`moves_dance.dart` (`_polish`, upper body only: the legs are solved for
planted feet). `test/moves_more_test.dart` checks loops, beats, that the
whole body moves and that planted feet stay put;
`test/dance_collision_test.dart` scans every step at 60 fps for parts going
through each other (nothing over 1.2 cm). `tool/juno_clips_test.dart` prints
the same check for every clip it renders, crossfades included.

## Clean-up and spacing (in the app, every measured step)

`lib/src/dance_cleanup.dart` runs on the decoded keys of every measured
step (`danceCleanup(id)` in `moves_dance.dart`; the steps played as
measured or owned elsewhere are listed in `_asMeasured`, and `_cleanups`
holds the exceptions, e.g. `creep`'s right arm mirrors the left):

- **Twists and flips**: an arm's turn about its own length is unwrapped,
  smoothed and held within the shoulder's and fore arm's range; a knee's
  direction (round the hip-ankle line) is unwrapped and smoothed, turning
  the thigh so the ankle stays put.
- **Behind the back**: one camera cannot tell in front from behind; an
  upper arm swung far round behind the back is put in front, smaller
  swings are softly held under 50 degrees.
- **Smoothing**: jitter out (zig-zags hardest, hits kept), the loop's seam
  eased through (upper body; the hips and legs carry the planted feet),
  then twice the keys (Catmull-Rom in each joint's own space).
- **Lifted feet** point their toes down (more the higher the foot), never
  into the floor.
- **Spacing**: hands, fore arms, elbows and upper arms keep clear of the
  torso, head, thighs and each other, and a lifted leg clear of the other
  leg, on Juno, Kei and Bo: per-key turns at the shoulders and hips in
  `lib/src/dance_spacing_data.dart`, worked out by
  `flutter test tool/dance_spacing_test.dart` (run it again after changing a
  step or the clean-up). Planted legs are never moved. `lib/src/spacing.dart`
  then keeps each arm off its own figure's body as the clip is built.

Checks: `test/dance_flip_test.dart` (no flip, twist, backward knee, arm
behind the back or jump; limits in `tool/motion_scan.dart`, which
`tool/motion_scan_test.dart` prints for every dance), and
`test/dance_spacing_test.dart`. `tool/mocap_fix_gif_test.dart` makes
before/after GIFs of a change (dump the old motion first with `DUMP=`).

## Scripts in the repo

The Python scripts live in `tool/mocap/` (`track.py`, `prep.py`, `shots.py`,
`compare.py`, `pack.py`), and each reference video's step list and cycle
choices in its own folder:

| Folder | Reference (YouTube id) | Tracks kept |
|--------|------------------------|-------------|
| `video1/` | Old-School Hip-Hop Dance Steps (`82L37zmXjU4`) | `A`, `B` (left and right half) |
| `video2/` | Hip Hop Old School Dictionary (`RxHj0QMXYL4`) | `full` (2 poses, whole picture) |
| `video3/` | Hip-Hop Middle School Dictionary (`YKZaTupQC0w`), 109.5 BPM | `full` (2 poses) |
| `video4/` | the long uncut riverside dance (`_rXJjhA1bvM`), 138 BPM | `L`, `R` (one dancer each) |
| `video5/` | the animated ending dance (`A9yyX1bb3lw`) | `full` (3 poses; drawn figures track poorly) |
| `video6/` | mocap actress, styles of movement (`G9qzPEviH5g`) | `front` (left half: the front view) |
| `video7/` | motion capture demo reel (`50SD2hLjCzo`), 115 BPM; tracked only, see the notes | `full` |
| `video8/` | real dancer beside the animated dance (`ZiYtg9HleNA`), 172.25 BPM | `R` (the real dancer) |
| `video9/` | 1960s television dance (`8S3Yt-NxY0E`), 132.5 BPM | `full`, `lead`, `wide` (enlarged strips) |
| `video10/` | fast masked footwork (`_94viw75ulc`), 147 BPM | `full`, `dancer` (followed), `late` |
| `video11/` | breaking on 1980s television (`eDMv3IHGpnA`), 126 BPM | `full` (4 poses), `a`-`d` (one dancer per shot) |
| `video12/` | dance in a field (`c17xydS2vgU`), 119 BPM, 60 fps | `full` |
| `video13/` | band studio video (`2Evvgqap-2s`), 120 BPM, 24 fps | `full` (3 poses), `mid` (the singer) |
| `video14/` | anatomy CGI of a cross (`meUNR0SgSXw`), 240p, 15 fps; punches, see `NOTES_punches.md` | `full` (2 poses) |
| `video15/` | every type of punch (`qoKPQTpkL9w`); punches | `clip` (x 380-854, the example clip), `full` (3 poses) |
| `video16/` | reading punches, head movement (`QTgajjJFoqo`); defence | `full` (3 poses) |
| `video17/` | parkour short film (`uqOWoeJ7bpo`); see `NOTES_parkour.md` | `full` |
| `video18/` | playground parkour, follow-cam (`YvhOTBwU3sc`); cartoony parkour | `full` |
| `video19/` | longsword fight choreography (`vpCWc2dsx8s`); see `NOTES_sword.md` | `full`, `grey`, `white` (one fighter each) |
| `video20/` | longsword lesson, basic attack (`dvu-XUu2ytY`); swords | `full` (3 poses) |

More tools and options since the first videos:

- `follow.py RAW OUT --at S --x PX [--gate G] [--start S --end S]` takes
  one person out of a track with several poses a frame (crowds, cuts).
- steps.json `"jump"` / `"jumpPad"`: how big a frame-to-frame step counts
  as a cut, and how many frames round it are dropped. Fast feet or a small
  picture need a higher `jump` (0.06-0.09) and `jumpPad` 0.
- A step's `"keysPerBeat"` (8) and `"smooth"` (1): 16 and 0 keep very fast
  footwork at full speed.
- Every frame is tracked (no stride): check a track's row count against
  `ffprobe -count_frames`.
- `danceChains` (loops crossfaded into one long step) and `danceMixes`
  (a hand-keyed arm figure over a captured step's legs) in
  `lib/src/moves_dance.dart` build new steps from the captured ones.

The videos are not committed. The tracked landmarks are: they are our own
measurements, packed small by `pack.py` into `videoN/tracks/*.npz` (mm and
1/5 pixel, as differences between frames). To work on a video again
without it:

    python -I pack.py unpack video4/tracks/L.npz /scratch/v4/rawL.npz

and point `steps.json`'s `tracks` at the unpacked files (`prep.py` only
opens the video for `--sheets`; without it, it takes the picture's size
from `size` in `steps.json`). Run MediaPipe in a scratch venv (`pip install
mediapipe`, model `pose_landmarker_heavy.task`) with `python -I`.
`NOTES_2026-12-05.md` lists, per video, the sections that loop well and
what is still to make from them; `NOTES_punches.md`, `NOTES_parkour.md`
and `NOTES_sword.md` catalog the fighting and movement references.
