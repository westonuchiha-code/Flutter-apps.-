# Juno, Kei and Bo for three.js

The three "facet" characters from Puppet Stage (`character_kit`'s
`package:character_kit/facet.dart`) as glTF 2.0 binary files: skinned mesh,
the 17-joint Puppet Stage skeleton, **every Puppet Stage move as a named
animation clip** (67 clips), baked pre-lit vertex colours, unlit
materials, and the face as a separate material whose picture you swap (75
face pictures each).

Made by `apps/puppet_stage/tool/export_characters_test.dart` (writer:
`packages/character_kit/lib/src/facet/gltf_export.dart`; moves baked by
`apps/puppet_stage/tool/character_export.dart`). Nothing was changed about how
the characters look or move: the files hold exactly what Puppet Stage draws.

```
exports/characters/
  README.md            this file
  joint_map.json       Puppet Stage joint name -> Mixamo bone name
  <name>/              juno, kei, bo
    <name>_ps1.glb     PS1 look: 128x128 body page, 64x64 face, NEAREST
    <name>_clean.glb   clean look: 512x512 body page, 256x256 face, smooth
    faces.json         every face / mood -> picture file, for both looks
    clips.json         each clip's metadata (the same as gltf.userData.clips)
    faces/ps1/*.png    64x64 face pictures:  face_<name>.png, mood_<name>.png
    faces/clean/*.png  256x256 face pictures
```

Sizes (everything for the three characters: 9.60 MB):

| Character | Height | `_ps1.glb` | `_clean.glb` | `faces/ps1/` | `faces/clean/` |
|---|---|---|---|---|---|
| Juno | 1.62 m | 1.43 MB | 1.44 MB | 68 KB | 244 KB |
| Kei | 1.82 m | 1.43 MB | 1.44 MB | 80 KB | 271 KB |
| Bo | 1.27 m | 1.43 MB | 1.44 MB | 76 KB | 255 KB |

## Quick start

```js
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const gltf = await new GLTFLoader().loadAsync('/characters/juno/juno_ps1.glb');
const juno = gltf.scene;            // Group named "Juno"; feet on y = 0, faces +Z
scene.add(juno);

const mixer = new THREE.AnimationMixer(juno);
const walk = mixer.clipAction(THREE.AnimationClip.findByName(gltf.animations, 'walk'));
walk.play();
// every frame: mixer.update(dt);

// Switching: crossfade (0.2-0.3 s looks right)
const run = mixer.clipAction(THREE.AnimationClip.findByName(gltf.animations, 'run'));
run.reset().play(); walk.crossFadeTo(run, 0.25, false);

// One-shots (loop: false in the clip's metadata): play once and hold the last pose
const jump = mixer.clipAction(THREE.AnimationClip.findByName(gltf.animations, 'jumpBig'));
jump.setLoop(THREE.LoopOnce, 1); jump.clampWhenFinished = true;

// Clip metadata (loop, beats, jump timings). three.js drops an animation's own
// `extras`, so they are repeated in the file's extras, which it gives back as userData:
gltf.userData.clips.jumpBig;        // { loop: false, duration: 2.45, jump: { takeOff: 0.55, ... } }
gltf.userData.height;               // metres, hair included
```

- **Units and axes:** metres, +Y up, the character faces **+Z**, standing on
  y = 0 (the skinned mesh's lowest point at rest is 0.000). Heights:
  Juno 1.62 m, Kei 1.82 m, Bo 1.27 m (a kid). The three are different sizes on
  purpose; to scale a whole character use `juno.scale.setScalar(k)` (the hips
  height and the jump distances below then scale with it; `gltf.userData.height`
  is what to divide by).
- **Skinned meshes:** a big move (the jumps lift a character 1-1.5 m) can
  leave three's frustum-culling sphere (computed for the rest pose); if a
  character blinks out near the screen's edge set
  `mesh.frustumCulled = false` on its SkinnedMesh nodes.
- **Everything is inside the file:** textures are PNGs in the `.glb`. Only the
  neutral face is embedded; the other faces are the PNGs in `faces/`.

## Looks: PS1 and clean

Same model, same animation. `_ps1.glb` has the small texture pages (body
128x128, face 64x64) with a NEAREST sampler (hard texels); `_clean.glb` has the
same pictures painted 4x finer (512 / 256) with a smooth LINEAR + mipmap
sampler. The PS1 renderer's other tricks in Puppet Stage (low internal
resolution, vertex snapping "wobble", fog) belong to the renderer, not the
file: do them in your own pipeline if you want them.

## Meshes and materials

One skin (the 17 joints) is shared by up to five SkinnedMesh nodes, so you can
hide parts (a hat, the hair):

| Node | Material | Notes |
|---|---|---|
| `mesh_body` | `body` | torso, arms, legs, hands, shoes |
| `mesh_face` | **`face`** | the head's front: **swap this material's `map`** |
| `mesh_skull` | `body` | back and sides of the head (Kei, Bo) |
| `mesh_hair` | `hair` | double sided |
| `mesh_hat` | `body` | only if the character wears one (Bo) |

- Materials are `KHR_materials_unlit` (three makes them `MeshBasicMaterial`):
  the light is **painted in**. `COLOR_0` holds the baked per-face shade (the
  facets are lit from the front, above and the figure's right) and
  `vertexColors` is on. The values are written linear (the sRGB shade
  decoded), the glTF way, so three's default colour management shows the same
  picture as Puppet Stage. Lights have no effect on them.
- Hard faceted look: **each triangle has its own three vertices and a flat
  normal** (nothing is shared between faces).
- Texture coordinates are glTF's (origin top-left, `flipY = false`), kept
  inside each patch, so `CLAMP_TO_EDGE` is right. Textures are opaque.

## Faces

`faces.json` lists every face by name for both looks:

```json
{ "material": "face", "default": "neutral",
  "faces": { "smile": { "ps1": "faces/ps1/face_smile.png", "clean": "faces/clean/face_smile.png" }, ... },
  "moods": { "joy": { "ps1": "faces/ps1/mood_joy.png", ... }, ... },
  "groups": { "expressions": [...], "eyes": [...], "mouthShapes": [...], "lipSync": {...} } }
```

- `faces`: the 25 named faces: `neutral smile blink talk angry sad crying
  surprised scared worried determined smirk winkLeft winkRight laughing pout
  sleepy embarrassed disgusted excited thinking mouthA mouthO mouthE
  mouthClosed`. `blink` is the neutral face with the eyes shut: flash it for
  0.12 s every few seconds. Winks are the character's own left/right. Mouth
  shapes for lip sync, shut to wide: `mouthClosed`, `mouthE`, `mouthO`,
  `talk`, `mouthA` (`groups.lipSync`).
- `moods`: the 50 moods at full intensity: `joy contentment amusement
  laughter love adoration pride relief excitement hope triumph surprise awe
  shock disbelief confusion curiosity thinking boredom sleepiness exhaustion
  shyness embarrassment guilt shame nostalgia longing loneliness sadness grief
  crying worry anxiety nervousLaugh fear terror pain dizzy disgust contempt
  annoyance frustration anger rage determination smug mischief flirtyWink pout
  sulk`.
- Each character has its own pictures (eye colour, lashes), so use that
  character's own folder. Use the `look` that matches the `.glb` you loaded
  (64x64 pictures for `_ps1.glb`, 256x256 for `_clean.glb`).

Swapping (load each PNG once and keep it):

```js
let faceMat;
juno.traverse(o => { if (o.isSkinnedMesh && o.material.name === 'face') faceMat = o.material; });

const faces = await (await fetch('/characters/juno/faces.json')).json();
const cache = new Map();
async function setFace(kind, name, look = 'ps1') {          // kind: 'faces' | 'moods'
  const url = '/characters/juno/' + faces[kind][name][look];
  let tex = cache.get(url);
  if (!tex) {
    tex = await new THREE.TextureLoader().loadAsync(url);
    tex.flipY = false;                                       // glTF UVs
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.magFilter = look === 'ps1' ? THREE.NearestFilter : THREE.LinearFilter;
    tex.minFilter = look === 'ps1' ? THREE.NearestFilter : THREE.LinearMipmapLinearFilter;
    cache.set(url, tex);
  }
  faceMat.map = tex;                                         // that's all
}
await setFace('moods', 'joy');
```

## Skeleton

17 joints, glTF nodes under the root node (named like the character). The
names are Puppet Stage's, the same on every character (any clip plays on any
of them). The bind pose is the rest pose: **every joint's rest rotation is
identity** (the arms hang by the sides), and clip rotations are relative to
that.

```
hips                       (animated: rotation + translation; its height changes)
 +- spine - chest - neck - head
 |           +- upperArmL - lowerArmL - handL
 |           +- upperArmR - lowerArmR - handR
 +- upperLegL - lowerLegL - footL
 +- upperLegR - lowerLegR - footR
```

`L` is the figure's own left (+X when facing +Z). `joint_map.json` maps the
names to Mixamo's (`hips` -> `Hips`, `chest` -> `Spine1`, `upperArmL` ->
`LeftArm`, ...) for renaming bones; the rest pose is not a T-pose, so other
rigs' clips would need a rest-pose correction.

Attach things to a joint by adding children to the bone:
`juno.getObjectByName('handR').add(sword)`.

## Animations

- Sampled at **30 keys a second** from Puppet Stage's own pose evaluator (the
  clip the app plays), `LINEAR` interpolation, quaternions continuous (no sign
  flips). Every clip has a channel for each joint's rotation and for the hips'
  translation (a joint that stands still has two keys), so a clip never leaves
  a joint in the previous clip's pose.
- **In place:** the hips move up, down and sideways as the move says, but
  nothing travels. Walk and run are cycles on the spot (drive your movement
  speed, and scale `action.timeScale` to match the feet).
- **Loops:** `extras.loop` says whether the move loops. The last key of a
  looping clip is its end, which is the same pose as its first key, so
  `LoopRepeat` is seamless (one exception, as in the app: `clapHigh` ends
  15 degrees away from its first pose, so it pops at the loop point).
- **Dances:** the 20 steps are whole numbers of beats at **100 BPM** (0.6 s a
  beat): `extras.beats`, `extras.bpm`, `extras.beatSeconds`. For another song
  set `action.timeScale = songBpm / 100`.
- **Jumps** (`jumpBig`, `jumpBigForward`; also the small `hop`): the
  character jumps **on the spot**. `extras.jump` gives `takeOff`, `apex`,
  `land`, `end` (seconds into the clip), `height` (how far the hips rise, in
  metres for this character) and, for `jumpBigForward`, `distance` = **1.8 m**
  forward (+Z of the character) that **your code** moves the root between
  `takeOff` and `land`, e.g. `root.position.addScaledVector(forward, 1.8 *
  clamp((t - takeOff) / (land - takeOff), 0, 1))` (times 1.8's scale if you
  scaled the character). Sync physics to those times.
- A few moves dip a little below the floor, as in the app: `hop` about 4 cm,
  `pushUp` 3 cm, `sadKneel` 13 cm (knees into the ground).
- `hop` is Puppet Stage's small `jump` move (renamed so `jump*` means the big
  ones); every other clip has its Puppet Stage move id as its name.

| Clip | Puppet Stage move | Seconds | Loops | Notes |
|---|---|---|---|---|
| `idle` | Stand | 2.4 | yes |  |
| `walk` | Walk | 1.0 | yes |  |
| `run` | Run | 0.62 | yes |  |
| `wave` | Wave | 1.2 | yes |  |
| `dance` | Dance | 1.6 | yes |  |
| `hop` | Hop | 1.1 | no | Puppet Stage id `jump` |
| `sit` | Sit down | 1.0 | no |  |
| `clap` | Clap | 0.5 | yes |  |
| `bow` | Bow | 2.0 | no |  |
| `point` | Point | 1.6 | no |  |
| `cheer` | Cheer | 0.8 | yes |  |
| `kick` | Kick | 1.0 | no |  |
| `lie` | Fall over | 1.4 | no |  |
| `think` | Think | 2.4 | yes |  |
| `talk` | Talk | 2.0 | yes |  |
| `shrug` | Shrug | 1.4 | no |  |
| `nod` | Nod yes | 0.8 | yes |  |
| `shake` | Shake head | 0.8 | yes |  |
| `punch` | Punch | 0.7 | yes |  |
| `crouch` | Crouch | 0.8 | no |  |
| `rap` | Rap | 1.4 | yes |  |
| `rap2` | Rap (both hands) | 1.4 | yes |  |
| `rapMic` | Rap with a mic | 1.4 | yes |  |
| `bounce` | Bounce to the beat | 0.7 | yes |  |
| `stance` | B-boy stance | 2.8 | yes |  |
| `scratch` | DJ scratching | 0.7 | yes |  |
| `swordStance` | Sword stance | 2.8 | yes |  |
| `swordCut` | Sword cut | 1.4 | no |  |
| `kneel` | Kneel (seiza) | 1.2 | no |  |
| `twoStep` | Two-step | 1.4 | yes |  |
| `headbang` | Head bang | 0.7 | yes |  |
| `robot` | Robot | 2.8 | yes |  |
| `armWave` | Arm wave | 1.4 | yes |  |
| `fistPump` | Fist pump | 0.7 | yes |  |
| `sway` | Sway | 2.8 | yes |  |
| `stomp` | Stomp | 1.4 | yes |  |
| `shimmy` | Shimmy | 0.7 | yes |  |
| `lean` | Lean back | 1.4 | yes |  |
| `clapHigh` | Clap overhead | 1.4 | yes |  |
| `idleLong` | Long idle | 14.0 | yes |  |
| `fidget` | Fidget | 9.0 | yes |  |
| `pushUp` | Push-ups | 12.6 | no |  |
| `angryFists` | Angry fists | 2.4 | yes |  |
| `sadKneel` | Grief (sad kneel) | 13.55 | no |  |
| `selectIdle` | Character select idle | 10.0 | yes |  |
| `jumpBig` | Big jump | 2.45 | no | take-off 0.55 s, apex 1.05 s, land 1.55 s, ends 2.45 s |
| `jumpBigForward` | Big jump (forward) | 2.3 | no | take-off 0.5 s, apex 0.98 s, land 1.46 s, ends 2.3 s; game moves it 1.8 m forward |
| `runningMan` | Running Man | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `rogerRabbit` | Roger Rabbit | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `tomAndJerry` | Tom & Jerry | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `flyGirls` | Fly Girls | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `bizMarkie` | Biz Markie | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `roboCop` | RoboCop | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `rooftop` | The Rooftop | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `wop` | The Wop | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `baseballBat` | Baseball Bat | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `houseParty` | House Party | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `creep` | The Creep | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `bartSimpson` | Bart Simpson | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `cabbagePatch` | Cabbage Patch | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `fila` | The Fila | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `newSchoolShake` | New School Shake | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `oldSchoolShake` | Old School Shake | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `smurf` | The Smurf | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `prep` | The Prep | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `reebok` | The Reebok | 2.4 | yes | dance: 4 beats at 100.0 BPM |
| `happyFeet` | Happy Feet | 2.4 | yes | dance: 4 beats at 100.0 BPM |

## Rebuilding

```
cd apps/puppet_stage
flutter test tool/export_characters_test.dart     # writes exports/characters
flutter test test/character_export_test.dart      # reads the files back, compares poses
```
