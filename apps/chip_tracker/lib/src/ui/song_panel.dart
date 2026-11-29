// Song settings (machine, timing, pattern length) and the order list.
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../model/machines.dart';
import '../model/song.dart';
import 'pattern_view.dart' show monoFallback, monoFamily;

class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 255,
    this.format,
    this.bigStep,
  });

  final String label;
  final int value, min, max;
  final int? bigStep;
  final void Function(int v) onChanged;
  final String Function(int v)? format;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
        if (bigStep != null)
          IconButton(
            tooltip: '$label −$bigStep',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.keyboard_double_arrow_left, size: 18),
            onPressed: value > min
                ? () => onChanged((value - bigStep!).clamp(min, max))
                : null,
          ),
        IconButton(
          tooltip: '$label −1',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove, size: 18),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 44,
          child: Text(
            format?.call(value) ?? '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: monoFamily,
              fontFamilyFallback: monoFallback,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          tooltip: '$label +1',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add, size: 18),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
        if (bigStep != null)
          IconButton(
            tooltip: '$label +$bigStep',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.keyboard_double_arrow_right, size: 18),
            onPressed: value < max
                ? () => onChanged((value + bigStep!).clamp(min, max))
                : null,
          ),
      ],
    );
  }
}

class SongPanel extends StatelessWidget {
  const SongPanel({super.key, required this.c, required this.onRename});

  final TrackerController c;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.song;
        final m = c.machine;
        final theme = Theme.of(context);
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.name, overflow: TextOverflow.ellipsis),
              subtitle: Text(s.author.isEmpty ? 'No author' : s.author),
              trailing: IconButton(
                tooltip: 'Rename',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onRename,
              ),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(m.id),
              initialValue: m.id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Machine',
                isDense: true,
              ),
              items: [
                for (final x in machines)
                  DropdownMenuItem(
                    value: x.id,
                    child: Text(
                      '${x.name} · ${x.channels.length} ch',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (id) {
                if (id != null) c.setMachine(id);
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                '${m.info.chip}\n'
                '${m.channels.map((ch) => ch.name).join(' · ')}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            SegmentedButton<Region>(
              segments: [
                for (final r in Region.values)
                  ButtonSegment(
                    value: r,
                    label: Text(switch (r) {
                      Region.native => '${m.fps(r).toStringAsFixed(2)} Hz',
                      Region.ntsc => 'NTSC',
                      Region.pal => 'PAL',
                      Region.timer => 'Timer',
                    }),
                  ),
              ],
              selected: {s.region},
              showSelectedIcon: false,
              onSelectionChanged: (v) => c.setSongValues(region: v.first),
            ),
            if (s.region == Region.timer)
              NumberStepper(
                label: 'Timer rate (Hz)',
                value: s.timerHz.round(),
                min: Song.minTimerHz.toInt(),
                max: Song.maxTimerHz.toInt(),
                bigStep: 10,
                onChanged: (v) => c.setSongValues(timerHz: v.toDouble()),
              ),
            const SizedBox(height: 8),
            NumberStepper(
              label: 'Speed (frames/row)',
              value: s.speed,
              min: 1,
              max: 31,
              onChanged: (v) => c.setSongValues(speed: v),
            ),
            NumberStepper(
              label: 'Tempo',
              value: s.tempo,
              min: 32,
              max: 255,
              bigStep: 10,
              onChanged: (v) => c.setSongValues(tempo: v),
            ),
            NumberStepper(
              label: 'Swing (%)',
              value: s.swing,
              min: Song.minSwing,
              max: Song.maxSwing,
              onChanged: (v) => c.setSongValues(swing: v),
            ),
            Text(
              '≈ ${c.bpm.toStringAsFixed(0)} BPM at ${s.highlight} rows a beat',
              style: theme.textTheme.bodySmall,
            ),
            NumberStepper(
              label: 'Pattern rows',
              value: c.pattern.length,
              min: 1,
              max: 256,
              bigStep: 16,
              onChanged: c.setPatternLength,
            ),
            NumberStepper(
              label: 'Beat every',
              value: s.highlight,
              min: 1,
              max: 64,
              onChanged: (v) => c.setSongValues(highlight: v),
            ),
            NumberStepper(
              label: 'Bar every',
              value: s.highlightBar,
              min: 1,
              max: 256,
              onChanged: (v) => c.setSongValues(highlightBar: v),
            ),
            Row(
              children: [
                const Expanded(child: Text('Master volume')),
                Expanded(
                  flex: 2,
                  child: Slider(
                    max: 4,
                    value: s.master,
                    onChanged: (v) => c.setSongValues(master: v),
                  ),
                ),
              ],
            ),
            const Divider(),
            OrderList(c: c),
          ],
        );
      },
    );
  }
}

class OrderList extends StatelessWidget {
  const OrderList({super.key, required this.c});
  final TrackerController c;

  @override
  Widget build(BuildContext context) {
    final s = c.song;
    final theme = Theme.of(context);
    final mono = const TextStyle(
      fontFamily: monoFamily,
      fontFamilyFallback: monoFallback,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Order list', style: theme.textTheme.titleSmall),
            ),
            Text(
              '${s.order.length} × · ${s.patterns.length} patterns',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var i = 0; i < s.order.length; i++)
              InputChip(
                label: Text('${hex(i, 2)}:${hex(s.order[i], 2)}', style: mono),
                avatar: i == s.loopTo
                    ? const Icon(Icons.repeat, size: 16)
                    : null,
                selected: i == c.orderPos,
                showCheckmark: false,
                onPressed: () => c.setCursor(order: i, row: 0),
              ),
          ],
        ),
        const SizedBox(height: 8),
        NumberStepper(
          label: 'Pattern here',
          value: c.patternIndex,
          min: 0,
          max: 255,
          format: (v) => hex(v, 2),
          onChanged: c.setOrderPattern,
        ),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: const Text('New pattern'),
              onPressed: c.addOrderNew,
            ),
            ActionChip(
              avatar: const Icon(Icons.copy_all_outlined, size: 16),
              label: const Text('Copy pattern'),
              onPressed: c.duplicatePattern,
            ),
            ActionChip(
              avatar: const Icon(Icons.replay, size: 16),
              label: const Text('Repeat'),
              onPressed: c.addOrderSame,
            ),
            ActionChip(
              avatar: const Icon(Icons.arrow_upward, size: 16),
              label: const Text('Earlier'),
              onPressed: c.orderPos > 0 ? () => c.moveOrder(-1) : null,
            ),
            ActionChip(
              avatar: const Icon(Icons.arrow_downward, size: 16),
              label: const Text('Later'),
              onPressed: c.orderPos < s.order.length - 1
                  ? () => c.moveOrder(1)
                  : null,
            ),
            ActionChip(
              avatar: const Icon(Icons.repeat, size: 16),
              label: const Text('Loop here'),
              onPressed: () => c.setSongValues(loopTo: c.orderPos),
            ),
            ActionChip(
              avatar: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Remove'),
              onPressed: s.order.length > 1 ? c.removeOrder : null,
            ),
          ],
        ),
      ],
    );
  }
}
