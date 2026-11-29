// Touch editing: big step / move / clear buttons, a piano for the note
// column and a hex (or effect letter) keypad for the other columns.
import 'package:audio_kit/audio_kit.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../model/song.dart';

class EditPad extends StatefulWidget {
  const EditPad({
    super.key,
    required this.c,
    this.pianoHeight = 96,
    this.buttonHeight = 40,
    this.octaves = 2,
  });

  final TrackerController c;
  final double pianoHeight, buttonHeight;
  final int octaves;

  @override
  State<EditPad> createState() => _EditPadState();
}

class _EditPadState extends State<EditPad> {
  final _down = <int>{};

  TrackerController get c => widget.c;

  Widget _btn(
    IconData? icon,
    String? label,
    String tip,
    VoidCallback onTap, {
    bool on = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Tooltip(
          message: tip,
          child: Material(
            color: on
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onTap,
              child: Center(
                child: icon != null
                    ? Icon(icon, size: 20)
                    : FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            label!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                              fontFamilyFallback: [
                                'Consolas',
                                'Courier New',
                                'DejaVu Sans Mono',
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keypad() {
    if (c.col == Col.fx) {
      return Column(
        children: [
          for (final line in [
            effectLetters.substring(0, 6),
            effectLetters.substring(6),
          ])
            Expanded(
              child: Row(
                children: [
                  for (final l in line.split(''))
                    _btn(null, l, effectHelp[l] ?? l, () => c.enterFx(l)),
                ],
              ),
            ),
        ],
      );
    }
    return Column(
      children: [
        for (var line = 0; line < 2; line++)
          Expanded(
            child: Row(
              children: [
                for (var d = line * 8; d < line * 8 + 8; d++)
                  _btn(null, hex(d, 1), 'Enter $d', () => c.enterHex(d)),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: widget.buttonHeight,
            child: Row(
              children: [
                _btn(Icons.keyboard_arrow_up, null, 'Up', () => c.moveRow(-1)),
                _btn(
                  Icons.keyboard_arrow_down,
                  null,
                  'Down',
                  () => c.moveRow(1),
                ),
                _btn(Icons.chevron_left, null, 'Left', () => c.moveCol(-1)),
                _btn(Icons.chevron_right, null, 'Right', () => c.moveCol(1)),
                _btn(Icons.backspace_outlined, null, 'Clear', c.clear),
                _btn(null, '===', 'Note release', c.enterOff),
                _btn(null, '---', 'Note cut', c.enterCut),
                _btn(
                  null,
                  'Oct−',
                  'Octave down (now ${c.octave})',
                  () => c.setOctave(c.octave - 1),
                ),
                _btn(
                  null,
                  'Oct+',
                  'Octave up (now ${c.octave})',
                  () => c.setOctave(c.octave + 1),
                ),
              ],
            ),
          ),
          SizedBox(
            height: widget.pianoHeight,
            child: c.col == Col.note
                ? PianoKeyboard(
                    baseNote: (c.octave + 1) * 12,
                    octaves: widget.octaves,
                    repaint: c,
                    isDown: _down.contains,
                    onNoteOn: (n) {
                      _down.add(n);
                      if (c.editMode && !c.playing) {
                        c.enterNote(n);
                      } else {
                        c.preview(n);
                      }
                    },
                    onNoteOff: (n) {
                      _down.remove(n);
                      c.previewOff();
                    },
                  )
                : _keypad(),
          ),
        ],
      ),
    );
  }
}
