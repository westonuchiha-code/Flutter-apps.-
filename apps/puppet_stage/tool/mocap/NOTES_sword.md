# Sword references: catalog (2026-12-06)

Sword fighting and movement, for a later sword (and sword and shield) move
set. Catalog only: no moves are made yet. Times are seconds into each
video; every frame was tracked (`videoN/tracks/`, see `../MOCAP.md`).

| Video | Reference (YouTube id) | Frames | Track rows | Rows with a pose | fps | Tracks kept |
|-------|------------------------|--------|------------|------------------|-----|-------------|
| video19 | Sword Fight Choreography, Medieval Broadsword (`vpCWc2dsx8s`), 1280x720 | 998 | 998 | 985 (`grey` 759, `white` 766) | 30 | `full` (2 poses), `grey`, `white` (one fighter each) |
| video20 | Learn Sword Fighting #1: Basic Attack (`dvu-XUu2ytY`), 1920x1080 | 3287 | 3287 | 3191 (3 people found in 1253, 2 in 912) | 25 | `full` (3 poses) |

The sword is not tracked. Its direction follows from the hands: on a
two-handed long sword both hands sit on the grip, so the blade runs
along the line from the lower hand through the upper hand and on; with
one hand, it continues roughly along the fore arm, tilted by the wrist.
Below, **fore arm** is the elbow-to-wrist direction in the picture
(0 = pointing to the right of the picture, +90 = straight up, +/-180 =
left), **wrist** is the wrist's height above the shoulder in torso
lengths (+ = above the shoulder), **apart** is the distance between the
two hands in shoulder widths (under 0.6 = both hands on the grip).

## video19: choreographed longsword fight

Two fighters with two-handed swords in a white studio. **grey** (darker
grey tank top) and **white** (off-white tank top). The camera moves:
cuts at 0.3-0.6, 16.2, 23.7-23.9 and 24.8 s; at 23.4-24.6 the two have
swapped sides. They were split into one track each with a two-person
follower per camera shot (the poses went to whichever fighter they were
nearest, frame by frame); each fighter's track was checked against the
picture over the whole video. Both fight right-handed (right hand on the
grip by the crossguard, left hand below by the pommel), and both fight
side-on to the camera, grey facing right, white facing left (until 23.4).

| Time | Who | What | Camera | Quality | Arms / blade |
|------|-----|------|--------|---------|--------------|
| 0.0-0.3 | | black | | | skipped |
| 0.5-3.8 | grey (back to the camera, close) | walks up holding the sword low in the right hand, one-handed | behind | grey fair (feet out of picture), white small in the distance (good, 240-270 px) | grey 6.5: hands 1.7 sh apart, sword hanging down at his side |
| 4.0-6.0 | white | approaches; grey's back fills the picture | behind grey | white good | |
| **6.0-9.0** | both | **guard**: both take a low/middle guard, swords pointing at each other, circling | over grey's shoulder | grey fair (close), white good | grey 8.4: both hands on the grip (0.5 sh), fore arms down and forward (-120 to -130), wrists low (-0.9): **low guard, point forward** |
| **9.0-10.0** | white | **overhead cut** (high to low) at grey, grey steps in | side | white good | white 9.0-9.5: hands rise to head height (wrist -0.1), right fore arm turns from -26 to +79 (blade up behind the head = wind-up) |
| 9.7-10.0 | both | the fighters pass close: tracker swaps for a few frames | | fair | |
| **10.0-11.4** | grey | **lunge with a low cut**: long front step, rear leg straight, sword low | side | good (only grey in the picture) | 10.5: wrists low (-0.8 to -1.0), fore arms -40 to -75 |
| **11.5-13.0** | grey | **thrust** / point to the face from middle guard | side | good | 11.5-13.0: hands together (0.14-0.22 sh), fore arms level (-17 to +20), wrists just under the shoulder (-0.3 to -0.6): **horizontal blade at chest-face height** |
| 12.5-13.5 | white | **high guard / hanging parry**: hands up by the head, blade across | side | good | 12.5: fore arms +162/-159 (pointing back across), 13.5: hands together (0.04 sh) at shoulder height |
| **13.5-14.5** | grey | **overhead cut**, then **diagonal cut**; white **blocks high** | side | good both | grey 14.0: right fore arm +88 (straight up) = blade raised; 14.5 level again |
| **15.0-15.6** | white | **overhead / diagonal cut** down at grey | side | good | white 15.0: +164 (wound up back), 15.5: -145 (cut has come down and across) |
| 16.2 | | camera cut (motion blur frame) | | | |
| **16.3-18.5** | both | **bind and close exchange**, grey steps through, white **parries** | side | fair (bodies overlap, 3-7 flips) | |
| **18.5-19.5** | white | **high block** (hands above the head, 0.53-0.70 above the shoulder), then a **cut down** | side | good | 18.5: fore arms +114/+57, wrists +0.5/+0.7 = blade horizontal over the head (a **hanging block**); 19.5: -151/-144, hands apart 2.3 sh (one hand has let go) |
| **19.5-21.0** | grey | **horizontal cut** (from his right), sword at shoulder height | side | good | 21.0: left fore arm +86, wrists above the shoulder (+0.1/+0.2), hands apart 1.1 sh: **one-handed swing** |
| 20.5-22.5 | white | **parry and riposte** (high to the left, then back down) | side | good | 20.5: left +108, right -153; 21.5: both up +166/+133, wrists +0.2/+0.3; 22.5 down again |
| 22.0-23.4 | both | wide exchange: grey **dodges back**, white **lunges** | side | good | |
| 23.4-24.6 | both | close in: grey **disarms** white (white's sword falls), sides swapped | side | fair (overlap, blur) | |
| **24.6-26.5** | white | **disarmed and struck: drops to his hands and knees** | side, then front | fair (white small and partly behind grey after 25.5) | **hit reaction / defeat**: falls forward onto the hands |
| **24.8-26.5** | grey | **follow-through and recovery to guard**, sword low and forward | side | good | 24.5-25.5: hands 0.6 sh apart, fore arms -24 to -56, wrists -0.3 to -0.6 |
| 26.5-33.0 | grey (standing), white (on the floor) | grey stands over him, grips him, pulls him up and over (finishing sequence) | front, close | grey good (feet in), white poor (under grey) | grey 31: sword raised one-handed overhead |
| 33.0 | | black | | | skipped |

## video20: basic attack lesson

A longsword lesson in a bright attic hall: the **instructor** (patterned
shirt, the one with the sword: right hand by the crossguard, left by the
pommel), a **narrator** (black long sleeves, middle, talks) and a
**partner** (black fencing mask and jacket, right). The full track keeps
3 poses a frame: the instructor is found in almost every frame of the
wide shots; pick him out with `follow.py` (in the wide shots his hips are
the left-most or second, x 460-740: `--at 55 --x 508`, `--at 80 --x 719`;
in 6-12 s he is alone).

| Time | What | Camera | Quality | Use |
|------|------|--------|---------|-----|
| 0-6 | title, hands on the hilt (close) | | | **skipped** |
| **6.0-8.0** | instructor alone: **ready stance** then a **cut**, from the front | front, whole body (720-790 px) | **good** (feet 0.7-0.9) | stance; the cut from the front |
| **8.0-10.0** | the same cut from the side | side | **good** | **best basic cut**: wind-up overhead, step, cut down to the front |
| **10.0-12.0** | the same cut from behind | behind | good | third angle of the same cut |
| 12-29 | narrator talks, instructor stands at ease | wide | good but static | **skipped** (only standing) |
| 29-44 | partner puts the mask on; instructor takes up **guard** (sword up at the right shoulder, 'from the roof') | wide | good (instructor) | guard holds |
| 44-49 | close-up of the grip | close | | **skipped** (shows the two-handed grip) |
| 50-63 | instructor holds the low/middle guard, partner in guard, narrator talks | wide, steady | good | static guard pose |
| **63.5-72** | instructor raises to **high guard** (sword vertical, hands at the right shoulder) and holds | wide | good | guard change |
| **72-90** | **the attack on the partner, slowly and several times**: step in with the front foot, the cut comes down from high to the partner's head; the partner holds his guard | wide, side-on | good (instructor feet 0.9-1.0; partner's wrists less sure, 0.5) | **best attack takes** (repeats to average) |
| 90-99 | over-the-shoulder close shots of the bind | close | fair (feet out) | hands and blade angle at contact |
| **100-106** | the attack at full speed, with the bind on the partner's blade, and back to guard | wide | good | the real-speed version |
| 106-111 | narrator close-up (talking head) | | | **skipped** |
| 112-118 | instructor cuts at a tennis ball on a post (side) | side, mid | fair (feet out of picture) | cut path at full speed |
| 118-121 | the same at the post from the front | front, low | fair | |
| 121-131 | ball close-up, end titles | | | **skipped** |

## Best candidates

| Move | Best | Also |
|------|------|------|
| Guard / ready stance | video20 6.0-8.0 (alone, front) and 50-63 (held) | video19 6.0-9.0 (low guard, point forward) |
| High guard | video20 63.5-72 | video19 13.5 (white, hands together at the shoulder) |
| Footwork | video20 72-90 (step in with the cut) | video19 10.0-11.4 (long lunge), 22.0-23.4 (step back) |
| Overhead cut | video20 8.0-10.0 (side) | video19 9.0-10.0 (white), 13.5-14.5 (grey) |
| Diagonal cut | video19 15.0-15.6 (white) | video19 13.5-14.5 (grey) |
| Horizontal cut | video19 19.5-21.0 (grey) | |
| Thrust | video19 11.5-13.0 (grey) | |
| Block / parry | video19 18.5-19.5 (white, hanging block over the head) | video19 20.5-22.5 (white parry and riposte), 12.5-13.5 |
| Dodge | video19 22.0-23.4 (grey steps back) | |
| Hit reaction / defeat | video19 24.6-26.5 (white disarmed, falls to hands and knees) | |
| Finisher (one-shot) | video19 26.5-33.0 (grey over the fallen white) | |

For sword and shield later: both videos are two-handed longsword, so the
off hand is always on the pommel. A shield move set would take the legs,
torso and sword arm from these and author the shield arm (held in front,
fore arm across the chest) by hand.
