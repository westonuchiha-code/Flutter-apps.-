import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart';

import '../graphics_safety.dart';

/// A ride model to build off the UI thread: the design (as JSON, so it
/// can be sent) and the look's index.
typedef RideJob = (Map<String, Object?>, int);

/// Builds a ride's model (meshes and its painted page): the slow part,
/// run in the background.
RideModel buildRideJob(RideJob job) =>
    buildRideModel(ItemDesign.fromJson(job.$1), FacetLook.values[job.$2]);

/// A ride's .glb file, built and written off the UI thread.
Uint8List rideGlbJob(RideJob job) => exportRideGlb(buildRideJob(job));

/// Builds ride models in the background ([inline] in tests: on this
/// thread), keeping the last few: an option's thumbnail and its preview
/// on the big model share one build.
class RideFactory {
  RideFactory({this.inline = false, this.keep = 24});
  final bool inline;
  final int keep;
  final _recent = <String, Future<RideModel>>{};

  Future<RideModel> build(ItemDesign d, FacetLook look) {
    final json = d.toJson()..remove('name');
    final key = '${look.name}|${jsonEncode(json)}';
    final have = _recent.remove(key);
    if (have != null) return _recent[key] = have;
    final job = (d.toJson(), look.index);
    final f = inline
        ? Future.sync(() => buildRideJob(job))
        : runInBackground(buildRideJob, job);
    _recent[key] = f;
    f.catchError((Object _) {
      _recent.remove(key);
      return Future<RideModel>.error('');
    }).ignore();
    while (_recent.length > keep) {
      _recent.remove(_recent.keys.first);
    }
    return f;
  }
}

/// Pictures of options on the ride being made, rendered from models
/// built in the background and kept (the newest [keep]) by what they
/// show.
class RideThumbs {
  RideThumbs(this.factory, {this._enabled = true, this.keep = 300});
  final RideFactory factory;

  /// False: nothing is rendered (widget tests, or CREATOR_THUMBS=0).
  bool get enabled => _enabled && GraphicsSafety.thumbsEnabled;
  final bool _enabled;
  final int keep;

  /// Side of a picture in pixels.
  static const size = 176;

  final _done = <String, ui.Image>{};
  final _waiting = <String, _Job>{};
  final _order = <String>[];
  int _running = 0;
  // (One at a time, like the character's: fewer uploads in flight.)
  static const _parallel = 1;
  final _renderer = Renderer();

  static String keyOf(ItemDesign d, String shot, FacetLook look) =>
      '$shot|${look.name}|${jsonEncode(d.toJson()..remove('name'))}';

  ui.Image? peek(String key) {
    final i = _done.remove(key);
    if (i != null) _done[key] = i;
    return i;
  }

  /// The picture of [d] from the shot called [shot], when it is ready.
  Future<ui.Image>? request(ItemDesign d, String shot, FacetLook look) {
    if (!enabled) return null;
    final key = keyOf(d, shot, look);
    final have = peek(key);
    if (have != null) return Future.value(have);
    final w = _waiting[key];
    if (w != null) return w.done.future;
    final job = _Job(d, shot, look);
    _waiting[key] = job;
    _order.add(key);
    _pump();
    return job.done.future;
  }

  /// Drops a request nobody waits for any more (not started yet).
  void cancel(String key) {
    final w = _waiting[key];
    if (w == null || w.started) return;
    _waiting.remove(key);
    _order.remove(key);
    w.done.future.ignore();
    w.done.completeError(StateError('cancelled'));
  }

  void _pump() {
    while (_running < _parallel && _order.isNotEmpty) {
      final key = _order.removeAt(0);
      final job = _waiting[key];
      if (job == null || job.started) continue;
      job.started = true;
      _running++;
      _render(job)
          .then(
            (img) {
              _done[key] = img;
              while (_done.length > keep) {
                // (Not disposed: a picture may still be on screen.)
                _done.remove(_done.keys.first);
              }
              job.done.complete(img);
            },
            onError: (Object e) {
              job.done.future.ignore();
              job.done.completeError(e);
            },
          )
          .whenComplete(() {
            _waiting.remove(key);
            _running--;
            _pump();
          });
    }
  }

  Future<ui.Image> _render(_Job j) async {
    final model = await factory.build(j.design, j.look);
    await GraphicsSafety.beforeThumb();
    return GraphicsSafety.gpuWork(() => _draw(j, model));
  }

  Future<ui.Image> _draw(_Job j, RideModel model) async {
    final ride = await instantiateRide(model);
    try {
      final scene = Scene(sky: 0x00000000, fogNear: 50, fogFar: 90)
        ..root.add(ride.root);
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      _renderer.paint(
        canvas,
        const ui.Size(size + 0.0, size + 0.0),
        scene,
        ride.shot(j.shot).camera(),
        j.look.render.copyWith(
          fog: false,
          lowRes: GraphicsSafety.thumbLowRes(j.look, 120),
        ),
      );
      _renderer.clearCache();
      return await rec.endRecording().toImage(size, size);
    } finally {
      ride.dispose();
    }
  }
}

class _Job {
  _Job(this.design, this.shot, this.look);
  final ItemDesign design;
  final String shot;
  final FacetLook look;
  final done = Completer<ui.Image>();
  bool started = false;
}

/// A picture of [design] from the shot called [shot]; the last picture
/// stays up while a new one is made.
class RideThumb extends StatefulWidget {
  const RideThumb({
    super.key,
    required this.thumbs,
    required this.design,
    required this.shot,
    required this.look,
  });
  final RideThumbs thumbs;
  final ItemDesign design;
  final String shot;
  final FacetLook look;

  @override
  State<RideThumb> createState() => _RideThumbState();
}

class _RideThumbState extends State<RideThumb> {
  ui.Image? _image;
  String? _key;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(RideThumb old) {
    super.didUpdateWidget(old);
    if (old.thumbs != widget.thumbs && _key != null) {
      old.thumbs.cancel(_key!);
      _key = null;
    }
    _ask();
  }

  void _ask() {
    final cache = widget.thumbs;
    final key = RideThumbs.keyOf(widget.design, widget.shot, widget.look);
    if (key == _key) return;
    if (_key != null) cache.cancel(_key!);
    _key = key;
    final have = cache.peek(key);
    if (have != null) {
      _image = have;
      return;
    }
    cache.request(widget.design, widget.shot, widget.look)?.then((img) {
      if (mounted && _key == key) setState(() => _image = img);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    if (_key != null) widget.thumbs.cancel(_key!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) {
      return Center(
        child: Icon(
          Icons.skateboarding,
          size: 26,
          color: Colors.white.withValues(alpha: 0.12),
        ),
      );
    }
    return RawImage(image: img, fit: BoxFit.contain);
  }
}

/// A sticker's picture as pixels (premultiplied ARGB): worked out once.
final _stickerPixels = <String, (Uint32List, int, int)?>{};

(Uint32List, int, int)? _stickerPixelsOf(String id) =>
    _stickerPixels.putIfAbsent(id, () {
      final art = stickerArt(id, const {});
      if (art == null) return null;
      // (A word label is long and low: its picture keeps that shape.)
      final a = art.aspect.clamp(0.2, 6.0);
      final w = a >= 1 ? 64 : (64 * a).round().clamp(8, 64);
      final h = a >= 1 ? (64 / a).round().clamp(8, 64) : 64;
      final px = Uint32List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          px[y * w + x] = art.at((x + 0.5) / w, (y + 0.5) / h, true) ?? 0;
        }
      }
      return (px, w, h);
    });

/// A sticker's own picture (its art by id: one of the kit's, a word
/// label, a character print).
class StickerPicture extends StatefulWidget {
  const StickerPicture(this.id, {super.key});
  final String id;

  @override
  State<StickerPicture> createState() => _StickerPictureState();
}

class _StickerPictureState extends State<StickerPicture> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(StickerPicture old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _load();
  }

  void _load() {
    final id = widget.id;
    final px = _stickerPixelsOf(id);
    if (px == null) {
      _show(null);
      return;
    }
    imageFromArgb(px.$1, px.$2, px.$3).then((i) {
      if (mounted && widget.id == id) {
        _show(i);
      } else {
        i.dispose();
      }
    });
  }

  void _show(ui.Image? i) {
    final old = _img;
    if (mounted) {
      setState(() => _img = i);
    } else {
      _img = i;
    }
    releaseImage(old);
  }

  @override
  void dispose() {
    releaseImage(_img);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: _img == null
        ? null
        : RawImage(
            image: _img,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
          ),
  );
}
