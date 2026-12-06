# Sub-pixel art (inspiration notes)

Source: the video "Smaller Than Pixel Art: Sub-Pixel Art" (YouTube id
`SlS3FOmKUbE`, 6 min 10 s). These are our own notes, not a transcript. The
speech was transcribed locally, and the picture was checked frame by frame.
Timestamps are m:ss in the video. The video's own on-screen corrections are
folded in below.

The diagrams in `sub_pixel_art/` are our own drawings, made with
`packages/pixel_kit` by `tool/icons/bin/sub_pixel_diagrams.dart` (run it
from the repo root: `dart run tool/icons/bin/sub_pixel_diagrams.dart`). No
frames from the video are kept in the repo.

## The big idea (0:00 - 2:05)

A pixel is not the smallest thing a screen can light. On an ordinary LCD or
CRT each pixel is three thin glowing boxes side by side: a red one, a green
one and a blue one (the "RGB stripe" layout, the most common). Those are
sub-pixels. Sub-pixel art draws a picture by switching individual boxes on
and off instead of whole pixels, so the picture has three times the screen's
horizontal resolution, as long as you give up colour (the picture is
effectively one colour channel per column).

What the video shows (0:00 - 1:00): the opening is a tiny walking robot and an
atom-like logo drawn in dotted RGB columns; a man at an old beige computer
running a paint program; a pixel-art magnifying glass over a screen with a
speech balloon ("what I'm talking about") that reveals the stripe grid; a
"Retina display" monitor captioned "look ma, no pixels", where you can no
longer see individual pixels; then one red box on black, then a red, green and
blue box side by side with a swatch labelled "perceived colour" (purple) for
red plus blue.

## Why it works: colour is light added together (0:50 - 1:40)

- Red, green and blue light entering the eye in different amounts is
  perceived as any colour. Your screen mixes the boxes for you.
- Colours with no place in the rainbow, like magenta (red plus blue light),
  exist only in the brain. Frame at about 1:04 shows a rainbow of bars next
  to this story. The on-screen correction at 1:25, "Well... all colors do...",
  says that every colour is a brain construct, not only magenta.
- Other sub-pixel layouts exist (the video's frames show round dots in a
  staggered pattern, and tall vertical stripes), but the repeating RGB stripe is
  the common one and the only one the trick uses.

## How to draw on sub-pixels (2:05 - 2:55)

To light a box, colour the pixel that contains it. Left box: make the pixel
red. Middle box: green. Right box: blue. Several boxes at once: add the
lights, so left plus middle is yellow, middle plus right is cyan, left plus
right is magenta, all three is white, none is black. The on-screen correction
at 2:33, "Oops. Red should be just the left box.", fixes a slip where red was
drawn as more than the left box in the diagram.

Our diagram `sub_pixel_art/01_pixel_colour_to_boxes.png`: a row of eight
whole-pixel swatches (red, green, blue, yellow, cyan, magenta, white, black),
each with its three tall boxes underneath; a box is bright when its colour is
in the swatch and dim when not.

## Converting any picture (2:30 - 4:10)

The video does it in Nuke (node graph, automatic) and shows the idea by hand
in Photoshop. Recipe:

1. Make a pattern of RGB stripes (columns red, green, blue, repeating).
2. Take the source picture and squash it to a third of its height (so that,
   after the widening below, the proportions come out right; the boxes are
   about three times taller than wide).
3. Reduce it to 1 bit (black and white); dithering is allowed. The on-screen
   correction at 3:16, "It doesn't need to be 1-bit. Greyscale works as well.",
   says a greyscale picture also works, because each box can be partly lit.
4. Multiply the picture with the stripe pattern, so a white pixel in a red
   column is a lit red box, and so on.
5. Fold the columns: take every lit red column, copy it right twice; green
   copied left and right; blue copied left twice; merge them with a "screen"
   (add) blend on a black background. Now each real pixel contains the colour
   made by its three boxes. (Selection tip: magic wand with anti-aliasing and
   contiguous both off.)
6. Resize the width to one third. At 1x on a screen with RGB stripes this
   shows the picture at triple horizontal resolution.

Looked at enlarged, the result looks like noisy colour confetti; the video
says it only looks odd because spatial information is carried as colour. At
1x scale it reads as a clear face.

Frames seen in this part: the Nuke node graph; Photoshop with the stripe
pattern and a colour picker (a red and a green pixel placed side by side); a
black and white photo of the narrator's face; the "indexed colour" dialog
(1-bit); the squashed face in green/blue/red dots; a layers panel with
"Screen" blend; the final colourful, high-contrast portrait; and a sharp
greyscale-looking sub-pixel portrait. Our diagram
`sub_pixel_art/02_one_bit_picture_to_pixels.png` shows the same steps in
miniature: top, a 24 by 9 one-bit ring; middle, the same picture folded into
8 by 9 ordinary pixels (a pixel's red/green/blue comes from its three bits);
bottom, the original bits tinted by the box they belong to.

An animated example is also shown (4:10 on): moving a sub-pixel picture left
or right by one box changes all its colours, because the colour is the
position. Fun fact from the video: the Apple II's colour works in roughly this
way (colour comes from where bits fall within the pixel clock).

## Hidden messages (5:25 - 5:50)

Text drawn on sub-pixels looks like a strip of random-looking coloured blocks
at normal viewing. To read it: view at 1x, photograph the screen, desaturate
the photo, and squash it vertically. The text becomes legible ("HIDDEN
MESSAGE" in a dotted, wide pixel font). The video has not seen anyone use this
for hiding text in images, but it is a plausible steganography trick: the
message survives as brightness, not as colour.

Frames: a thin box with its dotted outline, then a strip of multicoloured blocks
(the hidden message as colour), then the decoded "HIDDEN MESSAGE". Our diagram
`sub_pixel_art/03_hidden_message.png`: top, seven coloured pixels by five rows
that look like confetti; bottom, the same data read as 21 columns of
sub-pixels, spelling HELLO in white.

## Where sub-pixels matter in real life (4:35 - 5:25)

- Font smoothing (ClearType-like): black text on white is subtly coloured at
  the edges. Colour is used to anti-alias letters and to nudge where a stroke
  seems to sit by a third of a pixel. The frame zooms into "subtle colour to
  it. If we zoom in" and the letters show orange and blue fringes.
- Camera sensors: single-chip sensors use a mosaic (Bayer: rows of red/green
  then green/blue) rather than stripes, so each photosite sees one colour and
  the other two are interpolated: "debayering" or "demosaicing". The frames
  show a camera body with its sensor, a hen photographed through a coloured
  mosaic, then the word title card. Our diagram
  `sub_pixel_art/04_stripes_vs_bayer.png`: left, RGB stripes (six columns);
  right, the Bayer mosaic (red/green over green/blue).

## Verdict from the video (4:35)

Not much practical point; the author just had not seen drawings made
exclusively at the sub-pixel level. Invitation: try it and show him.

## Ideas for our apps

- **Pixel Forge** (`pixel_kit`): a "Sub-pixel" mode: draw on a canvas three
  times as wide in one bit or grey, and the flattened output folds the three
  columns into the red, green and blue of one pixel (the recipe above is a few
  lines on `Uint32List`; the diagram script already does it). Preview toggle
  between "pixels you stored" and "what the screen shows". Export as
  a sub-pixel PNG plus the wide 1-bit sprite.
- **Chip Cam / video_kit effects**: an LCD/CRT "stripe mask" effect that shows
  the actual RGB boxes (and a Bayer mask view for the camera-sensor idea,
  with a demosaic comparison); sub-pixel resample of a camera frame to 3x
  horizontal detail with the colour fringes, as real ClearType-like text
  rendering. Keep it faithful to hardware (the repo's rule for effects),
  including that a real CRT's mask is a triad, not stripes.
- **CRT TV** (`crt_tv`): optional phosphor mask skins (stripe, dot, slot) so
  close-up views show the boxes; a "magnifier" overlay to peek at the triads.
- **Comic Maker**: a "hidden message" SFX or secret panel that only reads
  when desaturated and squashed; a sub-pixel lettering font for wide
  titles; screen-tone style using stripe multiply.
- **Hidden message tool** (new small app or Pixel Forge feature): type text,
  encode into the sub-pixel columns of any picture or noise, with a decoder
  that desaturates and squashes a photo of the screen. A puzzle or
  scavenger-hunt idea for the other apps' about pages or save icons.
- **Character Creator / Puppet Stage looks**: a "sub-pixel" film look for
  the PS1/N64 pictures: horizontal triple-resolution dither with a colour
  fringe, as an option beside the CRT filter.
- **Icons** (`tool/icons`): an easter egg: each app's 16x16 icon holding a
  hidden sub-pixel message (name or version) decodable in Pixel Forge.
- **Texture Capture / Photo Quilt**: the stripe-multiply and dithering step is
  a ready-made stylisation; the greyscale variant (not only 1-bit) gives
  smoother images.
- **Colour theory aside**: our Palette tools could show a colour's
  "sub-pixel recipe" (which boxes are lit), a nice learning panel.
