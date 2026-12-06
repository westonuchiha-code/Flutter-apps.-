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
import 'rows.dart';
import 'theme.dart';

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
  PortraitPose('squat', 'Slav squat', 'squatLow', 1.0),
  PortraitPose('kneel', 'Kneel', 'kneel', 1.2),
  PortraitPose('sit', 'Sit', 'sit', 1.0),
  PortraitPose('bowSmall', 'Small bow', 'bowSmall', 0.5),
  PortraitPose('bow', 'Bow', 'bow', 1.0),
  PortraitPose('bowDeep', 'Deep bow', 'bowDeep', 2.0),
  PortraitPose('clap', 'Clap overhead', 'clapHigh', 0.35),
  PortraitPose('pump', 'Fist pump', 'fistPump', 0.35),
  PortraitPose('lean', 'Lean back', 'lean', 0.7),
  PortraitPose('robot', 'Robot', 'robot', 0.7),
  PortraitPose('armWave', 'Arm wave', 'armWave', 0.35),
  PortraitPose('mic', 'On the mic', 'rapMic', 0.35),
  PortraitPose('sword', 'Sword stance', 'swordStance', 1.4),
  PortraitPose('dance', 'Dance', 'dance', 0.4),
  PortraitPose('runningMan', 'Dance 1', 'runningMan', 0.3),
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
  PortraitPose? get held => posing
      ? (_tryPose != null ? portraitPoseById(_tryPose!.$1) : portrait)
      : null;

  String? _tryMove;
  (String?,)? _tryPose;

  /// The move the stage plays now: one being tried in a grid, or [move].
  String get shown => _tryMove ?? _move;

  /// Plays [id] without choosing it (a grid's cursor on it).
  void tryMove(String id) {
    if (moveById(id) == null || id == _tryMove) return;
    _tryMove = id;
    notifyListeners();
  }

  /// Holds pose [id] without choosing it.
  void tryPose(String? id) {
    _tryPose = (portraitPoseById(id)?.id,);
    notifyListeners();
  }

  /// Back to what is chosen.
  void endTry() {
    if (_tryMove == null && _tryPose == null) return;
    _tryMove = null;
    _tryPose = null;
    notifyListeners();
  }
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

/// The Moves page: a row per group of moves. Left and right play the
/// next one there and then; A opens the group's list (the cursor in it
/// plays each, B goes back to the one that was on).
List<PageRow> movesRows() => [
  for (final (name, list) in moveGroups)
    if (list.isNotEmpty)
      ChoiceRow(
        name,
        [
          for (final m in list)
            Choice(
              m.label,
              selected: m.id == stagePlay.move,
              pick: () => stagePlay.move = m.id,
              preview: () => stagePlay.tryMove(m.id),
            ),
        ],
        id: 'moves-$name',
        grid: true,
        gridTitle: '$name (${list.length})',
        endPreview: stagePlay.endTry,
        help: 'Moves only play in the preview; they are not saved.',
      ),
];

/// The Pose page: the pose of the saved thumbnail and the exported
/// picture, as pictures of the character in each. The stage holds the
/// pose while the page is on show.
List<PageRow> poseRows(CharacterDesign design, FacetLook look) {
  final all = <PortraitPose?>[null, ...portraitPoses];
  String name(PortraitPose? p) => p?.label ?? 'As on stage';
  return [
    ChoiceRow(
      'Pose',
      [
        for (final p in all)
          Choice(
            name(p),
            selected: p?.id == stagePlay.pose,
            pick: () => stagePlay.pose = p?.id,
            preview: () => stagePlay.tryPose(p?.id),
            picture: () => p == null
                ? CharThumb(design: design, framing: Framing.full, look: look)
                : PoseThumb(design: design, look: look, pose: p),
          ),
      ],
      id: 'pose',
      gridTitle: 'Portrait pose',
      endPreview: stagePlay.endTry,
      help:
          'The saved thumbnail and the exported picture are taken in this '
          'pose, from where the camera is.',
    ),
  ];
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
      ImageReleaser.instance.releaseLater(picture.dispose);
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
