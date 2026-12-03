part of 'tabs.dart';

// The Mood page: every mood as a picture of your character's head (the
// faces are painted off the UI thread), how strong it is, and a quick
// look at the character talking and blinking in it. Moods are only tried
// on in the preview: they are not saved with the character.

List<PageRow> _moodPage(TabCtx ctx) {
  final c = ctx.controller;
  final m = c.mood;
  // (Neutral first: no mood on.)
  final all = <Mood?>[null, ...Mood.values];
  String name(Mood? m) => m == null ? 'Neutral' : _words(m.name);
  return [
    ChoiceRow(
      'Mood',
      [
        for (final mood in all)
          Choice(
            name(mood),
            selected: mood == m && c.expression == null,
            pick: () => c.showMood(mood, c.moodStrength),
            // (Only shown, never saved: the cursor in the grid tries it.)
            preview: () => c.tryMood(mood),
            picture: () => MoodThumb(design: ctx.d, look: ctx.look, mood: mood),
          ),
      ],
      id: 'mood',
      endPreview: c.endMoodTry,
      gridTitle: 'Moods (${Mood.values.length})',
      help: 'Moods only show in the preview; they are not saved.',
    ),
    NumberRow(
      'Strength',
      id: 'mood-strength',
      value: c.moodStrength,
      min: 0,
      max: 1,
      // (Tenths: a finer step is lost in the face's few texels.)
      steps: 10,
      format: (v) => '${(v * 100).round()}%',
      onChanged: (v) => c.showMood(m ?? Mood.values.first, v),
    ),
    SwitchRow(
      'Talk (lip sync)',
      id: 'mood-talk',
      value: moodPreview.talking,
      onChanged: (v) {
        moodPreview.talking = v;
        c.showMood(c.mood, c.moodStrength);
      },
    ),
    SwitchRow(
      'Blink',
      id: 'mood-blink',
      value: moodPreview.blinking,
      onChanged: (v) {
        moodPreview.blinking = v;
        c.showMood(c.mood, c.moodStrength);
      },
    ),
    ChoiceRow(
      'Mouth shape',
      [
        for (final f in [FacetFace.neutral, ...FacetFace.visemes])
          Choice(
            f == FacetFace.neutral
                ? 'The mood\'s'
                : f == FacetFace.talk
                ? 'Talk'
                : _words(f.name.replaceFirst('mouth', '')),
            selected: (c.expression ?? FacetFace.neutral) == f,
            pick: () => f == FacetFace.neutral
                ? c.showMood(c.mood, c.moodStrength)
                : c.showExpression(f),
          ),
      ],
      id: 'mouth-shape',
      help: 'The lip-sync mouths, held still to look at.',
    ),
  ];
}
