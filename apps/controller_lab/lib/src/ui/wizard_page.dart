import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../layouts/layout.dart';
import '../layouts/standard.dart';
import '../layouts/wii_u_pro.dart';
import '../mapping/kinds.dart';
import '../mapping/mapping.dart';
import '../mapping/store.dart';
import '../mapping/wizard.dart';
import '../model/controls.dart';
import '../model/guess.dart';
import '../model/lab.dart';
import '../model/session.dart';
import 'pad_canvas.dart';

/// Makes an SDL mapping for one controller: pick what kind it is, then
/// press each button it asks for (Skip and Back allowed), then save it,
/// which gives it to SDL straight away.
class WizardPage extends StatefulWidget {
  const WizardPage({
    super.key,
    required this.lab,
    required this.deviceId,
    this.bodyColour = 'white',
  });

  final ControllerLab lab;
  final int deviceId;
  final String bodyColour;

  @override
  State<WizardPage> createState() => _WizardPageState();
}

class _WizardPageState extends State<WizardPage> {
  MappingWizard? _wiz;
  SavedMapping? _saved;
  String? _problem;
  final Map<PadKind, (ControllerLayout, ControllerInfo, TestSession)?>
  _drawings = {};

  ControllerLab get lab => widget.lab;

  @override
  void initState() {
    super.initState();
    lab.frame.addListener(_onFrame);
  }

  @override
  void dispose() {
    lab.frame.removeListener(_onFrame);
    super.dispose();
  }

  void _onFrame() {
    final w = _wiz, d = lab.byId(widget.deviceId);
    if (w == null || d == null || _saved != null) return;
    if (w.feed(d.state)) setState(() {});
  }

  void _start(PadDevice d, PadKind kind) {
    setState(() {
      _saved = null;
      _problem = null;
      _wiz = MappingWizard(
        kind: kind,
        guid: d.info.guid.toLowerCase(),
        name: d.info.name,
        platform: sdlPlatform(),
      )..begin(d.state);
    });
  }

  void _save(PadDevice d) {
    final w = _wiz!;
    final old = lab.savedFor(d.info);
    final m = SavedMapping(
      w.mapping(),
      kind: w.kind,
      // SDL's own mapping (not one of ours) means SDL knows this pad.
      sdlKnown: old?.sdlKnown ?? d.info.isGamepad,
    );
    final ok = lab.saveMapping(m);
    setState(() {
      _saved = m;
      _problem = ok ? null : 'SDL refused it: ${lab.backend.title}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: lab,
      builder: (context, _) {
        final d = lab.byId(widget.deviceId);
        return Scaffold(
          appBar: AppBar(
            title: Text(
              d == null ? 'Map buttons' : 'Map ${d.info.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: SafeArea(
            child: d == null
                ? const Center(child: Text('That controller went away.'))
                : _wiz == null
                ? _KindPicker(
                    suggested: PadKind.guess(d.info),
                    onPick: (k) => _start(d, k),
                  )
                : _wizard(context, d, _wiz!),
          ),
        );
      },
    );
  }

  /// A drawing to point at, when this kind of pad has one.
  (ControllerLayout, ControllerInfo, TestSession)? _drawing(
    PadKind kind,
    ControllerInfo info,
  ) => _drawings.putIfAbsent(kind, () {
    if (kind == PadKind.nintendo && isWiiUPro(info)) {
      const l = WiiUProLayout();
      return (l, info, TestSession(l, info));
    }
    final type = switch (kind) {
      PadKind.modern => GamepadType.standard,
      PadKind.nintendo => GamepadType.switchPro,
      PadKind.playstation => GamepadType.ps5,
      _ => null,
    };
    if (type == null) return null;
    final fake = ControllerInfo(
      id: info.id,
      name: info.name,
      source: info.source,
      isGamepad: true,
      gamepadType: type,
      hasButtons: GButton.values.take(15).toSet(),
      hasAxes: GAxis.values.toSet(),
    );
    const l = StandardPadLayout();
    return (l, fake, TestSession(l, fake));
  });

  /// The pad at rest with just [step]'s control "pressed", so the
  /// drawing lights the one to press.
  static PadState _pointAt(MapStep? step) {
    final s = PadState();
    if (step == null) return s;
    final b = step.button;
    if (b != null) s.setButton(b, true);
    final a = step.axis;
    if (a != null) {
      s.setAxis(a, switch (step.kind) {
        StepKind.trigger => 32767,
        StepKind.stickX => 30000,
        StepKind.stickY => -30000,
        StepKind.button => step.field.startsWith('-') ? -30000 : 30000,
      });
    }
    return s;
  }

  Widget _wizard(BuildContext context, PadDevice d, MappingWizard w) {
    final drawing = _drawing(w.kind, d.info);
    final panel = w.done ? _donePanel(context, d, w) : _stepPanel(context, w);
    return LayoutBuilder(
      builder: (context, c) {
        Widget? pic;
        if (drawing != null && !w.done) {
          final (layout, info, session) = drawing;
          pic = PadCanvas(
            layout: layout,
            info: info,
            state: _pointAt(w.step),
            session: session,
            repaint: lab.frame,
            palette: padPalette(context, variant: widget.bodyColour),
          );
        }
        final side =
            pic != null && c.maxWidth >= 420 && c.maxWidth > c.maxHeight * 1.1;
        if (side) {
          final width = (c.maxWidth * 0.5).clamp(220.0, 380.0);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Center(child: pic),
                ),
              ),
              SizedBox(
                width: width,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(4, 8, 12, 12),
                  child: panel,
                ),
              ),
            ],
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pic != null)
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: c.maxHeight * 0.4),
                      child: Center(heightFactor: 1, child: pic),
                    ),
                  panel,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _stepPanel(BuildContext context, MappingWizard w) {
    final theme = Theme.of(context);
    final st = w.step!;
    final status = w.waitingForRelease ? 'Let go…' : w.message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${w.kind.title} · step ${w.index + 1} of ${w.steps.length}',
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: w.index / w.steps.length),
        const SizedBox(height: 10),
        Text(st.prompt, style: theme.textTheme.headlineSmall),
        if (st.hint.isNotEmpty)
          Text(st.hint, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 6),
        SizedBox(
          height: 20,
          child: Text(
            status ?? 'Waiting…',
            style: theme.textTheme.bodySmall?.copyWith(
              color: status != null && status.startsWith('Already')
                  ? theme.colorScheme.error
                  : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              style: _compact,
              onPressed: w.index == 0 ? null : () => setState(w.back),
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Back'),
            ),
            FilledButton.tonalIcon(
              style: _compact,
              onPressed: () => setState(w.skip),
              icon: const Icon(Icons.skip_next, size: 18),
              label: const Text('Skip'),
            ),
            TextButton(
              style: _compact,
              onPressed: () => setState(() => _wiz = null),
              child: const Text('Other kind'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _BoundChips(w: w),
      ],
    );
  }

  Widget _donePanel(BuildContext context, PadDevice d, MappingWizard w) {
    final theme = Theme.of(context);
    final line = w.mapping().line;
    final n = w.bound.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _saved != null
              ? (_problem ?? 'Saved, and SDL uses it now')
              : n == 0
              ? 'Nothing was pressed'
              : 'Done: $n of ${w.steps.length} bound',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          _saved != null
              ? 'The test page shows the new mapping. It is in Saved '
                    'mappings and goes to SDL every time Controller Lab '
                    'starts; Exports hands it to the PC XMB, RetroArch, '
                    'PCSX2 and DuckStation.'
              : 'The SDL mapping for this controller (${w.kind.title} '
                    'layout):',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(line, style: monoStyle(12)),
        ),
        const SizedBox(height: 8),
        _BoundChips(w: w),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (_saved == null)
              FilledButton.icon(
                onPressed: n == 0 ? null : () => _save(d),
                icon: const Icon(Icons.save_alt, size: 18),
                label: const Text('Save and use'),
              )
            else
              FilledButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.sports_esports, size: 18),
                label: const Text('Back to the test'),
              ),
            OutlinedButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: line)),
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy'),
            ),
            if (_saved == null)
              TextButton(
                onPressed: () => setState(w.back),
                child: const Text('Back'),
              ),
            TextButton(
              onPressed: () => _start(d, w.kind),
              child: const Text('Start over'),
            ),
          ],
        ),
      ],
    );
  }
}

const _compact = ButtonStyle(
  visualDensity: VisualDensity.compact,
  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
);

/// What has been bound so far ("A → b1").
class _BoundChips extends StatelessWidget {
  const _BoundChips({required this.w});
  final MappingWizard w;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final c in w.bound)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF2E9E4F).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${c.step.name}${c.step.kind == StepKind.stickX
                  ? ' →'
                  : c.step.kind == StepKind.stickY
                  ? ' ↑'
                  : ''} = ${c.input.label}',
              style: TextStyle(fontSize: 12, color: cs.onSurface),
            ),
          ),
      ],
    );
  }
}

/// Step 0: what kind of controller is it?
class _KindPicker extends StatelessWidget {
  const _KindPicker({required this.suggested, required this.onPick});

  final PadKind suggested;
  final void Function(PadKind) onPick;

  @override
  Widget build(BuildContext context) {
    final kinds = [suggested, ...PadKind.values.where((k) => k != suggested)];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'What kind of controller is it? Then press each button it '
                'asks for, with its own name; Skip what it hasn\'t got. '
                'Let go of everything before you pick.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            for (final (i, k) in kinds.indexed)
              ListTile(
                autofocus: i == 0,
                leading: Icon(
                  i == 0 ? Icons.star_outline : Icons.sports_esports_outlined,
                ),
                title: Text(i == 0 ? '${k.title} (suggested)' : k.title),
                subtitle: Text(k.subtitle),
                onTap: () => onPick(k),
              ),
          ],
        ),
      ),
    );
  }
}
