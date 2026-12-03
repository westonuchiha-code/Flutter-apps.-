import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';

/// Lets go of GPU pictures late: a [ui.Image] (or an [ui.ImageShader] made
/// from one) that has been drawn may still be read by the graphics
/// driver's own worker threads well after Flutter has finished the frame.
/// Disposing it then frees memory the driver still uses (seen as an
/// access violation inside NVIDIA's D3D11 driver while stepping through
/// faces). So nothing that may have been drawn is disposed straight away:
/// it goes here, and is disposed only once at least [minAge] has passed
/// *and* at least [minFrames] frames have been drawn since.
///
/// Pictures waiting here past that age are kept while they fit in
/// [budgetBytes] (they are small; keeping them is cheap) and only the
/// oldest are disposed when the budget is passed, or once they reach
/// [maxAge].
class ImageReleaser {
  /// [clock] is for tests; a releaser other than [instance] counts frames
  /// only when told ([frame]).
  ImageReleaser({DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  /// The one every engine3d part (and the apps) use: it counts the
  /// scheduler's frames itself.
  static final instance = ImageReleaser();

  /// The time (tests may replace it, on [instance] too).
  DateTime Function() clock;

  /// The least time between letting go of a picture and disposing it.
  Duration minAge = const Duration(seconds: 2);

  /// The least frames drawn between letting go and disposing.
  int minFrames = 120;

  /// Bytes of old pictures (past [minAge] and [minFrames]) kept anyway.
  int budgetBytes = 256 << 20;

  /// Old pictures are disposed at this age even within the budget.
  Duration maxAge = const Duration(seconds: 60);

  final _queue = <_Held>[];
  int _frames = 0;
  int _bytes = 0;
  bool _hooked = false;

  /// Frames counted so far.
  int get frames => _frames;

  /// Things waiting to be disposed.
  int get pending => _queue.length;

  /// Bytes waiting to be disposed (images only).
  int get bytes => _bytes;

  /// Disposed so far (for tests and logs).
  int disposed = 0;

  /// Handles waiting here (each is disposed once, however often it is
  /// let go).
  final _images = Set<ui.Image>.identity();

  /// Disposes [image] later (null, an image already waiting here and,
  /// with asserts on, one already disposed are ignored).
  void releaseImage(ui.Image? image) {
    if (image == null || isDisposed(image) || !_images.add(image)) return;
    final b = image.width * image.height * 4;
    _add(
      _Held(
        () {
          _images.remove(image);
          if (!isDisposed(image)) image.dispose();
        },
        b,
        clock(),
        _frames,
      ),
    );
  }

  /// Whether [image] is known to be disposed. Only debug builds can
  /// tell: [ui.Image.debugDisposed] throws a StateError in profile and
  /// release builds, so it is read only inside an assert (false there).
  /// (Reading it directly made every release build's character and option
  /// pictures fail: the first picture let go threw.)
  static bool isDisposed(ui.Image image) {
    var disposed = false;
    assert(() {
      disposed = image.debugDisposed;
      return true;
    }());
    return disposed;
  }

  /// Disposes [shader] later.
  void releaseShader(ui.ImageShader? shader) {
    if (shader == null) return;
    _add(_Held(shader.dispose, 0, clock(), _frames));
  }

  /// Runs [dispose] later, counting [bytes] against the budget.
  void releaseLater(void Function() dispose, {int bytes = 0}) =>
      _add(_Held(dispose, bytes, clock(), _frames));

  void _add(_Held h) {
    _queue.add(h);
    _bytes += h.bytes;
    _hookFrames();
  }

  /// Counts a frame drawn and disposes what is old enough (called by
  /// the scheduler each frame; tests call it themselves).
  void frame() {
    _frames++;
    sweep();
  }

  /// Disposes, oldest first, what is past [minAge] and [minFrames] and
  /// either over the budget or past [maxAge].
  void sweep() {
    if (_queue.isEmpty) return;
    final now = clock();
    while (_queue.isNotEmpty) {
      final h = _queue.first;
      final age = now.difference(h.at);
      final old = age >= minAge && _frames - h.frame >= minFrames;
      if (!old) break;
      if (_bytes <= budgetBytes && age < maxAge) break;
      _queue.removeAt(0);
      _bytes -= h.bytes;
      try {
        h.dispose();
      } catch (_) {}
      disposed++;
    }
  }

  /// Disposes everything now: only when nothing can still be drawing
  /// (tests, the app closing).
  void flushAll() {
    for (final h in _queue) {
      try {
        h.dispose();
      } catch (_) {}
      disposed++;
    }
    _queue.clear();
    _images.clear();
    _bytes = 0;
  }

  void _hookFrames() {
    if (_hooked || !identical(this, instance)) return;
    try {
      SchedulerBinding.instance.addPersistentFrameCallback((_) => frame());
      _hooked = true;
    } catch (_) {
      // No binding yet (pure Dart tests): frames are counted once one is.
    }
  }
}

class _Held {
  _Held(this.dispose, this.bytes, this.at, this.frame);
  final void Function() dispose;
  final int bytes;
  final DateTime at;
  final int frame;
}

/// Disposes [image] once the GPU is surely done with it (see
/// [ImageReleaser]).
void releaseImage(ui.Image? image) =>
    ImageReleaser.instance.releaseImage(image);
