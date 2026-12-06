# Controller-first UI: research and plan (TODO item 1)

The owner plays on a 4K TV with a controller only. Status: built
(2026-12-06); "What was built" at the end says how it differs from the plan.

## What the guidelines agree on

- **Two levels of navigation.** Shoulder buttons switch the top-level menus;
  the d-pad moves within one. Never make the player step through every
  element one at a time. (Android game-controller practices; Crusader Kings
  III's console UI dropped its virtual mouse for exactly this.)
- **Only four directions, select and back.** Everything must work with the
  d-pad, A and B. (Samsung TV, Xbox accessibility guidelines.)
- **Big text, low density.** Text is read from about 3 m away. Fewer, larger
  things on screen; move rarely used features into menus you open
  ("progressive disclosure"). (Android TV, Fire TV, Roblox console.)
- **Safe area.** Keep focused items and text inside the inner 90 % of the
  screen (about 5 % margin on every side).
- **One clear focus.** You can look away and back and still see where you are.
- **One prompt bar at the bottom** that shows what the buttons do right now,
  using the same buttons everywhere. (Android, Xbox guidelines.) It is part
  of the layout, not a "hint helper", and it stays as it is.
- **Text scaling.** Xbox asks that text can be enlarged up to 200 % without
  losing anything.

## What's wrong now (TV screenshot, tv_pad_body)

- Labels are tiny: the category names under the icons, the page tabs and the
  prompt bar are a small pixel font that's hard to read on a TV.
- About a dozen small buttons the controller can't reach, or reaches only by
  stepping over others:
  - top bar: Character/Ride switch, name box, undo, redo, save, open, menu;
  - on the preview: the "PS1" and "DARK" chips;
  - the column of five camera buttons on the right edge.
- The rows are fine as a structure (one per setting, left/right to change),
  but their text is small for a TV.

## The plan

1. **Nothing on screen the controller can't reach.** Remove the small buttons
   from the screen, and give each one a home:
   - **Start menu** (big list): Save, Open, Export, Name, Undo/Redo,
     Character/Ride, Look (PS1/Clean), Background (Dark/Light), Settings, Help.
   - **A button of its own** for what's used often:
     - X: Randomise (as now).
     - Y: Camera shot (cycles the five shots on the right edge).
     - **View/Select: PS1 ↔ Clean**, remembered between runs.
2. **Big, readable text.** One clear sans-serif font for everything you read
   (labels, values, prompts); the pixel font only for the title and the
   character's name. TV sizes at 1080p: values about 32 px, labels about
   28 px, prompts about 26 px; category labels under their icons at the same
   size.
3. **Fewer, bigger rows.** Each row about twice as tall, with the value big
   and centred. A page shows what fits; the d-pad scrolls.
4. **Two levels, as the guidelines say.** LT/RT for categories and LB/RB for
   pages stay (they match). The bars get bigger, and the current one is
   clearly marked.
5. **Safe area.** Everything moves at least 5 % in from the edges on TVs.
6. **Phone and Retroid keep working.** Touch can still tap anything, and the
   small screens use the same layout scaled down.

Order of work: 1 (strip and re-home the buttons), then 2 and 3 (sizes),
then 4 and 5. Screenshots at each step.

## What was built (2026-12-06)

- **One canvas, drawn to fit** (`lib/src/ui_scale.dart`): the whole app,
  dialogs included, is laid out about 720 high and drawn larger on anything
  bigger, so 1080p and 4K look the same whatever Windows' scaling is. Text
  at 1080p: values 33 px, labels 28 px, tabs and prompts 28 px. Settings and
  the menu have **Text size** (Normal, Large, Larger, Largest).
- **No buttons on screen with a controller** (`lib/src/chrome.dart`, the
  frame both the character and the ride use). The title bar, the PS1 / DARK
  chips and the camera column are gone. Fingers and the mouse get three big
  ones: MENU, the page's SHUFFLE and the next camera view (fingers also Undo
  on the preview); tapping the name plate renames; the prompts can be
  clicked.
- **The Start menu** (`lib/src/menu.dart`) is four pages flipped with
  LB/RB: Character (Resume, Undo, Redo, Name, Randomise everything, Make a
  ride; now the Ride and Weapon Creators), Save (Save, My saves, Asset
  Locker, the two exports), View (Look,
  Backdrop, Camera, Text size, Moves and poses), More (Controls, Settings,
  About). Look, Backdrop, Camera and Text size change on the spot with left
  and right; on a big screen the menu covers only the options, so the
  preview shows the change.
- **Fonts**: Barlow for everything read; the pixel font only for the name
  plate and the MENU / CONTROLS / MY SAVES titles.
- **Prompts**: one row; the bumpers and triggers are drawn on the tabs they
  flip, the sticks are in Controls. It is drawn smaller rather than cut off
  where it doesn't fit (the Retroid).
- **Y stays camera mode**, not "next shot" as planned: the Retroid has no
  sticks and needs it to turn the model. A steps through the shots there
  (the shot's name shows over the preview) and the shots are in the menu.
- **Safe area**: 4 % at the sides, 3 % top and bottom.

- **My saves and the Locker picker**: full-screen tabs the bumpers flip
  (Characters, Rides, Asset Locker); A loads, X deletes, B closes. The
  small bins and Close are only drawn for touch and the mouse.
- **Paint page**: with a controller there is nothing to press on the page;
  the tool in hand is shown, and Y opens a Tools menu of four pages (Tools,
  the tool's settings, Colours, Picture). Touch and mouse get finger-sized
  buttons.
- **On-screen keyboard**: a hardware keyboard types into it; Backspace only
  rubs out a letter (it never closes), Esc cancels, Enter is Done. The
  prompts wrap onto a second line on the Retroid instead of being cut off.
- **Colour mixer**: the colour being mixed sits in the heading, so the three
  sliders and both buttons fit without scrolling on a TV (three sliders show
  on the Retroid).

## Sources

- [Android: game controller recommended practices](https://developer.android.com/games/sdk/game-controller/recommended-practices)
- [Android TV: design for TV](https://developer.android.com/design/ui/tv/guides/foundations/design-for-tv)
- [Amazon Fire TV: design and UX guidelines](https://developer.amazon.com/docs/fire-tv/design-and-user-experience-guidelines.html)
- [Microsoft: designing for Xbox and TV](https://learn.microsoft.com/windows/apps/design/devices/designing-for-tv)
- [Xbox Accessibility Guideline 101: text display](https://devdocs.xbox.com/gaming/accessibility/xbox-accessibility-guidelines/101)
- [Roblox: console guidelines](https://create.roblox.com/docs/production/publishing/console-guidelines)
- [Crusader Kings III console dev diary: UI/UX and controls](https://www.paradoxinteractive.com/games/crusader-kings-iii/news/ck3-console-dev-diary-3-uiux-and-controls)
- [Samsung Smart TV design](https://developer.samsung.com/smarttv/design/overview.html)
- [Smashing Magazine: designing for TV](https://smashingmagazine.com/2025/09/designing-tv-principles-patterns-practical-guidance/)
