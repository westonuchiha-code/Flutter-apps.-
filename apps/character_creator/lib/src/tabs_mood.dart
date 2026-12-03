part of 'tabs.dart';

// The Mood page: every mood as a picture of your character's head (the
// faces are painted off the UI thread), how strong it is, and a quick
// look at the character talking and blinking in it. Moods are only tried
// on in the preview: they are not saved with the character.

Widget _moodPage(TabCtx ctx) => _MoodPage(ctx: ctx);

class _MoodPage extends StatefulWidget {
  const _MoodPage({required this.ctx});
  final TabCtx ctx;

  @override
  State<_MoodPage> createState() => _MoodPageState();
}

class _MoodPageState extends State<_MoodPage> {
  @override
  Widget build(BuildContext context) {
    final ctx = widget.ctx;
    final c = ctx.controller;
    final m = c.mood;
    // (Neutral first: no mood on.)
    final all = <Mood?>[null, ...Mood.values];
    final at = all.indexOf(m);
    String name(Mood? m) => m == null ? 'Neutral' : _words(m.name);
    void show(Mood? next) => c.showMood(next, c.moodStrength);
    return _page([
      StepperRow(
        label: 'Mood',
        value: name(m),
        position: '${at + 1}/${all.length}',
        onStep: (dir) => show(all[(at + dir) % all.length]),
      ),
      PlaceRow(
        key: const ValueKey('mood-strength'),
        label: 'Strength',
        value: c.moodStrength,
        min: 0,
        max: 1,
        format: (v) => '${(v * 100).round()}%',
        onChanged: (v) => c.showMood(m ?? Mood.values.first, v),
      ),
      ToggleRow(
        key: const ValueKey('mood-talk'),
        label: 'Talk (lip sync)',
        value: moodPreview.talking,
        onChanged: (v) => setState(() => moodPreview.talking = v),
      ),
      ToggleRow(
        key: const ValueKey('mood-blink'),
        label: 'Blink',
        value: moodPreview.blinking,
        onChanged: (v) => setState(() => moodPreview.blinking = v),
      ),
      SectionTitle('Moods (${Mood.values.length})'),
      LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final t = compactUi(context) ? 68.0 : 96.0;
          final cols = (w / t).floor().clamp(2, 12);
          final size = (w - (cols - 1) * 6) / cols;
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final mood in all)
                OptionTile(
                  key: ValueKey('mood-${mood?.name ?? 'neutral'}'),
                  width: size,
                  selected: mood == m && c.expression == null,
                  label: name(mood),
                  tooltip: name(mood),
                  onTap: () => show(mood),
                  child: MoodThumb(design: ctx.d, look: ctx.look, mood: mood),
                ),
            ],
          );
        },
      ),
      const SectionTitle('Mouth shapes'),
      _bigChoices<FacetFace>(
        [
          for (final f in FacetFace.visemes)
            (
              f,
              f == FacetFace.talk
                  ? 'Talk'
                  : _words(f.name.replaceFirst('mouth', '')),
            ),
        ],
        c.expression ?? FacetFace.neutral,
        c.showExpression,
      ),
      const SizedBox(height: 10),
      Text(
        'Moods only show in the preview; they are not saved.',
        style: Cc.small(12, color: Cc.dim),
      ),
    ]);
  }
}
