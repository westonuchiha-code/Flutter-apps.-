// Live sound: the tracker engine runs in flutter_soloud's real-time stream
// isolate; the UI sends it the song and commands, and hears back where the
// playback is plus the channel scopes.
// The real-time stream API of flutter_soloud is experimental; the package
// version is pinned in pubspec.yaml.
// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import '../engine/render.dart';
import '../engine/tracker_engine.dart';
import '../model/song.dart';

class SongMsg {
  const SongMsg(this.song);
  final Song song;
}

class PlayMsg {
  const PlayMsg(this.order, this.row, this.pattern);
  final int order, row;
  final bool pattern;
}

class StopMsg {
  const StopMsg();
}

class NoteMsg {
  const NoteMsg(this.channel, this.note, this.inst);
  final int channel, note, inst;
}

class OffMsg {
  const OffMsg(this.channel);
  final int channel;
}

class MuteMsg {
  const MuteMsg(this.muted);
  final Set<int> muted;
}

/// Where the player is (sent when the row changes).
class PosEvent {
  const PosEvent(this.playing, this.order, this.row);
  final bool playing;
  final int order, row;
}

class ScopeEvent {
  const ScopeEvent(this.scopes);
  final List<Float32List> scopes;
}

abstract class TrackerOutput {
  Future<void> init();
  void send(Object message);
  Stream<Object> get events;
  Future<void> dispose();
}

/// Applies a message to an engine (shared by the live and test outputs).
void applyMessage(TrackerEngine e, Object? m) {
  switch (m) {
    case SongMsg(:final song):
      e.setSong(song);
    case PlayMsg(:final order, :final row, :final pattern):
      e.play(order: order, row: row, pattern: pattern);
    case StopMsg():
      e.stop();
    case NoteMsg(:final channel, :final note, :final inst):
      e.jamOn(channel, note, inst);
    case OffMsg(:final channel):
      e.jamOff(channel);
    case MuteMsg(:final muted):
      e.muted
        ..clear()
        ..addAll(muted);
  }
}

class _State {
  TrackerEngine? engine;
  bool lastPlaying = false;
  int lastOrder = -1, lastRow = -1;
  int scopeCount = 0;
}

int _feed(Float32List out, int frames, _State s, void Function(Object?) emit) {
  final e = s.engine ??= TrackerEngine(renderRate.toDouble());
  e.render(out, frames);
  if (e.playing != s.lastPlaying ||
      e.order != s.lastOrder ||
      e.row != s.lastRow) {
    s
      ..lastPlaying = e.playing
      ..lastOrder = e.order
      ..lastRow = e.row;
    emit(PosEvent(e.playing, e.order, e.row));
  }
  s.scopeCount += frames;
  if (s.scopeCount >= 1600 && e.song != null) {
    s.scopeCount = 0;
    emit(ScopeEvent(e.scopes()));
  }
  return frames;
}

void _update(_State current, _State next) {}

void _message(_State s, Object? m) {
  applyMessage(s.engine ??= TrackerEngine(renderRate.toDouble()), m);
}

class SoLoudTrackerOutput implements TrackerOutput {
  RealtimeStreamFeeder<_State>? _feeder;
  final _events = StreamController<Object>.broadcast();
  final _pending = <Object>[];

  @override
  Stream<Object> get events => _events.stream;

  @override
  Future<void> init() async {
    final soloud = SoLoud.instance;
    if (!soloud.isInitialized) {
      await soloud.init(sampleRate: renderRate, bufferSize: 512);
    }
    final stream = soloud.setRealtimeStream(
      sampleRate: renderRate,
      channels: Channels.stereo,
      format: BufferType.f32le,
      bufferFrames: 8192,
    );
    final handle = soloud.play(stream.source);
    stream.bindActiveVoice(handle);
    _feeder = await stream.startFloat32Feeder<_State>(
      initialState: _State(),
      onFeed: _feed,
      onStateUpdate: _update,
      onMessage: _message,
      onUiEvent: (e) {
        if (e != null && !_events.isClosed) _events.add(e);
      },
      chunkFrames: 256,
    );
    for (final m in _pending) {
      _feeder!.sendMessage(m);
    }
    _pending.clear();
  }

  @override
  void send(Object message) {
    final f = _feeder;
    f == null ? _pending.add(message) : f.sendMessage(message);
  }

  @override
  Future<void> dispose() async {
    await _feeder?.dispose();
    _feeder = null;
    await _events.close();
  }
}

/// No sound (tests, or a device without audio): keeps an engine so the
/// position still moves when [pump] is called.
class SilentOutput implements TrackerOutput {
  final engine = TrackerEngine(renderRate.toDouble());
  final _events = StreamController<Object>.broadcast();
  final sent = <Object>[];

  @override
  Future<void> init() async {}

  @override
  void send(Object message) {
    sent.add(message);
    applyMessage(engine, message);
  }

  @override
  Stream<Object> get events => _events.stream;

  /// Runs [frames] video frames and reports the position.
  void pump(int frames) {
    for (var i = 0; i < frames; i++) {
      engine.stepFrame();
    }
    _events.add(PosEvent(engine.playing, engine.order, engine.row));
  }

  @override
  Future<void> dispose() => _events.close();
}
