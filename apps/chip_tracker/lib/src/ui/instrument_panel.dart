// Instruments: which chip sound, volume / arpeggio / pitch / duty envelopes
// (drawn or typed, with loop and release points), drawn waves and samples.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../engine/voices.dart';
import '../model/song.dart';
import 'pattern_view.dart' show GridColors, monoFallback, monoFamily;
import 'song_panel.dart' show NumberStepper;

class InstrumentActions {
  const InstrumentActions({
    required this.pickWave,
    required this.pickSample,
    required this.save,
    required this.load,
  });
  final VoidCallback pickWave, pickSample, save, load;
}

class InstrumentPanel extends StatelessWidget {
  const InstrumentPanel({super.key, required this.c, required this.actions});

  final TrackerController c;
  final InstrumentActions actions;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.song;
        final m = c.machine;
        final theme = Theme.of(context);
        if (s.instruments.isEmpty) {
          return Center(
            child: FilledButton.icon(
              onPressed: () => c.addInstrument(),
              icon: const Icon(Icons.add),
              label: const Text('Add an instrument'),
            ),
          );
        }
        final idx = c.inst.clamp(0, s.instruments.length - 1);
        final inst = s.instruments[idx];
        final patch = m.hasPatch(inst.patch)
            ? inst.patch
            : m.channels.first.defaultPatch;
        final info = m.patch(patch);
        final shapes = m.shapeCount(patch);
        final waveBits = switch (m.id) {
          'scc' => 8,
          'pce' => 5,
          _ => 4,
        };
        final plays = [
          for (final ch in m.channels)
            if (ch.patches.contains(patch)) ch.name,
        ];
        void change(void Function(Instrument i) f) =>
            c.updateInstrument(idx, f);
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButton<int>(
                    value: idx,
                    isExpanded: true,
                    items: [
                      for (var i = 0; i < s.instruments.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            '${hex(i, 2)}  ${s.instruments[i].name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (i) {
                      if (i != null) c.setInstrument(i);
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'New instrument',
                  icon: const Icon(Icons.add),
                  onPressed: () => c.addInstrument(),
                ),
                IconButton(
                  tooltip: 'Duplicate',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () =>
                      c.addInstrument(inst.clone()..name = '${inst.name} 2'),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => c.removeInstrument(idx),
                ),
              ],
            ),
            _NameField(
              key: ValueKey('name$idx'),
              value: inst.name,
              onChanged: (v) => change((i) => i.name = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: ValueKey('patch$idx$patch'),
              initialValue: patch,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Chip sound',
                isDense: true,
              ),
              items: [
                for (final p in m.info.patches)
                  DropdownMenuItem(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) {
                if (v != null) change((i) => i.patch = v);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                [
                  'Plays on ${plays.isEmpty ? 'no channel' : plays.join(', ')}.',
                  ?info.note,
                ].join(' '),
                style: theme.textTheme.bodySmall,
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                _HoldToPlay(c: c),
                OutlinedButton.icon(
                  onPressed: actions.save,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save'),
                ),
                OutlinedButton.icon(
                  onPressed: actions.load,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Load'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            EnvelopeEditor(
              key: ValueKey('vol$idx'),
              label: 'Volume',
              env: inst.volume,
              min: 0,
              max: 15,
              hint: 'Empty = 15. "/" marks release, "|" the loop.',
              onChanged: (e) => change((i) => i.volume = e),
            ),
            EnvelopeEditor(
              key: ValueKey('arp$idx'),
              label: 'Arpeggio (semitones)',
              env: inst.arp,
              min: -24,
              max: 24,
              onChanged: (e) => change((i) => i.arp = e),
            ),
            EnvelopeEditor(
              key: ValueKey('pitch$idx'),
              label: 'Pitch (1/16 semitone)',
              env: inst.pitch,
              min: -64,
              max: 64,
              onChanged: (e) => change((i) => i.pitch = e),
            ),
            if (shapes > 1)
              EnvelopeEditor(
                key: ValueKey('duty$idx$patch'),
                label: info.shape ?? 'Duty / wave',
                env: inst.duty,
                min: 0,
                max: shapes - 1,
                describe: (v) => m.shapeLabel(patch, v),
                onChanged: (e) => change((i) => i.duty = e),
              ),
            if (m.takesWaves && m.isWavePatch(patch)) ...[
              const Divider(),
              Text('Drawn wave', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              if (inst.wave != null)
                SizedBox(
                  height: 56,
                  child: CustomPaint(
                    painter: _WavePainter(
                      waveSteps(inst.wave!.points, bits: waveBits),
                      (1 << waveBits) - 1,
                    ),
                    size: Size.infinite,
                  ),
                ),
              Text(
                inst.wave == null
                    ? 'Built-in wave (picked by the ${info.shape ?? 'shape'} '
                          'envelope). Use a Waveform Painter wave from the '
                          'Asset Locker instead:'
                    : '"${inst.wave!.name}" stored as 32 steps of '
                          '$waveBits bits.',
                style: theme.textTheme.bodySmall,
              ),
              Wrap(
                spacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: actions.pickWave,
                    icon: const Icon(Icons.waves, size: 18),
                    label: const Text('Pick wave'),
                  ),
                  if (inst.wave != null)
                    TextButton(
                      onPressed: () => change((i) => i.wave = null),
                      child: const Text('Use built-in'),
                    ),
                ],
              ),
            ],
            if (m.takesSamples) ...[
              const Divider(),
              Text(
                'Sample (${m.id == 'paula' ? 'Paula, 8-bit' : 'S-DSP, BRR-encoded'})',
                style: theme.textTheme.titleSmall,
              ),
              Text(
                inst.sample == null
                    ? 'No sample: the chip\'s own sound plays. Pick a WAV '
                          'from the Asset Locker.'
                    : '"${inst.sample!.name}", '
                          '${(inst.sample!.pcm.length / inst.sample!.rate).toStringAsFixed(2)} s',
                style: theme.textTheme.bodySmall,
              ),
              if (inst.sample != null)
                NumberStepper(
                  label: 'Root note',
                  value: inst.sample!.root,
                  min: minNote,
                  max: maxNote,
                  format: noteName,
                  onChanged: (v) =>
                      change((i) => i.sample = i.sample!.copyWith(root: v)),
                ),
              if (inst.sample != null && m.id == 'snes') ...[
                for (final (label, max, value, set)
                    in <
                      (String, int, int, SampleData Function(SampleData, int))
                    >[
                      (
                        'Attack rate',
                        15,
                        inst.sample!.attackRate,
                        (d, v) => d.copyWith(attackRate: v),
                      ),
                      (
                        'Decay rate',
                        7,
                        inst.sample!.decayRate,
                        (d, v) => d.copyWith(decayRate: v),
                      ),
                      (
                        'Sustain level',
                        7,
                        inst.sample!.sustainLevel,
                        (d, v) => d.copyWith(sustainLevel: v),
                      ),
                      (
                        'Sustain rate',
                        31,
                        inst.sample!.sustainRate,
                        (d, v) => d.copyWith(sustainRate: v),
                      ),
                    ])
                  NumberStepper(
                    label: label,
                    value: value,
                    min: 0,
                    max: max,
                    onChanged: (v) =>
                        change((i) => i.sample = set(i.sample!, v)),
                  ),
              ],
              Wrap(
                spacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: actions.pickSample,
                    icon: const Icon(Icons.graphic_eq, size: 18),
                    label: const Text('Pick WAV'),
                  ),
                  if (inst.sample != null) ...[
                    FilterChip(
                      label: const Text('Loop'),
                      selected: inst.sample!.loop >= 0,
                      onSelected: (on) => change(
                        (i) => i.sample = i.sample!.copyWith(loop: on ? 0 : -1),
                      ),
                    ),
                    if (m.id == 'snes')
                      FilterChip(
                        label: const Text('Echo'),
                        selected: inst.sample!.echo,
                        onSelected: (on) => change(
                          (i) => i.sample = i.sample!.copyWith(echo: on),
                        ),
                      ),
                    TextButton(
                      onPressed: () => change((i) => i.sample = null),
                      child: const Text('Remove'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _NameField extends StatefulWidget {
  const _NameField({super.key, required this.value, required this.onChanged});
  final String value;
  final void Function(String v) onChanged;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _ctl = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _ctl,
    decoration: const InputDecoration(labelText: 'Name', isDense: true),
    onSubmitted: widget.onChanged,
    onTapOutside: (_) {
      if (_ctl.text != widget.value) widget.onChanged(_ctl.text);
      FocusScope.of(context).unfocus();
    },
  );
}

class _HoldToPlay extends StatelessWidget {
  const _HoldToPlay({required this.c});
  final TrackerController c;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => c.preview((c.octave + 1) * 12),
    onPointerUp: (_) => c.previewOff(),
    onPointerCancel: (_) => c.previewOff(),
    child: FilledButton.tonalIcon(
      onPressed: () {},
      icon: const Icon(Icons.music_note, size: 18),
      label: Text('Hold: C-${c.octave}'),
    ),
  );
}

/// A drawable bar graph of an envelope, plus its text form.
class EnvelopeEditor extends StatefulWidget {
  const EnvelopeEditor({
    super.key,
    required this.label,
    required this.env,
    required this.min,
    required this.max,
    required this.onChanged,
    this.hint,
    this.describe,
  });

  final String label;
  final Envelope env;
  final int min, max;
  final String? hint;
  final String Function(int v)? describe;
  final void Function(Envelope e) onChanged;

  @override
  State<EnvelopeEditor> createState() => _EnvelopeEditorState();
}

class _EnvelopeEditorState extends State<EnvelopeEditor> {
  late final _ctl = TextEditingController(text: widget.env.toText());
  final _focus = FocusNode();
  Envelope? _drawing;
  int _last = -1;

  @override
  void didUpdateWidget(EnvelopeEditor old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _drawing == null) _ctl.text = widget.env.toText();
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Envelope get _env => _drawing ?? widget.env;

  void _draw(Offset p, Size size) {
    final e = (_drawing ??= widget.env.clone());
    if (e.values.isEmpty) {
      e.values.add(widget.max.clamp(widget.min, widget.max));
    }
    final n = e.values.length;
    final i = (p.dx / size.width * n).floor().clamp(0, n - 1);
    final t = 1 - (p.dy / size.height).clamp(0.0, 1.0);
    e.values[i] = (widget.min + t * (widget.max - widget.min)).round();
    _last = i;
    setState(() {});
  }

  void _end() {
    final e = _drawing;
    _drawing = null;
    if (e != null) widget.onChanged(e);
  }

  void _resize(int d) {
    final e = widget.env.clone();
    if (d > 0) {
      e.values.add(e.values.isEmpty ? widget.max : e.values.last);
    } else if (e.values.isNotEmpty) {
      e.values.removeLast();
      if (e.loop >= e.values.length) e.loop = -1;
      if (e.release >= e.values.length) e.release = -1;
    }
    widget.onChanged(e);
  }

  void _mark(bool loop) {
    final e = widget.env.clone();
    if (e.values.isEmpty) return;
    final at = _last < 0 || _last >= e.values.length
        ? e.values.length - 1
        : _last;
    if (loop) {
      e.loop = e.loop == at ? -1 : at;
    } else {
      e.release = e.release == at ? -1 : at;
    }
    widget.onChanged(e);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = _env;
    final sel = _last >= 0 && _last < e.values.length ? _last : -1;
    final shown = sel >= 0 ? sel : (e.values.isEmpty ? -1 : 0);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${widget.label}'
                  '${shown >= 0 && widget.describe != null ? ' · ${widget.describe!(e.values[shown])}' : ''}',
                  style: theme.textTheme.labelLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Shorter',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: e.values.isEmpty ? null : () => _resize(-1),
              ),
              Text('${e.values.length}'),
              IconButton(
                tooltip: 'Longer',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: e.values.length >= 64 ? null : () => _resize(1),
              ),
              IconButton(
                tooltip: 'Loop from the last touched step',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.repeat, size: 18),
                onPressed: e.values.isEmpty ? null : () => _mark(true),
              ),
              IconButton(
                tooltip: 'Release point at the last touched step',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.vertical_align_bottom, size: 18),
                onPressed: e.values.isEmpty ? null : () => _mark(false),
              ),
            ],
          ),
          SizedBox(
            height: 64,
            child: LayoutBuilder(
              builder: (context, box) {
                final size = Size(box.maxWidth, 64);
                return GestureDetector(
                  onPanDown: (d) => _draw(d.localPosition, size),
                  onPanUpdate: (d) => _draw(d.localPosition, size),
                  onPanEnd: (_) => _end(),
                  onPanCancel: _end,
                  child: CustomPaint(
                    size: size,
                    painter: _EnvPainter(e, widget.min, widget.max, sel),
                  ),
                );
              },
            ),
          ),
          TextField(
            controller: _ctl,
            focusNode: _focus,
            style: const TextStyle(
              fontFamily: monoFamily,
              fontFamilyFallback: monoFallback,
              fontSize: 13,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'e.g. 15 12 | 10 8 / 4 0',
              helperText: widget.hint,
            ),
            onSubmitted: (t) => widget.onChanged(
              Envelope.parse(t, min: widget.min, max: widget.max),
            ),
            onTapOutside: (_) {
              if (_focus.hasFocus) {
                widget.onChanged(
                  Envelope.parse(_ctl.text, min: widget.min, max: widget.max),
                );
                _focus.unfocus();
              }
            },
          ),
        ],
      ),
    );
  }
}

class _EnvPainter extends CustomPainter {
  _EnvPainter(this.e, this.min, this.max, this.sel);
  final Envelope e;
  final int min, max, sel;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = GridColors.bg;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
      bg,
    );
    final v = e.values;
    if (v.isEmpty) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Empty: tap to start drawing',
          style: TextStyle(
            color: GridColors.rowNum,
            fontSize: 12,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2),
      );
      return;
    }
    final w = size.width / v.length;
    final span = math.max(1, max - min);
    final zero = min < 0 ? size.height * (max / span) : size.height;
    for (var i = 0; i < v.length; i++) {
      final y = size.height * (1 - (v[i] - min) / span);
      final inLoop =
          e.loop >= 0 &&
          i >= e.loop &&
          (e.release < 0 || i <= e.release || e.loop > e.release);
      final paint = Paint()
        ..color = i == sel
            ? GridColors.cursor
            : (inLoop ? GridColors.fx : GridColors.inst);
      canvas.drawRect(
        Rect.fromLTRB(
          i * w + 1,
          math.min(y, zero),
          (i + 1) * w - 1,
          math.max(y, zero) + 1,
        ),
        paint,
      );
    }
    if (e.release >= 0) {
      final x = (e.release + 1) * w;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = GridColors.vol
          ..strokeWidth = 2,
      );
    }
    if (e.loop >= 0) {
      final x = e.loop * w;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = GridColors.fx
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_EnvPainter old) => true;
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.ram, this.top);
  final List<int> ram;
  final int top;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
      Paint()..color = GridColors.bg,
    );
    final w = size.width / ram.length;
    final p = Paint()..color = GridColors.scope;
    for (var i = 0; i < ram.length; i++) {
      final h = (ram[i] / top) * (size.height - 4);
      canvas.drawRect(
        Rect.fromLTWH(i * w + 0.5, size.height - 2 - h, w - 1, h + 1),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.ram != ram;
}
