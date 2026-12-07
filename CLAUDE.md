# Flutter Apps Monorepo — Guidelines

This repository holds multiple Flutter applications.

## Platform priorities

| Priority | Platform | Expectation |
|----------|----------|-------------|
| Primary  | **Windows** | Full support; must build, run and be tested. |
| Primary  | **Android** | Full support; must build, run and be tested. |
| Secondary | **Linux** | Make every *reasonable* effort to support it. If Linux support costs extra work that would take time away from Windows/Android, Windows/Android win. Document any Linux gaps. |

iOS, macOS and Web are out of scope unless explicitly requested.

**Per-app exceptions:** the owner can limit an app to fewer platforms.
Create it with only those platforms; CI builds an app for a platform only if
the app has that platform's folder (`android/`, `windows/`, `linux/`).
- `sa_companion` — **Android only** (owner's request).
- `scan_ranch` — **Android only** (owner's request).
- `touch_synth` — **Android only** (owner's request).
- `xmb_frontend` — **Android only** (the Android companion to the PC's XMB
  Frontend; see its README).

## Rules for writing apps here

- **Every app gets its own 16-bit icon** (owner's rule), drawn with
  `packages/pixel_kit` (Pixel Forge's engine): add the app to `icons` in
  `tool/icons/bin/make_icons.dart` (a tile colour plus a 16×16 picture drawn
  with Canvas / `grid`), run `dart run tool/icons/bin/make_icons.dart <app>`,
  look at `apps/<app>/icon/icon_256.png`, commit. It writes the Pixel Forge
  sprite (`icon/icon.pixel_sprite.json`), Android's launcher and adaptive
  icons and Windows' `app_icon.ico`. CI fails an app without one.
- Create new apps with `tool/new_app.sh <app_name> ["Display Name"] [--android-only]`:
  it runs `flutter create` with the right platforms/org and wires the app to
  `packages/app_shell` (theme, settings, storage, error log, about, export).
- Before adding a package, check pub.dev platform support: it must support
  **Windows and Android**. Prefer packages that also support Linux.
- Never use `dart:html` / web-only APIs. Guard platform-specific code with
  `Platform.isWindows` / `Platform.isAndroid` / `Platform.isLinux`
  (or `defaultTargetPlatform`) and provide a fallback.
- Handle file paths with `package:path` and `path_provider`; never hard-code
  `/` or `\` separators or absolute paths.
- Design UI to be responsive: it must work on a phone (touch, small screen,
  portrait/landscape) and on desktop (mouse, keyboard, resizable window).
- **Retroid Pocket Classic** (the owner's handheld): the device is held
  upright, but its screen is 1240×1080, *wider than tall*, so Android calls
  it landscape. Never lock an app to portrait because "it's a vertical
  device": that turns it sideways. Leave orientation unlocked
  (`android:screenOrientation="fullUser"`, no `setPreferredOrientations`)
  or lock to landscape; at density ~2.75 it is only ~450×390 dp, so check
  layouts at that size (see `apps/xmb_frontend/tool/shot_test.dart`).
- Platform channels / native code: implement for Windows and Android;
  Linux implementation is best-effort.
- Keep `flutter analyze` clean, code formatted with `dart format`, and add
  tests (`flutter test`) for logic.
- Import Material from `package:material_ui/material_ui.dart` (the template
  default); `package:flutter/material.dart` is deprecated as of Flutter 3.47.
- Use an application ID / org of `com.westonuchiha` for new apps.
- Camera on Windows: `camera_windows` has no frame streaming. Use
  `packages/light_capture` when an app needs live frames on Windows/Linux.
- Video effects: use `packages/video_kit` (`VideoEffect`, `runEffect`); run
  them off the UI thread (see `apps/chip_cam/lib/src/processor.dart`). Effects
  emulate real hardware limits (resolution, colours, signal) - keep them
  faithful rather than prettier. Still pictures go to the Locker as
  `AssetType.picture`; videos and Chip Cam clips as `AssetType.video`.
- Video files: `packages/video_encoder` (`openVideoWriter`). Its MP4 path is
  native and only compiled by CI; check new uses with the app's "Test export".
- 3D: use `packages/engine3d`. The PS1 look (`RenderOptions()`) is the
  default (owner's choice); offer `RenderOptions.clean` as a setting. No
  depth buffer: put floors/terrain on `Node.layer = -1`. 3D models go to
  the Locker as `AssetType.model` (.glb preferred). The engine's material
  class is `Surface` (Flutter has its own `Material`). See-through
  textures need `fogged: false` (the fog pass covers whole triangles).
  Clear plastic / glass: `Surface.clear` (`Clear.plastic`, `Clear.glass`)
  tints what is behind it (multiply), plus a cover and glints, drawn in
  its sorted place; fog fades it itself. character_kit's `clearTints`
  offer it for weapon parts, glasses' lenses and jewellery.
  Pixels for `decodeImageFromPixels`/`imageFromArgb` are premultiplied.
  Animation: `AnimationClip`/`Animator` (crossfades), skinned glTF via
  `loadGltfModel` (`.animations`); layer -2 for base ground under -1 paths.
  Puppet Stage's `Action` clashes with Flutter's: import Material
  `hide Action`. Things worn flat on a bigger part (glasses, a cap) need
  `Node.depthBias` (a few cm) or they sink into it in the sort.
- **Crash catcher** (app_shell, every app on `runShellApp`): `Breadcrumbs.note('what
  happened')` keeps the last 60 actions on disk (keys, taps, controller buttons and
  page changes are noted automatically); a "running" marker spots runs that died
  below Dart; a frame watchdog notes a frozen picture (frames asked for, none drawn,
  while input keeps coming). The next start records it in the CrashLog (Dev
  Dashboard) and shows a dialog with a QR code of the full report (plain text, or
  `GZ1:` + base64 gzip: `base64 -d | gunzip`). Windows native crashes and hangs:
  `packages/app_shell/native/windows/crash_handler.cpp` (exception, module+offset
  stack, modules, minidump in `%LOCALAPPDATA%\<app>\crash`), added to an app's
  runner by `tool/add_crash_handler.sh <app>` (new_app.sh does it). Android's exit
  reason (ApplicationExitInfo): copy `apps/character_creator/android/.../ExitInfo.kt`
  and register it in MainActivity. Build sha: CI passes `--dart-define=BUILD_SHA`.
- GPU gentleness (engine3d): the PS1 look's low resolution is drawn
  through a pooled layer (`LowResMode.layer`), never a new image a frame;
  pass `pixelRatio:` (`MediaQuery.devicePixelRatioOf`) to `Renderer.paint`
  on screen. `imageFromArgb` reuses identical textures (`TextureCache`:
  each caller gets its own clone to dispose). Don't add per-frame
  `toImage`/`toImageSync` or texture uploads to a frame loop.
  Never `dispose()` a `ui.Image`/`ImageShader` that may have been drawn:
  `releaseImage(img)` / `ImageReleaser.instance` dispose it >= 2 s and
  >= 120 frames later (graphics drivers' worker threads still read it).
  Never read `debugDisposed` (or other debug-only getters) outside an
  `assert`: it throws in profile/release builds. `integration_test/visible_test.dart`
  checks the creator's 3D pictures in a profile build (chaos.yml).
- Character Creator graphics safety (`apps/character_creator/lib/src/graphics_safety.dart`):
  "Graphics: Normal / Gentle" setting; the crash catcher calls
  `GraphicsSafety.enableGentle(reason)` after a graphics-driver crash, and a
  frame watchdog can call `CreatorRecovery.saveNow()` to save the character.
  Self-test and the CREATOR_* bisect switches: `apps/character_creator/SELF_TEST.md`.
- Background work: use `runInBackground(topLevelFunction, arg)` from
  `app_shell`, never `Isolate.run(() => ...)` inside a widget or controller
  (the closure can drag the State and its ports along: "object is
  unsendable"). Entry points for `Isolate.spawn` must be top-level/static.
- Audio: `flutter_soloud` works on Android, Windows and Linux (built via Dart
  build hooks; no extra setup). It is pinned to an exact version because the
  theremin uses its experimental real-time stream API. Microphone input:
  `packages/audio_kit` (`MicRecorder`, built on `flutter_recorder`, also
  pinned; Linux builds need `libasound2-dev`).
- Effects: use `packages/fx_kit` (`FxChain`) rather than writing new ones;
  sounds are shared as `SoundPreset` JSON (kind `sound`) in the Asset Locker.
- Audio that must keep playing with the screen off (Android): copy
  `apps/ambience_machine`'s `PlaybackService` (mediaPlayback foreground
  service + notification) and `lib/src/keeper.dart`.
- Pixel art: use `packages/pixel_kit` (`Sprite`, `Palette`, `Canvas`) and its
  file formats (kinds `pixel_sprite`, `palette`, `tile_map`) so every visual app
  shares them.
- Asset Locker details live in `<id>.info.json` (0.1 used `<id>.json`, which
  overwrote JSON assets' data; old details files are still read).
- Save user creations (samples, presets, sprites, palettes, maps,
  recordings) to the Asset Locker (`Shell.of(context).locker`,
  `saveToLocker` / `pickFromLocker`) so other apps can use them.
- Scan Ranch art: the owner is handing the art to another tool. Only the two
  approved designs (drake, hound) are in use; the CRT effect is applied to
  monsters only, always on, never a toggle. Read apps/scan_ranch/HANDOFF.md
  and get the owner's approval on any new art before building on it.
- Speech: `chip_synth`'s `SpeechSynth` must never clip (a test checks every
  chip at low, middle and high voices); keep its chip quirks (pitch tables,
  frame rates, number precision) rather than smoothing them away.
- Owner's sound priorities (Optical Theremin, inspired by their Chiptune Pad
  Studio): chips should behave like the real hardware — register-quantized
  pitch (don't "fix" hardware tuning), real volume steps, frame-rate effects,
  machine output filters; no clicks or clipping the hardware never had.

- **Vocals must earn their place** (owner's rule, songs): a vocal either
  adds to the rhythm or says something substantive. Anywhere it doesn't
  enhance the music it takes away from it, so leave it out: space, the
  beat and the DJ are fine on their own. Vocal changes are tried as short
  takes (`tool/album/bin/sample.dart`) one at a time, and nothing is built
  on them until the owner approves one.

- **The owner's saves live only in the private Cross-Save repo** (owner's rule:
  one place, so progress is never lost or confused). Never copy save files
  into this repo or anywhere else; tests read them through env vars
  (`POKE_SAMPLES=<cross-save checkout>`) and work on temp copies, never
  writing into the Cross-Save checkout. Apps change saves only through the
  sync's safety (backup, temp write, read back, swap; emulator closed).

- **Characters get a full range of emotions** (owner's rule): once a new
  character model's look is approved, give it a wide set of face expressions
  by default (angry, sad, crying, surprised, scared, worried, determined,
  smirk, winks, laughing, pout, sleepy, embarrassed, disgusted, excited,
  thinking, plus lip-sync mouth shapes), not just a few. Don't spend that
  work before the look is approved.

- **Reference research is allowed** (owner's permission, 2026-12-02): the
  owner's photos set the era and sense of style. For any single item (a
  jacket's back, a hat's shape, a shoe's sole) look up more reference pictures
  on the web by generic style. Use them only to understand the item: never
  copy logos, brands, prints or real people, and never commit reference
  images. Models are still built in code with our own tools.

- **Parody Pack exception** (owner's decision, 2026-12-02): the owner chose to
  make a small set of joke tees that parody real brands (Starbugs, Spotifly,
  apple worm, Amazoff, Cringles, Nope swoosh, roast bird), after being told
  the takedown risk. They use the brand's colours and lettering style but are
  redrawn by us (never traced), always with a changed name and a visual gag,
  and live in their own `parody` group so they can be removed in one step.
  The owner later widened this (2026-12-02): more little parodies are fine
  (e.g. a rooster-badge parody from their references), always our own drawing
  with a changed name and a gag, never the actual logo, and always in the
  `parody` group. Everything else keeps the no-brands, no-logos rule.

- **Be creative with colour** (owner's rule, 2026-12-03): reference photos
  set shapes and styling, not palettes. When making clothes from a reference,
  don't just copy its colours (many references are muted beige/olive/navy).
  Give every garment colourways that are more inventive: unexpected pairings,
  bold accents, era palettes, plus one faithful colourway at most.

- **Creative work uses only this repo's tools** (owner's rule): music,
  voices, pictures and video are made with our packages and apps (chip_synth,
  fx_kit, pixel_kit, engine3d, video_kit, video_encoder, Puppet Stage, Vista,
  Lo-Fi Video Maker...), not outside generators or converters.

- **Art tasks wait for Fable** (owner's call): new art (clothes, faces, hair,
  accessories, models) is done with Fable when it's available; other models
  stick to bugs, controller/UI, tests and tooling.
- **No AI stamps** (owner's rule): no "Co-Authored-By: Claude" / "Claude-Session"
  lines in commits, and no Claude or AI mentions in code, comments, docs or
  generated files unless truly necessary. Remove such stamps when you come
  across them (old commit history only in a planned cleanup, never mid-work).

## Toolchain

- Flutter **3.50.1** (stable), Dart 3.14. The version is pinned in
  `.github/workflows/ci.yml` (`FLUTTER_VERSION`) and `tool/setup_linux_dev.sh`;
  bump both together.
- Android builds use JDK 21 (Android lint needs it).
- CI signs APKs with the shared, non-secret debug key in
  `.github/android/debug.keystore`, so new builds install as updates over old
  ones (keeping app data). Not for Play Store releases.
- `tool/setup_linux_dev.sh` installs Flutter and the Linux desktop toolchain.

## CI (`.github/workflows/ci.yml`)

Runs on every push and pull request, for every app found in `apps/*/pubspec.yaml`:

| Job | Runner | Blocking? | Output artifact |
|-----|--------|-----------|-----------------|
| Analyze & test (format, analyze, test) | ubuntu | yes | — |
| Android release APK | ubuntu | yes | `<app>-android-apk` |
| Windows release build (+ tests) | windows | yes | `<app>-windows-x64` |
| Linux release build | ubuntu | no (best-effort) | `<app>-linux-x64` |

(Platform jobs only include apps that have that platform's folder.)

Android jobs run at most 8 at a time, cache Gradle plus the NDK/CMake
(`ANDROID_NDK_VERSION`/`ANDROID_CMAKE_VERSION` in `ci.yml`; update them if
Flutter's defaults change), and retry `flutter build apk` twice: Maven
Central's 429s and corrupted SDK downloads used to fail runs.

`chaos.yml` runs the Character Creator's chaos test (`integration_test/chaos_test.dart`:
the real app on Windows, mashed with controller buttons, SDL3 loaded) and its d-pad
walk (`test_pad/`: every option on every page reachable, A on each) when the creator,
pad_input, character_kit or ride_kit change. Grow both with new pages.

`creator_fast.yml` is the Character Creator's fast lane (~10-15 min): when the
creator or a package it uses changes, it builds only its Windows zip and APK
(no analyze/test; cached Flutter, pub, Gradle, NDK, the Windows build folder
and native-asset builds) and uploads them to `character_creator-latest` under
ci.yml's asset names, so the PC launcher gets the new build early. A newer
push cancels it, and `.github/creator_fast_publish.sh` skips the upload if the
release already holds a newer commit. ci.yml still tests and republishes the
same commit later. Keep its versions in sync with `ci.yml`.

New apps are picked up automatically — no workflow edits needed. An app with a
`.ci-skip` file is left out (work in progress, nothing published).

Each Android/Windows build job uploads its file to the `<app>-latest`
pre-release as soon as it is built, so one app's slow or failed build never
holds another back. After each push, the `publish` job then replaces the
`<app>-latest` GitHub pre-release (only for apps whose own analyze/test,
Android and Windows jobs passed) with the new APK, Windows zip and Linux tarball (installable
from a phone via the repo's Releases page), and the `bundle` job puts every
app, labelled by its Android name, in `all-apps-latest`
(`All-Apps-Android.zip`, `All-Apps-Windows.zip`).

## Repository layout

```
apps/        # one folder per Flutter application
             #   starter_app      - CI smoke test
             #   optical_theremin - light-controlled synthesizer (camera/webcam)
             #   sa_companion     - GTA San Andreas PS2 companion (Android only)
             #   scan_ranch       - barcode monster ranch (Android only; prototype,
             #                      art handed off - see apps/scan_ranch/HANDOFF.md)
             #   touch_synth      - multi-touch pad synthesizer (Android only)
             #   dev_dashboard    - CI status, install latest builds, error reports,
             #                      Asset Locker browser, shared to-do list
             #   field_recorder   - mic recorder: markers, trim, tags, saves WAV to the Asset Locker
             #   sample_pad       - 16 sample pads, step sequencer, loop station, kits, mix export
             #   waveform_painter - draw waves (or from pictures), morph, play; saves wavetables
             #   sound_lab        - synths/waves/samples through an 8-slot effect chain, scope,
             #                      shared sound presets
             #   ambience_machine - drifting layered atmospheres, scene crossfades, sleep timer;
             #                      Android background playback via a media foreground service
             #   speech_chip_lab  - text to speech on TMS5220/SP0256/Votrax recreations; sing mode
             #   pixel_forge      - pixel art editor: layers, frames/onion skin, palettes (also from
             #                      photos), selections, tile maps, PNG/sheet/GIF; all to the Locker
             #   chip_cam         - camera through 19 old video hardware/signal emulations, CRT
             #                      view, snapshots/GIFs (Pictures), video+sound clips (Videos)
             #   lab3d            - 3D Lab: engine3d test ground (walk/orbit a courtyard, PS1 look,
             #                      load glTF/OBJ, Locker pictures as textures, fps)
             #   lofi_video       - Lo-Fi Video Maker: storyboard of clips/pictures/sprites/titles
             #                      through video_kit effects + music -> MP4 (60 s max, 4:3)
             #   photo_quilt      - photo -> patchwork quilt (classic blocks, palette, seams,
             #                      stitches); prototype
             #   sprite_pet       - pixel pet (8 built-in species drawn in code, or a Pixel Forge
             #                      sprite): needs, sleep, weather, Locker treats; Android
             #                      home-screen widget (home_widget), desktop mini window
             #   vista            - fractal landscapes: terrain + erosion, sky/time of day, fly/walk,
             #                      ray-traced stills (all cores), flyover MP4s
             #   puppet_stage     - little 3D movies: sets, 10 kinds of people, 27 moves, walk/run
             #                      to tapped spots, camera shots (with drift), stop-motion posing,
             #                      places (sets + Vista landscapes), film looks, music -> MP4;
             #                      imports rigged models, animals, plants and props, held props,
             #                      person templates; Character Creator people + rides from the Locker
             #                      (lib/src/creator.dart: moods, lip sync, boards); tool/liquid_logic.dart = a music video;
             #                      lib/src/mv = music video pipeline (song map, 6 styles,
             #                      director, dark-shot check; "Auto music video…" in the app,
             #                      tool/mv_test.dart sheets (SHEETS=0-8,8-24 = one per range),
             #                      mv.yml → mv-takes-latest MP4s; 7th style "foundry" = Lava
             #                      Works, the full-length video of Polygon Phishing track 9:
             #                      polygon_skies.yml → Lava-Works-music-video.mp4)
             #   xmb_frontend     - PS3-style game menu for Android (Retroid / phone): the PC
             #                      XMB Frontend's companion; starts RetroArch / PPSSPP /
             #                      DuckStation / Dolphin; cross saves, comics, Memory Card row
             #                      (Save Manager + Pokéville; save_screens' SaveManagerHome; Start game uses the XMB's
             #                      launcher); Video row opens CRT TV (Android only)
             #   save_manager     - the PC XMB Frontend's save manager, standalone: memory cards of
             #                      PS1/PS2/DC/GC/N64/Saturn/Neo Geo + PS3 saves; copy, move, back up,
             #                      restore, undelete, export/import, favorites, card looks (save_kit)
             #   pokeville_app    - Pokéville standalone (packages/pokeville): Android = the XMB's
             #                      Pokeville folder + its own Cross-Save sync (pokeville/ + only
             #                      the Pokémon saves it found under saves/retroarch);
             #                      Windows = the PC menu's own folder (XMB Pokemon Box)
             #   crt_tv           - the owner's CRT TV (from the PC suite): folders of shows
             #                      become channels around the clock, commercial breaks, static,
             #                      13 cabinet skins, OSD menu, controller/keyboard rebinding;
             #                      media_kit (libmpv; third_party/media_kit_video is patched,
             #                      Linux-only changes); Android: All files access, default
             #                      folder XMB Frontend/TV, Retroid buttons arrive as keys
             #   controller_lab   - real controllers on the PC: SDL3 via dart:ffi (Windows/Linux; CI ships
             #                      SDL3.dll for apps with windows/needs_sdl3), Android InputDevice
             #                      channel; how SDL sees each pad, live test on a drawing (Wii U Pro
             #                      first; generic/raw for others), checklist, stick range/drift
             #   texture_capture  - photo -> game texture: perspective corners, even lighting,
             #                      seamless tiling, photo checks, PS1/N64/PS2/GameCube/Dreamcast
             #                      formats (CLUT, S3TC, VQ) with their memory limits
             #   comic_maker      - Pixel Comic Maker: pages of panels (11 layouts, draggable gutters),
             #                      Locker sprites/pictures/tile maps, balloons/captions/SFX in pixel
             #                      fonts, palette lock, video_kit finishes; .cbz/PNG/GIF the XMB reads; paint
             #                      layer per panel + brush-art tools, painted borders/outlines/doodles
             #   chip_tracker     - Chip Tracker: patterns/order list/instruments (envelopes, Locker
             #                      waves + samples) for each chip_synth machine's real channels,
             #                      driver at the frame rate through chip.machine(), classic
             #                      effects, keyboard/touch/controller, WAV/MP3 export, 3 demo songs
             #   character_creator - Character Creator: make base-set (facet) characters with every
             #                      part/colour/outfit of character_kit; live PS1 preview with a
             #                      camera per category, thumbnails of your character in each option
             #                      (built off the UI thread), hover preview, randomise, undo; saved
             #                      to the Asset Locker (kind 'character'), .glb/PNG export; moves
             #                      copied from Puppet Stage (lib/src/moves); tool/shot_test.dart
             #                      ride mode (lib/src/rides, ride_kit): skateboards, Locker kind 'ride'
             #                      Weapon Creator (lib/src/weapons, character_kit weapons*.dart: mix-and-match parts with options,
             #                      blade/guard/grip/pommel and shape/face/rim/boss/extras (weapons_parts.dart);
             #                      the 12 swords + 15 shields are presets of parts, colourways; sheets:
             #                      tool/weapon_sheet_test.dart MODE=parts),
             #                      Locker kind 'weapon'; the character carries them (Gear page, saved in its design)
packages/    # shared Dart/Flutter packages
             #   app_shell     - shared app foundation (theme, settings, crash-safe
             #                   storage, error log, about page, export/share,
             #                   runInBackground, crash catcher: breadcrumbs, unclean-exit
             #                   marker, frame watchdog, QR report dialog; native/windows =
             #                   the runners' crash_handler.cpp)
             #   asset_locker  - shared library of creations every app saves to
             #                   (Documents/Asset Locker; Android: folder picked once per app)
             #   audio_kit     - mic recording to WAV, WAV read/write, waveform view,
             #                   level meter, piano keyboard, effect-chain editor, clip playback
             #                   (flutter_recorder + flutter_soloud)
             #   beat_kit      - pure-Dart beat engine: tempo clock + swing, step sequencer,
             #                   sample voices, synced loop layers, kit format
             #   fx_kit        - pure-Dart stereo effects (11), FxChain, SoundPreset format
             #   pixel_kit     - pure-Dart pixel art core: sprites (layers x frames), palettes,
             #                   median-cut + dithering, drawing tools, brush art (wobbly
             #                   brush strokes + 2 echoes + drips, hatch, crayon, doodle stamps, splatter, wash,
             #                   scribble, palette knife, puffy paint; ArtSettings + ArtControl
             #                   describe the tools' settings/panel for both Forge and Comic Maker), selections, tile sets/maps,
             #                   PNG, sprite sheets, exact-colour GIF (package:image)
             #   light_capture - webcam frames on Windows/Linux, brightness or colour (BGRA,
             #                   `color: true, width: N`); the official camera plugin can't
             #                   stream frames on Windows
             #   video_kit     - pure-Dart live video: VideoFrame (ARGB), YUV420 conversion,
             #                   VideoEffect + knobs, 19 hardware/signal effects (allEffects),
             #                   Chip Cam clip format (ClipWriter / VideoClip, .lfclip)
             #   video_encoder - video files with sound: MP4 (H.264+AAC) via Android
             #                   MediaCodec / Windows Media Foundation (Mp4Writer); pure-Dart
             #                   MJPEG AVI everywhere (AviWriter); openVideoWriter picks
             #   mp3_kit       - pure-Dart MP3 encoder (Layer III CBR, ID3 tags); filters probed from
             #                   the dr_mp3 decoder flutter_soloud plays with
             #   landscape     - Vista's landscapes (terrain, erosion, sky, VistaWorld scene),
             #                   shared by Vista and Puppet Stage
             #   engine3d      - lightweight 3D: scene graph, meshes/terrain, glTF/OBJ loaders, orbit/
             #                   walk cameras, sorted-triangle renderer (PS1 look by default,
             #                   RenderOptions.clean), Viewport3D widget
             #   character_kit - low-poly game characters for engine3d: bodies lofted on Puppet Stage's
             #                   skeleton (same joint names: every move plays), CPU-skinned via engine3d's
             #                   Skin, pixel_kit-painted faces (5 expressions) + clothes, hair, outfits,
             #                   accessories, mascot/robot/animal plans, PS1/N64/PS2-GC eras (EraStyle),
             #                   held props (HeldProp: the hand becomes a fist round gripCentre), sculpted
             #                   faces (HeadShape.relief) painted by face_paint.dart, clothes shaped by
             #                   Wardrobe (hang, folds, hems; one surface, no layers: no depth buffer),
             #                   trouser hems laid over the shoes (facet/ankle.dart: round the heel, up on the
             #                   instep, following the foot; their own 'hem' part drawn over the shoe; test/ankle_test.dart,
             #                   sheets: apps/character_creator/tool/ankle_sheet_test.dart),
             #                   'character' JSON; approval sheets: apps/puppet_stage/tool/character_sheet_test.dart
             #                   (FACES=true adds faces_<category>.png)
             #   ride_kit      - PS1-style rides for the Character Creator (skateboard first): RideKit registry of slots/colours/colourways per type, validate/repair/shuffle, buildRideModel(ItemDesign) off-thread + instantiateRide; deck graphics, wear, decals/stickers, add-ons; sheets: packages/ride_kit/tool/ride_sheet_test.dart
             #   save_kit      - pure-Dart save manager core (port of the PC's): every console's card
             #                   format read+write, card scan, CardOps actions, CardStore safety
             #                   (emulator closed, unchanged, backed up, read back), favorites, slots
             #   save_screens  - the save manager's screens (controller, dialogs flow, art incl. PS2
             #                   3D icons, wide/Retroid/phone layouts), shared by save_manager + XMB
             #   cross_save    - Cross-Save sync (the private repo's PROTOCOL.md): phone folder layout
             #                   (XmbFolders, every folder two-way), sync + conflicts + deletes (held
             #                   when a folder looks missing / too much goes), AutoSync (open, saves
             #                   screens, before/after games, background), GitHub token; XMB + Pokéville
             #   pokeville     - the PC's Pokémon Box ("Pokéville"): box.json store (PC's exact format,
             #                   atomic, refuses if a sync changed it), screens (wide/Retroid/phone),
             #                   PokeAPI sprites cached, OFL pixel fonts; part B: Games list, Gen 1-3
             #                   game saves (poke_saves) moved like the PC's helper (backup, temp,
             #                   read back, swap; emulator-closed question), PokeTransfer port
             #   poke_saves    - pure-Dart Gen 1-3 Pokémon saves (RBY, GSC, RS/E, FRLG; Western): boxes,
             #                   party, take/put/move as PKHeX-identical .pk1/.pk2/.pk3, Time Capsule
             #                   conversion, summaries like the PC helper's (tests: POKE_SAMPLES)
             #   pad_input     - controllers everywhere: XInput/winmm via FFI (Windows), /dev/input/js*
             #                   (Linux), Android key events (PadKeys); PadInput + PadListener; used by
             #                   crt_tv and save_screens (Flutter on Windows gives no gamepad events);
             #                   PadInput.axes = right stick + triggers (Windows/Linux; PadAxesSource);
             #                   SDL3 first on Windows/Linux when SDL3.dll/libSDL3 is present (SdlPadSource:
             #                   SDL's gamepad layouts, each pad read once; XInput/winmm or js* otherwise),
             #                   apps ship it via windows/needs_sdl3
             #   chip_synth    - pure-Dart synth engines: retro chips + polyphonic analog,
             #                   band-limited morphing wavetables (Wavetable; set
             #                   PolySynth.wavetable to play drawn waves), speech chips
             #                   (SpeechSynth, textToSpeech); chips: GB, NES (+VRC6), SID, AY,
             #                   SN76489, TIA, WSG, YM2612, SCC, PC Engine, POKEY, OPL2 (+rhythm),
             #                   Amiga Paula, SNES S-DSP (BRR encode, Gaussian, echo); each
             #                   ChipInfo lists its channels; chip.machine(sr) plays them all
             #                   through the hardware mixer + filter (never clips)
             #                   (used by optical_theremin, touch_synth, waveform_painter,
             #                   chip_tracker)
tool/        # developer scripts (setup_linux_dev.sh, new_app.sh, icons/ = every app's pixel icon)
             #   album/ = "Twelve-Bit Science", an instrumental boom bap album rendered by our own code
             #   (synthesized loops/drums/scratches; the chip-voice raps were dropped, owner's call;
             #   Liquid Logic keeps a beeped robot chorus, lib/beeps.dart); style_songs.dart +
             #   band.dart = a song per music video style (boom bap, prog-metal, alt-rock, funk);
             #   CI (album.yml) publishes it as album-latest (MP3 + WAV) with a 30 s Liquid Logic
             #   music video, made as MP4 by Puppet Stage on Windows
             #   (Polygon Phishing's tracks live in apps/chip_tracker/tool/polygon_skies; the hard
             #   runner writes an exact <slug>.songmap.json beside each track's WAV that has
             #   videoSections - Lava Works - and checks its timing; the video is rendered by the
             #   polygon_skies.yml music-video job after publish)
ROADMAP.md   # agreed app ideas and build order - keep it updated
```

## Note on the cloud environment

The cloud container is Linux, so it can run `flutter analyze`, `flutter test`
and `flutter build linux` (and `flutter build apk` if the Android SDK is
installed). Windows builds must be verified on a Windows machine or in CI
(e.g. a GitHub Actions `windows-latest` runner).

## Working style

The owner works from the Claude **mobile app** and often has no computer.
Never require steps that need a desktop (environment approval cards,
local IDEs, Windows machines). Verify through this container (analyze, test,
Linux build) and GitHub Actions (Android + Windows builds). Make test builds
easy to install from a phone.

Don't tell the owner that something hasn't been tested on a device or
computer: they know, and they test when they can (owner's request). Do keep
giving download/install links when builds are ready, so they can install
later. When
something truly needs their testing, ask "are you at your computer?" (or
near the device); they say when they will be, and you set a reminder
(send_later) and bring it up then.
