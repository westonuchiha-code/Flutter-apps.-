/// The whole save manager as one widget: Android's all-files access
/// first, then the screen over the cards found. The Save Manager app shows
/// it as its home; the XMB Frontend pushes it from its Memory Card row.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_kit/save_kit.dart';

import '../art/art.dart';
import '../controller.dart';
import '../host.dart';
import 'access_page.dart';
import 'screen.dart';

/// Builds the config (tests and hosts with their own folders).
typedef ConfigMaker = Future<SaveManagerConfig> Function(
  List<String> extra,
  EmulatorCheck? check,
);

class SaveManagerHome extends StatefulWidget {
  const SaveManagerHome({
    super.key,
    this.extraFolders = '',
    this.sort = 0,
    this.games = const [],
    this.played = const {},
    this.onGame,
    this.onStartSave,
    this.startSystems = const {},
    this.onLeave,
    this.actions = const [],
    this.onTick,
    this.makeConfig,
    this.runner,
    this.showHints,
    this.onCardsChanged,
    this.refresh,
  });

  /// More folders to read, one per line or split by `;`.
  final String extraFolders;

  /// [MemoryCardState.sorts] index.
  final int sort;

  /// The host's game library (names saves, Start game, play time).
  final List<LibraryGame> games;
  final Map<String, PlayStats> played;

  /// Start game: the host starts it (null: a notice says it can't here).
  final void Function(String gameId)? onGame;

  /// Start game for a host with no library (the Save Manager app hands it
  /// to the XMB Frontend): every save of [startSystems] (empty: any) that
  /// the library didn't match offers Start game, and this hears the save.
  /// What it returns, if anything, shows as a notice.
  final Future<String?> Function(CardSave save)? onStartSave;
  final Set<String> startSystems;

  /// B with nowhere further back.
  final VoidCallback? onLeave;

  /// Buttons in the corner (settings, about...).
  final List<Widget> actions;

  /// A confirm or move happened (haptics).
  final VoidCallback? onTick;

  final ConfigMaker? makeConfig;
  final BackgroundRunner? runner;
  final bool? showHints;

  /// A copy, move, delete... changed cards (the XMB syncs them right away).
  final VoidCallback? onCardsChanged;

  /// Cards may have changed outside the screen (a sync brought or deleted
  /// some): each notification reads them again.
  final Listenable? refresh;

  @override
  State<SaveManagerHome> createState() => _SaveManagerHomeState();
}

class _SaveManagerHomeState extends State<SaveManagerHome>
    with WidgetsBindingObserver {
  SaveManagerController? _c;
  bool? _access;

  /// What starting up is doing now, shown until the screen is ready (a
  /// silent blank screen tells nobody anything).
  String _step = 'Checking storage access';

  /// Why starting up failed (null = it hasn't).
  String? _error;
  final EmulatorCheck? _check = Platform.isAndroid ? EmulatorCheck() : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.refresh?.addListener(_refreshed);
    unawaited(_checkAccess());
  }

  void _refreshed() => _c?.refresh();

  @override
  void didUpdateWidget(SaveManagerHome old) {
    super.didUpdateWidget(old);
    if (old.sort != widget.sort) {
      final c = _c;
      if (c != null) {
        c.state.sort = widget.sort;
        c.refresh();
      }
    }
    if (old.refresh != widget.refresh) {
      old.refresh?.removeListener(_refreshed);
      widget.refresh?.addListener(_refreshed);
    }
    if (old.extraFolders != widget.extraFolders && _access == true) {
      unawaited(_build());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.refresh?.removeListener(_refreshed);
    _c?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_access == false) {
      unawaited(_checkAccess());
    } else {
      _c?.refresh(); // an emulator may have changed the cards meanwhile
    }
  }

  Future<void> _checkAccess() async {
    _say('Checking storage access');
    bool ok;
    try {
      ok =
          widget.makeConfig != null ||
          await hasAllFiles().timeout(const Duration(seconds: 10));
    } catch (e) {
      _fail('Checking storage access failed: $e');
      return;
    }
    if (!mounted) return;
    final was = _access;
    setState(() => _access = ok);
    if (ok && was != true) unawaited(_build());
  }

  void _say(String step) {
    if (mounted) setState(() => _step = step);
  }

  void _fail(String why) {
    debugPrint('Save Manager: $why');
    if (mounted) setState(() => _error = why);
  }

  Future<void> _build() async {
    _error = null;
    final SaveManagerConfig config;
    try {
      final extra = splitFolders(widget.extraFolders);
      final make = widget.makeConfig;
      if (make != null) {
        config = await make(extra, _check);
      } else {
        _say('Finding the storage');
        final at = await resolvePlaces().timeout(const Duration(seconds: 10));
        _say('Looking for the emulators\' folders');
        config = appConfigFor(
          at,
          extra: extra,
          check: _check,
          games: widget.games,
          played: widget.played,
        );
      }
    } catch (e) {
      _fail('$_step failed: $e');
      return;
    }
    if (!mounted) return;
    final c = SaveManagerController(
      config,
      runner: widget.runner,
      check: _check,
      onCardsChanged: widget.onCardsChanged,
      onSound: (cue) {
        if (cue == 'confirm' || cue == 'move') widget.onTick?.call();
      },
    );
    c.state.sort = widget.sort;
    if (widget.onStartSave != null) c.addListener(() => _markStartable(c));
    final old = _c;
    setState(() => _c = c);
    old?.dispose();
  }

  /// Saves Start game hands to [SaveManagerHome.onStartSave], by the
  /// stand-in game id they're given.
  final _startable = <String, CardSave>{};
  static const _startTag = 'start-save:';

  /// The saves on show get a stand-in game id, so their options offer
  /// Start game and A hands it to [_game].
  void _markStartable(SaveManagerController c) {
    final only = widget.startSystems;
    _startable.clear();
    for (final s in c.state.saves) {
      if (s.gameId.isEmpty && (only.isEmpty || only.contains(s.system))) {
        s.gameId = '$_startTag${identityHashCode(s)}';
      }
      if (s.gameId.startsWith(_startTag)) _startable[s.gameId] = s;
    }
  }

  void _game(String gameId) {
    final save = _startable[gameId];
    final start = widget.onStartSave;
    if (save == null || start == null) {
      widget.onGame?.call(gameId);
      return;
    }
    unawaited(
      start(save).then((notice) {
        if (mounted && notice != null && notice.isNotEmpty) {
          _c?.showNotice(notice);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    Widget body;
    if (_access == false) {
      body = AccessPage(
        onAllow: () => unawaited(requestAllFiles()),
        onCheck: () => unawaited(_checkAccess()),
      );
    } else if (c == null) {
      body = MemoryBackdrop(child: _starting());
    } else {
      body = SaveManagerScreen(
        key: ObjectKey(c),
        controller: c,
        showHints: widget.showHints,
        actions: widget.actions,
        onGame: widget.onStartSave != null ? _game : widget.onGame,
        onLeave: widget.onLeave,
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(backgroundColor: const Color(0xFF0B0D3A), body: body),
    );
  }

  /// Until the screen is ready: what it's doing, or what went wrong with a
  /// way to try again and a way back.
  Widget _starting() {
    final error = _error;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error == null) ...[
                const SizedBox.square(
                  dimension: 28,
                  child: CircularProgressIndicator(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                Text(
                  '$_step...',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ] else ...[
                const Text(
                  "The Save Manager couldn't start",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                      autofocus: true,
                      onPressed: () {
                        // _access back to "not checked", so the check goes
                        // on to start the screen again
                        setState(() {
                          _error = null;
                          _access = null;
                        });
                        unawaited(_checkAccess());
                      },
                      child: const Text('Try again'),
                    ),
                    if (widget.onLeave != null)
                      OutlinedButton(
                        onPressed: widget.onLeave,
                        child: const Text('Back'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
