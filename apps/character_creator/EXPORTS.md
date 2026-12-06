# What the Character Creator exports (the standard)

The one written standard for games and tools that take the Creator's
files. `packages/character_kit/test/export_contract_test.dart` and
`packages/ride_kit/test/glb_export_test.dart` check it: if the export
changes, this file and those tests change together.

Files go to `Documents/Character Creator` (Export menu) and the Asset
Locker.

## Character: `<name>.glb`

glTF 2.0 binary. Opens in Blender, three.js, Godot and engine3d.

| What | Value |
|------|-------|
| Units | metres |
| Up / facing | +Y up, the character faces **+Z** |
| Floor | the soles stand on y = 0 |
| Height | 1.0-2.2 m (kids at the low end) |
| Size | about 800-1150 triangles; flat faces (each triangle has its own corners) |
| Skeleton | 17 joints, as glTF nodes under the root node (named after the character): `hips` (top), `spine`, `chest`, `neck`, `head`, `upperArmL`, `lowerArmL`, `handL`, `upperArmR`, `lowerArmR`, `handR`, `upperLegL`, `lowerLegL`, `footL`, `upperLegR`, `lowerLegR`, `footR`. These are Puppet Stage's names: every Puppet Stage move plays on any export. |
| Skin | one skin (`<name>_skin`), every mesh node skinned to it |
| Meshes | one node per part: `mesh_body`, `mesh_face`, `mesh_hair`, ... (`extras.part` names the part) |
| Materials | unlit (`KHR_materials_unlit`); the light is baked into `COLOR_0` (linear). `body`, `face` (holds the neutral face: swap its texture for other expressions), `hair`, and `gear` when something worn needs its own page |
| Textures | PNG. PS1, 360, 480 and 720 looks: nearest filtering (keep it: the pixels are the look). 1080 and Clean looks: linear. `extras.textureFilter` says which |
| Animations | none in a plain export (Puppet Stage's exports add clips at 30 fps; their loop/beat details are in `extras.clips`) |

File extras (three.js: `gltf.userData`): `character`, `look` (`ps1`,
`r360`, `r480`, `r720`, `r1080` or `clean`), `units`, `up`, `forward`, `height`, `hipsY`, `triangles`,
`vertices`, `faceMaterial`, `bodyTextureSize`, `faceTextureSize`,
`textureFilter`, `vertexColors`, `joints`, `animationFps`.

## Character: `<name>.character.json`

The design itself (Asset Locker kind `character`). Load it in the Creator
to change the character, or in Puppet Stage to use it there. It is the
source; the .glb is what it builds.

## Character: `<name>.png`

A picture of the character in the chosen pose, on a plain background.

## Ride: `<name>.glb`

| What | Value |
|------|-------|
| Units / up | metres, +Y up |
| Facing | the ride points along **+X** (a rider stands across it, facing +Z) |
| Nodes | one node per piece under a root; wheels have `extras: {wheel: true, axis: 'Z'}` and turn about their own Z |
| Materials | one unlit texture page, the baked light in `COLOR_0` |

File extras: `ride`, `type`, `look`, `units`, `up`, `forward`,
`triangles`, `vertices`, `textureSize`, `textureFilter`, `vertexColors`,
`wheelRadius`, `frontFoot`, `backFoot`, `tailFoot` (where a rider's soles
go: [x, y, z] in metres), and `design` (the whole ride design: the ride
can be rebuilt from the .glb alone).

## Attach points (proposed, not written yet)

What a game needs to hold a weapon or sit on a ride. Each is an empty
glTF node (no mesh) parented to a joint, so it follows every move:

| Node | Parent | Where |
|------|--------|-------|
| `grip_R` / `grip_L` | `handR` / `handL` | the centre of a closed fist (character_kit's held props already use this point, `gripCentre`); +Y along the forearm, +Z out of the knuckles |
| `back` | `chest` | between the shoulder blades, for a sheathed sword or a backpack |
| `hip_R` / `hip_L` | `hips` | for a holster |
| `head_top` | `head` | for hats and helmets |

Rides get `seat` (scooters and bikes) next to the foot points they already
have.

Also proposed: put the design JSON in the character .glb's extras
(`design`), as rides already do, so a character can be rebuilt from the
.glb alone.

Nothing above changes until the owner approves it.
