// What the character on the stage is doing: any of Puppet Stage's moves
// and dance steps, played on loop (the Moves page), and the pose the
// saved thumbnail and the exported picture are taken in (the Pose page).
// Neither is part of the character: they are only how it is shown.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';

import 'graphics_safety.dart';
import 'moves/moves.dart';
import 'moves/moves_dance.dart';
import 'moves/rig.dart';
import 'render.dart';
import 'theme.dart';
import 'widgets.dart';

/// A pose for a portrait: a move stopped [at] seconds in.
class PortraitPose {
  const PortraitPose(this.id, this.label, this.move, this.at);
  final String id, label, move;
  final double at;
}

/// The poses a portrait can be taken in.
const portraitPoses = <PortraitPose>[
  PortraitPose('stand', 'Stand', 'idle', 0),
  PortraitPose('wave', 'Wave', 'wave', 0.6),
  PortraitPose('cheer', 'Cheer', 'cheer', 0.4),
  PortraitPose('point', 'Point', 'point', 0.8),
  PortraitPose('think', 'Think', 'think', 1.2),
  PortraitPose('shrug', 'Shrug', 'shrug', 0.7),
  PortraitPose('bboy', 'B-boy stance', 'stance', 1.4),
  PortraitPose('fists', 'Angry fists', 'angryFists', 1.2),
  PortraitPose('punch', 'Punch', 'punch', 0.35),
  PortraitPose('kick', 'Kick', 'kick', 0.5),
  PortraitPose('hop', 'Hop', 'jump', 0.55),
  PortraitPose('run', 'Run', 'run', 0.16),
  PortraitPose('walk', 'Walk', 'walk', 0.25),
  PortraitPose('crouch', 'Crouch', 'crouch', 0.4),
  PortraitPose('kneel', 'Kneel', 'kneel', 1.2),
  PortraitPose('sit', 'Sit', 'sit', 1.0),
  PortraitPose('bow', 'Bow', 'bow', 1.0),
  PortraitPose('clap', 'Clap overhead', 'clapHigh', 0.35),
  PortraitPose('pump', 'Fist pump', 'fistPump', 0.35),
  PortraitPose('lean', 'Lean back', 'lean', 0.7),
  PortraitPose('robot', 'Robot', 'robot', 0.7),
  PortraitPose('armWave', 'Arm wave', 'armWave', 0.35),
  PortraitPose('mic', 'On the mic', 'rapMic', 0.35),
  PortraitPose('sword', 'Sword stance', 'swordStance', 1.4),
  PortraitPose('dance', 'Dance', 'dance', 0.4),
  PortraitPose('runningMan', 'Running man', 'runningMan', 0.3),
];

PortraitPose? portraitPoseById(String? id) {
  for (final p in portraitPoses) {
    if (p.id == id) return p;
  }
  return null;
}

/// What the stage plays and how portraits are posed (kept while the app
/// runs; the stage and the pages share it).
class StagePlay extends ChangeNotifier {
  /// The move the stage plays when none is picked.
  static const rest = 'selectIdle';

  String _move = rest;
  String? _pose;

  /// The move on the stage (a [Move.id]).
  String get move => _move;
  set move(String id) {
    if (id == _move || moveById(id) == null) return;
    _move = id;
    notifyListeners();
  }

  /// The portrait's pose (a [PortraitPose.id]; null: as the stage shows
  /// the character at that moment).
  String? get pose => _pose;
  set pose(String? id) {
    final next = portraitPoseById(id)?.id;
    if (next == _pose) return;
    _pose = next;
    notifyListeners();
  }

  PortraitPose? get portrait => portraitPoseById(_pose);

  /// True while the Pose page is open: the stage then holds the
  /// portrait's pose still, so it is seen large before a picture is
  /// taken.
  bool posing = false;

  /// The pose the stage holds now (null: it plays [move]).
  PortraitPose? get held => posing ? portrait : null;
}

final stagePlay = StagePlay();

/// The moves in the groups the Moves page shows them in.
List<(String, List<Move>)> get moveGroups {
  const idles = {'selectIdle', 'idle', 'idleLong', 'fidget', 'sway', 'stance'};
  final dances = {for (final m in danceMoves) m.id};
  const grooves = {
    'dance', 'bounce', 'twoStep', 'headbang', 'robot', 'armWave', //
    'fistPump', 'stomp', 'shimmy', 'lean', 'clapHigh', 'rap', 'rap2',
    'rapMic', 'scratch',
  };
  final all = movesFor('human');
  return [
    (
      'Standing',
      [
        for (final id in idles)
          if (moveById(id) != null) moveById(id)!,
      ],
    ),
    (
      'Actions',
      [
        for (final m in all)
          if (!idles.contains(m.id) &&
              !dances.contains(m.id) &&
              !grooves.contains(m.id))
            m,
      ],
    ),
    (
      'Grooves',
      [
        for (final m in all)
          if (grooves.contains(m.id)) m,
      ],
    ),
    (
      'Hip hop steps',
      [
        for (final m in all)
          if (dances.contains(m.id)) m,
      ],
    ),
  ];
}

/// The skeleton Puppet Stage's moves are played on.
Character rigOf(FacetCharacter c) => Character(
  'human',
  c.root,
  c.joints,
  c.rest,
  c.hipsY,
  liftRef: FacetCharacter.liftRef,
);

/// Puts [c] in [pose] (a fresh character: nothing else is animating it).
void poseCharacter(FacetCharacter c, PortraitPose pose) {
  final m = moveById(pose.move);
  if (m == null) return;
  Animator({m.id: buildClip(m, rigOf(c))})
    ..play(m.id, fade: 0, from: pose.at)
    ..update(0);
}

// ------------------------------------------------------------ pages

/// A button at least 48 dp tall: orange when on, a cyan frame under the
/// cursor.
class _PickButton extends StatefulWidget {
  const _PickButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.width,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double width;

  @override
  State<_PickButton> createState() => _PickButtonState();
}

class _PickButtonState extends State<_PickButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return InkWell(
      onTap: widget.onTap,
      onFocusChange: (f) => setState(() => _focused = f),
      focusColor: Colors.transparent,
      child: Container(
        width: widget.width,
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: sel ? Cc.orange : Cc.night,
          border: Border.all(
            color: _focused ? Cc.cyan : (sel ? Cc.amber : Cc.line),
            width: _focused ? 3 : 1.5,
          ),
          boxShadow: [
            if (_focused)
              BoxShadow(color: Cc.cyan.withValues(alpha: 0.5), blurRadius: 10),
          ],
        ),
        child: Row(
          children: [
            Icon(
              sel ? Icons.play_arrow : Icons.play_arrow_outlined,
              size: 18,
              color: sel ? Cc.ink : Cc.dim,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                widget.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Cc.label(13, color: sel ? Cc.ink : Cc.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every move and dance step: picking one plays it on the stage, on
/// loop.
class MovesPage extends StatelessWidget {
  const MovesPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: stagePlay,
    builder: (context, _) {
      final groups = moveGroups;
      final all = [for (final g in groups) ...g.$2];
      final at = all.indexWhere((m) => m.id == stagePlay.move);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepperRow(
            label: 'Move',
            value: at < 0 ? '—' : all[at].label,
            position: at < 0 ? null : '${at + 1}/${all.length}',
            onStep: (dir) => stagePlay.move =
                all[((at < 0 ? 0 : at + dir) + all.length) % all.length].id,
          ),
          for (final (name, list) in groups) ...[
            SectionTitle('$name (${list.length})'),
            LayoutBuilder(
              builder: (context, box) {
                final cols = (box.maxWidth / 150).floor().clamp(2, 6);
                final w = (box.maxWidth - (cols - 1) * 4) / cols;
                return Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final m in list)
                      _PickButton(
                        key: ValueKey('move-${m.id}'),
                        width: w,
                        label: m.label,
                        selected: m.id == stagePlay.move,
                        onTap: () => stagePlay.move = m.id,
                      ),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Moves only play in the preview; they are not saved.',
            style: Cc.small(12, color: Cc.dim),
          ),
        ],
      );
    },
  );
}

/// The pose of the saved thumbnail and the exported picture: a grid of
/// the character in each.
class PosePage extends StatefulWidget {
  const PosePage({super.key, required this.design, required this.look});
  final CharacterDesign design;
  final FacetLook look;

  @override
  State<PosePage> createState() => _PosePageState();
}

class _PosePageState extends State<PosePage> {
  CharacterDesign get design => widget.design;
  FacetLook get look => widget.look;

  @override
  void initState() {
    super.initState();
    stagePlay.posing = true;
  }

  @override
  void dispose() {
    stagePlay.posing = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: stagePlay,
    builder: (context, _) {
      final all = <PortraitPose?>[null, ...portraitPoses];
      final at = all.indexWhere((p) => p?.id == stagePlay.pose);
      String name(PortraitPose? p) => p?.label ?? 'As on stage';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepperRow(
            label: 'Pose',
            value: name(all[at]),
            position: '${at + 1}/${all.length}',
            onStep: (dir) =>
                stagePlay.pose = all[(at + dir + all.length) % all.length]?.id,
          ),
          const SectionTitle('Portrait pose'),
          LayoutBuilder(
            builder: (context, box) {
              final t = compactUi(context) ? 68.0 : 96.0;
              final cols = (box.maxWidth / t).floor().clamp(2, 12);
              final size = (box.maxWidth - (cols - 1) * 6) / cols;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in all)
                    OptionTile(
                      key: ValueKey('pose-${p?.id ?? 'stage'}'),
                      width: size,
                      selected: p?.id == stagePlay.pose,
                      label: name(p),
                      tooltip: name(p),
                      onTap: () => stagePlay.pose = p?.id,
                      child: p == null
                          ? CharThumb(
                              design: design,
                              framing: Framing.full,
                              look: look,
                            )
                          : PoseThumb(design: design, look: look, pose: p),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            'The saved thumbnail and the exported picture (.png) are taken '
            'in this pose, from where the camera is. It is held on the '
            'stage while this page is open.',
            style: Cc.small(12, color: Cc.dim),
          ),
        ],
      );
    },
  );
}

// ------------------------------------------------------------ pictures

/// The pose pictures of one character; tells its listeners as each
/// arrives.
class PoseSet extends ChangeNotifier {
  final images = <String, ui.Image>{};
  bool _dropped = false;

  void _add(String id, ui.Image image) {
    if (_dropped) return;
    images[id] = image;
    notifyListeners();
  }
}

/// Makes and keeps the pose pictures of the last few characters (the
/// model is built in the background; one model is posed and
/// photographed for each pose).
class PoseThumbs {
  PoseThumbs(this.factory, {this.keep = 3});
  final ModelFactory factory;
  final int keep;

  /// Side of a picture in pixels.
  static const size = 144;

  final _sets = <String, PoseSet>{};
  final _renderer = Renderer();
  Future<void> _queue = Future.value();

  static final _of = Expando<PoseThumbs>();
  static PoseThumbs of(ModelFactory factory) =>
      _of[factory] ??= PoseThumbs(factory);

  PoseSet request(CharacterDesign d, FacetLook look) {
    final key = '${look.name}|${jsonEncode(d.toJson())}';
    final have = _sets.remove(key);
    if (have != null) return _sets[key] = have;
    final set = _sets[key] = PoseSet();
    while (_sets.length > keep) {
      _sets.remove(_sets.keys.first)!._dropped = true;
    }
    _latest = set;
    _queue = _queue.then((_) => _make(set, d, look)).catchError((_) {});
    return set;
  }

  /// The set asked for last: older ones still waiting are skipped (and
  /// forgotten, so asking again makes them).
  PoseSet? _latest;

  Future<void> _make(PoseSet set, CharacterDesign d, FacetLook look) async {
    if (set._dropped) return;
    if (!identical(set, _latest)) {
      _sets.removeWhere((_, v) => identical(v, set));
      return;
    }
    final model = await factory.build(d, look);
    final camera = frameCamera(model.spec, Framing.full);
    final options = look.render.copyWith(
      fog: false,
      lowRes: GraphicsSafety.thumbLowRes(look, 110),
    );
    for (final p in portraitPoses) {
      if (set._dropped) return;
      await GraphicsSafety.beforeThumb();
      await GraphicsSafety.gpuWork(() => _draw(set, model, p, camera, options));
    }
  }

  Future<void> _draw(
    PoseSet set,
    FacetModel model,
    PortraitPose p,
    Camera camera,
    RenderOptions options,
  ) async {
    // (A fresh figure each time: a pose leaves no joint as it was.)
    final c = await instantiateFacet(model);
    try {
      poseCharacter(c, p);
      c.animate(0);
      final scene = Scene(sky: 0x00000000, fogNear: 50, fogFar: 90)
        ..root.add(c.root);
      final rec = ui.PictureRecorder();
      _renderer.paint(
        ui.Canvas(rec),
        const ui.Size(size + 0.0, size + 0.0),
        scene,
        camera,
        options,
      );
      final picture = rec.endRecording();
      set._add(p.id, await picture.toImage(size, size));
      picture.dispose();
    } finally {
      _renderer.clearCache();
      c.dispose();
    }
  }
}

/// The picture of [design] in [pose] (a quiet tile until it is ready).
class PoseThumb extends StatefulWidget {
  const PoseThumb({
    super.key,
    required this.design,
    required this.look,
    required this.pose,
  });
  final CharacterDesign design;
  final FacetLook look;
  final PortraitPose pose;

  @override
  State<PoseThumb> createState() => _PoseThumbState();
}

class _PoseThumbState extends State<PoseThumb> {
  PoseSet? _set;

  void _changed() {
    if (mounted) setState(() {});
  }

  void _ask() {
    final studio = Studio.of(context);
    // (Nothing is rendered in widget tests.)
    final next = studio.thumbs.enabled
        ? PoseThumbs.of(studio.factory).request(widget.design, widget.look)
        : null;
    if (identical(next, _set)) return;
    _set?.removeListener(_changed);
    _set = next?..addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask();
  }

  @override
  void didUpdateWidget(PoseThumb old) {
    super.didUpdateWidget(old);
    _ask();
  }

  @override
  void dispose() {
    _set?.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _set?.images[widget.pose.id];
    return AspectRatio(
      aspectRatio: 1,
      child: image == null
          ? Container(color: Cc.night)
          : RawImage(
              image: image,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.none,
            ),
    );
  }
}
