import 'dart:async';

import 'controller.dart';
import 'cross_save.dart';

/// When an app syncs by itself (PROTOCOL.md's "When", the owner's rule of
/// 2026-11-29: "wherever I open it, it syncs, and my edits are there"):
/// full two-way syncs when the app opens, when a saves screen (Save
/// Manager, Pokéville) opens and closes and after each change made there,
/// before and after a game, and when the app goes to the background. Every
/// one goes through [CrossSaveController.request], so two never run at
/// once.
///
/// Never while an emulator may hold the files: Android can't see other
/// apps, so from the moment a game is started from here ([beforeGame])
/// until the app is back in front ([afterGame]) nothing syncs by itself,
/// and the sync before a game replaces nothing more once the game starts.
/// (A take an emulator left open later writes over is caught by the sync's
/// own check: a conflict, never sent.)
class AutoSync {
  AutoSync(this.controller, {this.onReport, this.gameWait = defaultGameWait});

  final CrossSaveController controller;

  /// Hears every report (a toast, a rescan, a screen refresh).
  final void Function(SyncReport rep)? onReport;

  /// How long the sync before a game may take before the game starts
  /// anyway (no connection).
  final Duration gameWait;

  static const defaultGameWait = Duration(seconds: 12);

  /// A game was started from here and the app hasn't come back since.
  bool get gameOpen => _gameOpen;
  bool _gameOpen = false;

  /// The app opened (or came back to the front without a game).
  Future<SyncReport?> opened() => _go();

  /// A saves screen opened or closed, or something on it changed.
  Future<SyncReport?> screenOpened() => _go();
  Future<SyncReport?> screenClosed() => _go();
  Future<SyncReport?> changed() => _go();

  /// The app went to the background (Android: hidden / paused). Skipped
  /// while a game started from here is open: the emulator has the saves.
  /// Quick and safe if the app is then stopped: every write is a temp file
  /// swapped in, and the next sync finishes what this one didn't.
  Future<SyncReport?> background() => _gameOpen ? Future.value() : _go();

  /// Right before a game starts: gets the newest saves, waiting for a sync
  /// already running, [gameWait] at most in all; from then on nothing more
  /// is replaced (a save mid-swap still finishes or is left as it was), so
  /// nothing changes under the game. From here until [afterGame] nothing
  /// syncs by itself.
  Future<SyncReport?> beforeGame() async {
    _gameOpen = true;
    final c = controller;
    if (!c.ready) return null;
    var started = false;
    SyncReport? rep;
    try {
      rep = await () async {
        for (var i = 0; i < 3; i++) {
          await c.whenIdle();
          final r = await c.sync(stopTakes: () => started);
          if (r != null) return r;
        }
        return null;
      }().timeout(gameWait);
    } catch (_) {}
    started = true;
    if (rep != null) onReport?.call(rep);
    return rep;
  }

  /// The game couldn't start after all.
  void gameNotStarted() => _gameOpen = false;

  /// Back in the app after a game: what it saved goes out, and the rest
  /// comes in.
  Future<SyncReport?> afterGame() {
    _gameOpen = false;
    return _go();
  }

  Future<SyncReport?> _go() async {
    final rep = await controller.request();
    if (rep != null) onReport?.call(rep);
    return rep;
  }
}
