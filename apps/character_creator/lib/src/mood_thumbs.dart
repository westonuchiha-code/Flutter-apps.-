// Pictures of the character's head in every mood, for the Mood page's
// grid. The faces are painted in one background job (the slow part);
// each is then put on one model and photographed, a few a frame, so the
// page stays live while the grid fills in.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';

import 'graphics_safety.dart';
import 'render.dart';
import 'theme.dart';

/// A design (JSON), its look, and the moods (indexes) to paint.
typedef MoodFacesJob = (Map<String, Object?>, int, List<int>);

/// The face picture of every mood asked for, at full strength (ARGB,
/// the model's face size square). A top-level function: it runs in a
/// background isolate.
List<Uint32List> paintMoodFacesJob(MoodFacesJob job) {
  final model = buildModelJob((job.$1, job.$2));
  return [
    for (final i in job.$3) model.paintState(FaceState.mood(Mood.values[i])),
  ];
}

/// The mood pictures of one character; tells its listeners as each
/// arrives.
class MoodSet extends ChangeNotifier {
  /// (The null one is the face with no mood on.)
  final images = <Mood?, ui.Image>{};
  bool _dropped = false;

  void _add(Mood? m, ui.Image image) {
    if (_dropped) return;
    images[m] = image;
    notifyListeners();
  }
}

/// Makes and keeps the mood pictures of the last few characters.
class MoodThumbs {
  MoodThumbs(this.factory, {this.keep = 3});
  final ModelFactory factory;
  final int keep;

  /// Side of a picture in pixels.
  static const size = 128;

  /// How much closer than [Framing.face] a picture is.
  static const zoom = 1.45;

  final _sets = <String, MoodSet>{};
  final _renderer = Renderer();
  Future<void> _queue = Future.value();

  static final _of = Expando<MoodThumbs>();

  /// The one that goes with [factory].
  static MoodThumbs of(ModelFactory factory) =>
      _of[factory] ??= MoodThumbs(factory);

  /// The pictures of [d] (made now if they are new).
  MoodSet request(CharacterDesign d, FacetLook look) {
    final json = d.toJson();
    final key = '${look.name}|${jsonEncode(json)}';
    final have = _sets.remove(key);
    if (have != null) return _sets[key] = have;
    final set = _sets[key] = MoodSet();
    while (_sets.length > keep) {
      _sets.remove(_sets.keys.first)!._dropped = true;
    }
    _latest = set;
    // (One character at a time: a newer one waits for the older.)
    _queue = _queue.then((_) => _make(set, d, json, look)).catchError((_) {});
    return set;
  }

  /// The set asked for last: older ones still waiting are skipped (and
  /// forgotten, so asking again makes them), so mashing makes one set.
  MoodSet? _latest;

  Future<void> _make(
    MoodSet set,
    CharacterDesign d,
    Map<String, Object?> json,
    FacetLook look,
  ) async {
    if (set._dropped) return;
    if (!identical(set, _latest)) {
      _sets.removeWhere((_, v) => identical(v, set));
      return;
    }
    final moods = [for (final m in Mood.values) m.index];
    final job = (json, look.index, moods);
    final painted = factory.inline
        ? Future.sync(() => paintMoodFacesJob(job))
        : runInBackground(paintMoodFacesJob, job);
    final model = await factory.build(d, look);
    final faces = await painted;
    await GraphicsSafety.beforeThumb();
    await GraphicsSafety.gpuWork(() => _draw(set, model, faces, look));
  }

  Future<void> _draw(
    MoodSet set,
    FacetModel model,
    List<Uint32List> faces,
    FacetLook look,
  ) async {
    final c = await instantiateFacet(model);
    try {
      relaxArms(c);
      final scene = Scene(sky: 0x00000000, fogNear: 50, fogFar: 90)
        ..root.add(c.root);
      final camera = frameCamera(model.spec, Framing.face);
      final options = look.render.copyWith(
        fog: false,
        lowRes: GraphicsSafety.thumbLowRes(look, 96),
      );
      for (final m in <Mood?>[null, ...Mood.values]) {
        if (set._dropped) return;
        if (m == null) {
          c.setFace(FacetFace.neutral);
        } else {
          final state = FaceState.mood(m);
          await c.adoptFace(state, faces[m.index]);
          await c.setFaceState(state);
        }
        final rec = ui.PictureRecorder();
        // (Closer than the face view: a mood has to read in a small
        // tile, so the picture is the face and a fringe of hair.)
        final canvas = ui.Canvas(rec)
          ..translate(size * 0.5, size * 0.56)
          ..scale(zoom)
          ..translate(-size * 0.5, -size * 0.56);
        _renderer.paint(
          canvas,
          const ui.Size(size + 0.0, size + 0.0),
          scene,
          camera,
          options,
        );
        final picture = rec.endRecording();
        set._add(m, await picture.toImage(size, size));
        ImageReleaser.instance.releaseLater(picture.dispose);
      }
    } finally {
      _renderer.clearCache();
      c.dispose();
    }
  }
}

/// The picture of [mood] on [design]'s head (a quiet tile until it is
/// ready).
class MoodThumb extends StatefulWidget {
  const MoodThumb({
    super.key,
    required this.design,
    required this.look,
    required this.mood,
  });
  final CharacterDesign design;
  final FacetLook look;
  final Mood? mood;

  @override
  State<MoodThumb> createState() => _MoodThumbState();
}

class _MoodThumbState extends State<MoodThumb> {
  MoodSet? _set;

  void _changed() {
    if (mounted) setState(() {});
  }

  void _ask() {
    final studio = Studio.of(context);
    // (Nothing is rendered in widget tests.)
    final next = studio.thumbs.enabled
        ? MoodThumbs.of(studio.factory).request(widget.design, widget.look)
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
  void didUpdateWidget(MoodThumb old) {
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
    final image = _set?.images[widget.mood];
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
