# Session handoff (2026-12-02)

The old Flutter session (session_01TQrqJjfW5bSZtcDyVyGfYT) was linked to the
owner's computer, which permanently locked it to messages from the owner's own
devices, so other sessions (Game Prototypes) could not message it. This new
session takes over so the sessions can message each other directly. Read
CLAUDE.md first: it holds every standing rule. Also read ROADMAP.md.

## Owner's working rules (also in CLAUDE.md)
- Ask before building anything new: describe the plan, wait for yes. Picking an
  option that describes the work counts as approval.
- Concise replies; give download links when builds are ready. Owner works from
  the phone: never need desktop steps or approval cards.
- Don't say something "hasn't been tested on a device". When real testing is
  needed, ask "are you at your computer?" and set a reminder (send_later).
- Push only to branch ccr-0136a9d4-eizpkd. No PRs unless asked. Commit messages
  end with the Co-Authored-By / Claude-Session lines the harness gives.
- Fable model agents: allowed for the hardest art/animation work (owner
  approved it for characters and dances); otherwise prefer cheaper agents.
- Never stash or reset the working tree while agents run.
- Never link this session to the owner's computer (request_computer_folder /
  trust prompts): that is what locked the old session.

## Current work: the sellable music video maker
The owner wants to sell a PS1-style music video maker (built later on Puppet
Stage's `lib/src/mv` pipeline). Characters came first:
- `packages/character_kit/lib/facet.dart` (`lib/src/facet/`): Fable's faceted
  PS1-style base. Juno is APPROVED (owner's favourite; don't change her look).
  Kei and Bo are "getting there". 25 FacetFace faces + emotion system
  (FaceState parts, 50 Moods on a wheel, blends, setMood with intensity, lip
  sync), character creator scaffolding (parts registry, CharacterDesign JSON v2,
  validation, randomiser). Sheets: apps/puppet_stage/tool/base_set_sheet_test.dart,
  creator_sheet_test.dart. The older `character_kit` tube characters are the
  rejected first attempt (kept, unused).
- Owner's rules: approved characters get the full emotion range; for new
  clothes/hair/accessories ASK the owner for reference pictures first.
- Animations (apps/puppet_stage/lib/src/moves_more.dart, moves_dance*.dart):
  walk, run, hop, jumpBig/jumpBigForward (jumpTimings), idle, idleLong, fidget,
  pushUp, angryFists, sadKneel (falls to knees, looks up, collapses to hands),
  selectIdle, and 20 hip hop dance steps from video motion capture
  (tool/MOCAP.md, tool/mocap/: MediaPipe pose tracking on the owner's reference
  videos, retargeted, self-collision cleanup + test). Owner: "really great".
  Juno clip renderer: tool/juno_clips_test.dart (GIFs).
- Open items: angry face could shout; crossfades between arbitrary steps slide
  feet and aren't collision-checked; Happy Feet weakest step (better video
  would help).

## In progress when handed off
- glTF export of Juno, Kei, Bo for Game Prototypes (three.js game, repo
  westonuchiha-code/Game-prototypes, session_01TQrqJiUsqd4eZGJ6atmjcy): .glb
  per character in PS1 and clean versions, all moves as named clips (extras:
  loop, BPM, jump timings), face/mood PNGs + faces.json, README, into
  `exports/characters/`. The old session is finishing this and will push it.
  When it's pushed, message Game Prototypes with the path and answer its
  questions directly (send_message to its session id).

## Other open threads
- Owner-dependent: Wii U Pro PC test, installing the new XMB, PC session's
  to-do for Controller Lab in the XMB Settings.
- Roadmap ideas: atmospheric glitch game (with Game Prototypes), 3D Internet
  City (back shelf).
