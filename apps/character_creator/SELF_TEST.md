# Character Creator self-test (graphics-driver crash hunt)

The creator can drive itself: it presses controller buttons through the real
controller path (`PadInput.inject`), mashing like
`integration_test/chaos_test.dart`. It randomises fast, picks every outfit,
walks hats and clothes, mashes every page, rides and the menu. It writes a log,
then exits with a code. No one needs to be at the controls.

It was made for the owner's PC (NVIDIA RTX 5070, driver 32.0.16.2124,
D3D11 through ANGLE), where the app crashed in `nvwgf2umx.dll` and froze once.

## Run it (PowerShell, on the PC)

Get the Windows build (the `character_creator-latest` release zip, or
`flutter build windows --release` in `apps/character_creator`), then from the
folder that holds `character_creator.exe`:

```powershell
$env:CREATOR_SELF_TEST = "1"; .\character_creator.exe; "exit code: $LASTEXITCODE"
```

`--self-test` as an argument does the same:

```powershell
.\character_creator.exe --self-test; "exit code: $LASTEXITCODE"
```

The first log line gives the log's path. It is `creator_self_test.log` next to
the exe (or in `%TEMP%` if that folder can't be written to). Each line also goes
to stdout with the prefix `SELF-TEST`. Read the log:

```powershell
Get-Content .\creator_self_test.log
```

Wait for the process to end, because PowerShell doesn't wait for a GUI app on
its own:

```powershell
$env:CREATOR_SELF_TEST = "1"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit code: $($p.ExitCode)"; Get-Content .\creator_self_test.log -Tail 15
```

Clear the variables afterwards (or open a new PowerShell window):

```powershell
Remove-Item Env:CREATOR_* -ErrorAction SilentlyContinue
```

### Exit codes

| Code | Meaning |
|------|---------|
| 0 | Passed: the whole script ran and no error was reported |
| 1 | Errors were reported (they are in the log as `ERROR`) |
| 2 | The creator's screen never appeared |
| 3 | The picture froze: no frame for 20 s (a raster/GPU hang) |
| 4 | The run took longer than `CREATOR_SELF_TEST_MINUTES` (default 30) |
| 5 | The self-test itself broke (stack in the log) |
| other / -1073741819 (0xC0000005) | The process crashed (the driver access violation). The log stops at the phase it was in |

## Options

| Variable | Default | What it does |
|----------|---------|--------------|
| `CREATOR_SELF_TEST=1` | off | Run the self-test |
| `CREATOR_SELF_TEST_QUICK=1` | off | Shorter script (fewer presses per page) |
| `CREATOR_SELF_TEST_ROUNDS=N` | 1 | Repeat the script N times |
| `CREATOR_SELF_TEST_MINUTES=N` | 30 | Time limit for the whole run |
| `CREATOR_SELF_TEST_LOG=path` | next to the exe | Where the log goes |

## Switches to find the trigger

These work with or without the self-test (also for normal use).

| Variable | Default | Effect |
|----------|---------|--------|
| `CREATOR_LOWRES=0` | 1 | The PS1 look drawn at full resolution: no low-res layer or image at all |
| `CREATOR_LOWRES_MODE=image` | layer | The OLD low-res path: a new GPU image every frame (`toImageSync`). Use it to confirm the old path was the trigger |
| `CREATOR_THUMBS=0` | 1 | No off-screen option pictures (thumbnails, mood, pose and ride pictures) |
| `CREATOR_SERIAL=1` | 0 | Character textures and option pictures take turns, never at the same time |
| `CREATOR_MERGE=0` | 1 | Triangles drawn strictly in depth order (the old way: about 3 times more draw calls) |
| `CREATOR_TEXCACHE=0` | 1 | Every texture uploaded anew (no reuse of identical pictures) |
| `CREATOR_GENTLE=1` | 0 | Start in Gentle graphics (serial, one upload at a time, slower pictures) |

The log's `toggles:` line shows which ones were in effect.

### Suggested bisect (one run each)

```powershell
# 1. As shipped now (the new layer path). Does it still crash?
$env:CREATOR_SELF_TEST = "1"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit: $($p.ExitCode)"; Copy-Item .\creator_self_test.log .\run1_default.log
# 2. The old per-frame image path: does it crash where 1 did not?
$env:CREATOR_LOWRES_MODE = "image"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit: $($p.ExitCode)"; Copy-Item .\creator_self_test.log .\run2_old_image.log; Remove-Item Env:CREATOR_LOWRES_MODE
# 3. No thumbnails
$env:CREATOR_THUMBS = "0"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit: $($p.ExitCode)"; Copy-Item .\creator_self_test.log .\run3_no_thumbs.log; Remove-Item Env:CREATOR_THUMBS
# 4. Uploads and pictures never together
$env:CREATOR_SERIAL = "1"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit: $($p.ExitCode)"; Copy-Item .\creator_self_test.log .\run4_serial.log; Remove-Item Env:CREATOR_SERIAL
# 5. No low-res picture at all
$env:CREATOR_LOWRES = "0"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit: $($p.ExitCode)"; Copy-Item .\creator_self_test.log .\run5_no_lowres.log; Remove-Item Env:CREATOR_LOWRES
# 6. Gentle graphics (what the app switches to after a driver crash)
$env:CREATOR_GENTLE = "1"; $p = Start-Process .\character_creator.exe -PassThru -Wait; "exit: $($p.ExitCode)"; Copy-Item .\creator_self_test.log .\run6_gentle.log; Remove-Item Env:CREATOR_GENTLE
```

A crash can be rare, so repeat a run that passes with
`$env:CREATOR_SELF_TEST_ROUNDS = "5"` before trusting it. After each crash,
look for a new dump in `%LOCALAPPDATA%\CrashDumps`.

## Reading the log

Each phase gives one line with:
- its frames and fps;
- average and maximum build and raster times (ms), and frames slower than 50 ms;
- the preview's draw calls, vertex batches, textures and off-screen images per
  frame (images must be 0 unless `CREATOR_LOWRES_MODE=image`);
- textures uploaded vs reused, and the error count.

The `SUMMARY` lines give the totals for the whole run: average fps, raster
median/p95/max, longest gap between frames, uploads and errors. If no frame
comes for 3 s, the log says `WARNING: no frame` and the character is saved to
`recovery_character.json` in the app's storage folder (the
`character_creator` folder inside the app's support folder under
`%APPDATA%`).
