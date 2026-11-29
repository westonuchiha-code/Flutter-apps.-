/// Cross saves: the Cross-Save repo's PROTOCOL.md, Android side. Per file,
/// compare this device's copy (L), the repo's (R) and what this device last
/// synced (S): take the repo's, send ours, delete it on the side that still
/// has exactly S when the other side deleted it, or call it a conflict and
/// change nothing. A change always beats a delete; deletes are held when a
/// folder looks missing or too much would go at once. A local save is backed
/// up before it is overwritten or deleted. Hashes are git blob SHA-1s, so the
/// repo's tree listing says what changed without downloading anything. The
/// PC's copy is CrossSave.gd (the repo's docs/from-pc/8-cross-save-pc).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// The tag in conflict copies' names (`<name>.from-repo-<stamp>.<ext>`).
const conflictTag = '.from-repo-';

/// Never synced, on any device (PROTOCOL.md): conflict copies, temp and
/// backup files.
const skipParts = [
  conflictTag,
  '.box-backup-',
  '.box-new',
  '.tmp',
  '.new',
  '.bak',
  'desktop.ini',
  'SRAM.raw',
  '.xs-new', // our own temp files
  '.xmb-new', // save_kit's CardStore (a change, mid-swap)
  '.xmb-old',
];

bool skipped(String name) => skipParts.any(name.contains);

/// A sync that would delete more than this share of a folder's known files
/// (and more than [dropFloor]) deletes nothing there (as the PC's
/// DROP_SHARE / DROP_FLOOR): more likely a missing drive or a moved folder
/// than the player deleting saves.
const dropShare = 0.5;
const dropFloor = 12;

/// Git's blob hash of [bytes] (what the repo's tree lists for each file).
String blobSha(List<int> bytes) {
  final header = utf8.encode('blob ${bytes.length}\u0000');
  return sha1.convert([...header, ...bytes]).toString();
}

/// One folder synced with one part of the repo, both ways.
class SyncMap {
  const SyncMap(
    this.repo,
    this.local, {
    this.exts = const [],
    this.skipDirs = const [],
    this.only,
    this.excludes = const [],
    this.renames = const {},
    this.repoOnly = const [],
    this.namePrefixes = const [],
  });

  /// This map limited to the files [names] (relative, '/').
  SyncMap limitedTo(Set<String> names) => SyncMap(
    repo,
    local,
    exts: exts,
    skipDirs: skipDirs,
    only: names,
    excludes: excludes,
    renames: renames,
    repoOnly: repoOnly,
    namePrefixes: namePrefixes,
  );

  /// Folder in the repo ("saves/retroarch").
  final String repo;

  /// Folder on this device.
  final String local;

  /// File types (lower case, no dot); empty: every file.
  final List<String> exts;

  /// Folder names left out.
  final List<String> skipDirs;

  /// Only these files (relative, '/' separators), on both sides; null:
  /// every file the other rules take. (The Pokéville app syncs only the
  /// Pokémon game saves it found under saves/retroarch.)
  final Set<String>? only;

  /// Folders inside [repo] (relative, '/') left out with all they hold,
  /// whatever their case: the parts other maps sync.
  final List<String> excludes;

  /// Local names for the first folder of a repo path (`pcsx2` → `PCSX2`),
  /// so files sit beside the menu's own `Saves/<Emulator>` folders.
  final Map<String, String> renames;

  /// First folders (repo names, any case) whose files on this device only
  /// count when the repo has them: other maps own what is there locally
  /// (the catch-all `saves` map must not send `Saves/PPSSPP/PSP/SYSTEM`).
  final List<String> repoOnly;

  /// When not empty, only file names starting with one of these (any case):
  /// Flycast's `vmu_save_A1.bin` and `dc_nvmem.bin`, not the BIOS beside
  /// them.
  final List<String> namePrefixes;

  /// Where [rel] (a path inside [repo]) is on this device.
  String localPath(String rel) {
    final parts = rel.split('/');
    if (parts.length > 1) parts[0] = renames[parts[0]] ?? parts[0];
    return p.joinAll([local, ...parts]);
  }

  /// The repo path (inside [repo]) of [localRel], a path inside [local]:
  /// [renames] the other way.
  String repoRel(String localRel) {
    final parts = localRel.split('/');
    if (parts.length > 1) {
      final low = parts[0].toLowerCase();
      for (final e in renames.entries) {
        if (e.value.toLowerCase() == low) {
          parts[0] = e.key;
          break;
        }
      }
    }
    return parts.join('/');
  }

  bool takes(String rel) {
    final low = rel.toLowerCase();
    if (excludes.any((e) => low.startsWith('${e.toLowerCase()}/'))) {
      return false;
    }
    final parts = rel.split('/');
    if (parts
        .take(parts.length - 1)
        .any((d) => d.startsWith('.') || skipDirs.contains(d))) {
      return false;
    }
    final name = parts.last;
    if (skipped(name)) return false;
    if (only != null && !only!.contains(rel)) return false;
    final lowName = name.toLowerCase();
    if (namePrefixes.isNotEmpty &&
        !namePrefixes.any((n) => lowName.startsWith(n.toLowerCase()))) {
      return false;
    }
    if (exts.isEmpty) return true;
    final ext = p.extension(name).toLowerCase().replaceFirst('.', '');
    return exts.contains(ext);
  }
}

/// The protocol's table (as the PC's CrossSave.decide). l / r / s: hashes of
/// this device's file, the repo's, and what was last synced ('' = none).
/// Returns none · same (record it) · take · send · conflict ·
/// drop_repo (deleted here, unchanged there: delete it from the repo) ·
/// drop_local (deleted on another device, unchanged here: delete ours,
/// backed up first). A delete never wins over a change.
String decide(String l, String r, String s) {
  if (l == r) return l.isEmpty ? 'none' : 'same';
  if (l.isEmpty) return r == s ? 'drop_repo' : 'take';
  if (r.isEmpty) return l == s ? 'drop_local' : 'send';
  if (l == s) return 'take';
  if (r == s) return 'send';
  return 'conflict';
}

/// The repo, as the sync needs it (GitHub, or a fake for tests).
abstract class SaveRepo {
  /// The branch's newest commit and its tree.
  Future<({String commit, String tree})> head();

  /// Every file under the tree: repo path → blob hash.
  Future<Map<String, String>> files(String tree);
  Future<Uint8List> blob(String sha);
  Future<String> putBlob(Uint8List bytes);

  /// A tree like [base] with [files] (path → blob hash) changed; a hash of
  /// '' deletes that path.
  Future<String> putTree(String base, Map<String, String> files);
  Future<String> commit(String message, String tree, String parent);

  /// Moves the branch to [commit]; false if someone pushed meanwhile.
  Future<bool> moveBranch(String commit);
}

/// A conflict waiting for the player.
class Conflict {
  const Conflict(this.key, this.local, this.copy, this.repoSha);
  final String key, local, copy, repoSha;

  Map<String, String> toJson() => {
    'key': key,
    'local': local,
    'copy': copy,
    'repoSha': repoSha,
  };
  static Conflict? fromJson(Object? j) => j is Map
      ? Conflict(
          '${j['key']}',
          '${j['local']}',
          '${j['copy']}',
          '${j['repoSha']}',
        )
      : null;
}

class SyncReport {
  final took = <String>[];
  final sent = <String>[];
  final conflicts = <Conflict>[];

  /// Deleted here because another device deleted them (backed up first).
  final dropped = <String>[];

  /// Deleted from the repo because they were deleted here.
  final removed = <String>[];

  /// Deletes held back (nothing deleted): a folder looked missing, or too
  /// much of it would have gone at once ([dropShare], [dropFloor]).
  int held = 0;

  /// The repo folders ([SyncMap.repo]) whose deletes were held.
  final heldFolders = <String>[];

  /// Newer saves (or deletes) from the repo a send-only sync left alone
  /// (relative names): the next full sync does them.
  final waiting = <String>[];
  String? error;
  bool get ok => error == null;

  /// Everything deleted to match the other devices, both sides.
  int get deleted => dropped.length + removed.length;

  /// A short line for the menu ('' = nothing worth saying).
  String get summary {
    final bits = <String>[
      if (took.isNotEmpty)
        '${took.length} save${took.length == 1 ? '' : 's'} from your other devices',
      if (sent.isNotEmpty) '${sent.length} sent',
      if (deleted > 0) '$deleted deleted to match (backed up)',
      if (held > 0)
        '$held delete${held == 1 ? '' : 's'} held: a folder looked missing or '
            'too much would go at once, nothing deleted',
      if (waiting.isNotEmpty)
        '${waiting.length} newer save${waiting.length == 1 ? '' : 's'} waiting',
      if (conflicts.isNotEmpty)
        'changed on both sides: ${p.basenameWithoutExtension(conflicts.first.key)}'
            '${conflicts.length > 1 ? ' and ${conflicts.length - 1} more' : ''}',
    ];
    if (bits.isEmpty) return error == null ? '' : 'Cross save: $error';
    return 'Cross save: ${bits.join(', ')}${error == null ? '' : ' ($error)'}';
  }
}

/// What a sync did, as lines for a panel (null: one was already running),
/// ending with [moments]: when the app syncs by itself.
List<String> syncReportLines(
  SyncReport? rep, {
  List<String> moments = syncMomentLines,
}) {
  if (rep == null) {
    return const ['A sync is already running; Sync Now shows how it went.'];
  }
  String plural(int n, String what) => '$n $what${n == 1 ? '' : 's'}';
  final names = [for (final t in rep.took) p.basenameWithoutExtension(t)];
  return [
    if (rep.took.isNotEmpty) ...[
      '${plural(rep.took.length, 'save')} arrived from your other devices:',
      for (final n in names.take(6)) '   $n',
      if (names.length > 6) '   and ${names.length - 6} more',
    ],
    if (rep.sent.isNotEmpty)
      '${plural(rep.sent.length, 'save')} from this device went to the repo.',
    if (rep.dropped.isNotEmpty)
      '${plural(rep.dropped.length, 'save')} deleted on your other devices '
          '${rep.dropped.length == 1 ? 'was' : 'were'} deleted here too '
          '(backed up first, in Backups).',
    if (rep.removed.isNotEmpty)
      '${plural(rep.removed.length, 'save')} deleted here '
          '${rep.removed.length == 1 ? 'was' : 'were'} deleted from the repo '
          '(its history keeps ${rep.removed.length == 1 ? 'it' : 'them'}).',
    if (rep.held > 0)
      '${plural(rep.held, 'delete')} held, nothing deleted: '
          '${rep.heldFolders.join(', ')} looked missing, or too much of it '
          'would have gone at once. Check the folder; the saves are still '
          'in the repo.',
    if (rep.conflicts.isNotEmpty)
      '${plural(rep.conflicts.length, 'save')} changed on both sides: pick '
          'which to keep in Cross Save › Changed on Both Sides.',
    if (rep.waiting.isNotEmpty)
      '${plural(rep.waiting.length, 'newer save')} from your other devices '
          '${rep.waiting.length == 1 ? 'is' : 'are'} waiting: '
          '${rep.waiting.length == 1 ? 'it arrives' : 'they arrive'} the next '
          'time saves are fetched.',
    if (rep.took.isEmpty &&
        rep.sent.isEmpty &&
        rep.deleted == 0 &&
        rep.held == 0 &&
        rep.conflicts.isEmpty &&
        rep.waiting.isEmpty &&
        rep.ok)
      'Everything is up to date: the repo has nothing this device is missing.',
    if (!rep.ok) 'Not finished: ${rep.error}',
    ...moments,
  ];
}

/// When the XMB Frontend syncs by itself (the default for
/// [syncReportLines]; an app with other moments passes its own).
const syncMomentLines = [
  'From now on it syncs by itself, both ways: when the menu opens, when the '
      'Save Manager or Pokéville opens and closes (and after each copy, move '
      'or delete), before and after a game, and when the menu goes to the '
      'background.',
  'Saves you change, move or delete here reach your other devices, and '
      'theirs arrive here. Anything replaced or deleted is backed up first; '
      'a save changed on both sides is never overwritten.',
];

/// Files under [m]'s local folder that it syncs, as repo paths inside
/// [SyncMap.repo] ('/' separators; [SyncMap.repoRel]).
List<String> localFiles(SyncMap m) {
  final dir = Directory(m.local);
  if (!dir.existsSync()) return [];
  final out = <String>[];
  final repoOnly = {for (final f in m.repoOnly) f.toLowerCase()};
  for (final e in dir.listSync(recursive: true, followLinks: false)) {
    if (e is! File) continue;
    final rel = m.repoRel(
      p.relative(e.path, from: m.local).replaceAll(r'\', '/'),
    );
    final first = rel.split('/');
    if (first.length > 1 && repoOnly.contains(first.first.toLowerCase())) {
      continue;
    }
    if (m.takes(rel)) out.add(rel);
  }
  return out;
}

String _stamp(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}${two(t.second)}';
}

/// State keys (never repo paths) holding what a take replaced: `~was/<key>`
/// = the hash of the local file the repo's copy went over.
const _wasPrefix = '~was/';

/// Writes [bytes] to [path] safely: a temp file, checked, then swapped in.
/// With [unchanged] (the hash [path] had when it was read, '' = no file),
/// nothing is swapped in if the file has changed since (the game or the
/// other app saved meanwhile): it throws instead. With [stop], nothing is
/// swapped in once it says so (checked last, right before the swap).
Future<void> _write(
  String path,
  Uint8List bytes, {
  String? unchanged,
  bool Function()? stop,
}) async {
  await Directory(p.dirname(path)).create(recursive: true);
  final tmp = File('$path.xs-new');
  await tmp.writeAsBytes(bytes, flush: true);
  final back = await tmp.readAsBytes();
  if (blobSha(back) != blobSha(bytes)) {
    await tmp.delete();
    throw const FileSystemException('the copy did not read back the same');
  }
  final f = File(path);
  if (unchanged != null) {
    final now = await f.exists() ? blobSha(await f.readAsBytes()) : '';
    if (now != unchanged) {
      await tmp.delete();
      throw const FileSystemException(
        'it changed on this device meanwhile, so it was left as it is',
      );
    }
  }
  if (stop?.call() ?? false) {
    await tmp.delete();
    throw const _Stopped();
  }
  // A rename replaces the old file in one step (Windows too): there is never
  // a moment without the save.
  await tmp.rename(path);
}

/// A take [crossSync] gave up on because its `stopTakes` said so.
class _Stopped implements Exception {
  const _Stopped();
}

/// One sync (PROTOCOL.md). [state] (repo path → hash last synced) is
/// updated in place; save it afterwards. [conflicts] holds the unresolved
/// ones from earlier syncs (kept, not copied again).
///
/// Deletes, as the PC's CrossSave.gd: a file deleted on one side while the
/// other still has exactly what was last synced is deleted there too (ours
/// backed up first; folders left empty go, up to the map's own folder) and
/// its S is forgotten. Per map, every delete is held (nothing deleted,
/// [SyncReport.held]) when this device's folder or the repo's is missing or
/// holds none of the map's files (a git tree has no empty folders, and the
/// menu makes its folders again by itself), or when more than [dropShare]
/// of the map's known files and more than [dropFloor] would go at once.
///
/// With [takes] false it only sends: nothing on this device is written
/// (no save replaced or deleted, no backup, no conflict copy). Saves the repo
/// has newer are left alone and not recorded, so the next full sync still
/// takes them ([SyncReport.waiting]); conflicts are still found and reported
/// (with a conflict copy only if an earlier full sync already left one, else
/// [Conflict.copy] is '').
///
/// [stopTakes]: once it returns true, no more saves are replaced or deleted
/// here (checked right before each swap); the rest wait like a send-only
/// sync's. The XMB sets it when it stops waiting and starts a game.
Future<SyncReport> crossSync({
  required SaveRepo repo,
  required List<SyncMap> maps,
  required Map<String, String> state,
  required String device,
  required String backups,
  DateTime? now,
  bool takes = true,
  bool Function()? stopTakes,
}) async {
  final rep = SyncReport();
  final stamp = _stamp(now ?? DateTime.now());
  bool stopped() => stopTakes?.call() ?? false;
  void wait(String rel) {
    if (!rep.waiting.contains(rel)) rep.waiting.add(rel);
  }

  for (var attempt = 0; attempt < 2; attempt++) {
    final ({String commit, String tree}) head;
    final Map<String, String> remote;
    try {
      head = await repo.head();
      remote = await repo.files(head.tree);
    } catch (e) {
      rep.error = "couldn't reach GitHub ($e)";
      return rep;
    }
    final send = <String, (String rel, Uint8List bytes, String sha)>{};
    final drop = <String, String>{}; // repo path → rel, deleted from the repo
    rep.conflicts.clear(); // this pass lists them again
    rep.waiting.clear();
    rep.held = 0;
    rep.heldFolders.clear();
    // The repo's names in lower case: a local save named like one of them
    // but for case is the same save on a case-blind disk (Android's shared
    // storage, Windows). Sending it would put two names in the repo that
    // overwrite each other on the PC.
    final lower = {for (final k in remote.keys) k.toLowerCase(): k};
    for (final m in maps) {
      final here = localFiles(m);
      final names = <String>{...here};
      final prefix = '${m.repo}/';
      var inRepo = 0;
      for (final key in remote.keys) {
        if (key.startsWith(prefix)) {
          final rel = key.substring(prefix.length);
          if (m.takes(rel)) {
            names.add(rel);
            inRepo++;
          }
        }
      }
      // The table for the whole folder first: its deletes may be held.
      final plan = <String, (String what, String l, String r)>{};
      var drops = 0, known = 0;
      for (final rel in names) {
        final key = '${m.repo}/$rel';
        final lf = File(m.localPath(rel));
        final l = await lf.exists() ? blobSha(await lf.readAsBytes()) : '';
        final r = remote[key] ?? '';
        final s = state[key] ?? '';
        final what = decide(l, r, s);
        plan[rel] = (what, l, r);
        if (s.isNotEmpty) known++;
        if (what.startsWith('drop_')) drops++;
      }
      // A missing folder on either side, or most of it gone at once: delete
      // nothing here this time.
      final hold =
          here.isEmpty ||
          inRepo == 0 ||
          (drops > dropFloor && drops > known * dropShare);
      for (final rel in names) {
        final key = '${m.repo}/$rel';
        final lp = m.localPath(rel);
        final lf = File(lp);
        var (what, l, r) = plan[rel]!;
        if (hold && what.startsWith('drop_')) {
          rep.held++;
          if (!rep.heldFolders.contains(m.repo)) rep.heldFolders.add(m.repo);
          continue;
        }
        final other = lower[key.toLowerCase()];
        if (what == 'send' && r.isEmpty && other != null && other != key) {
          rep.error ??=
              '$rel is named ${other.substring(prefix.length)} in the repo: '
              'rename it here to match (it was not sent)';
          continue;
        }
        // The emulator wrote back the copy a take replaced (it was still
        // open with the old save): that is not a new save, so it isn't sent
        // over the other device's. The player picks.
        if (what == 'send' && r.isNotEmpty && state['$_wasPrefix$key'] == l) {
          what = 'conflict';
        }
        if ((what == 'take' || what == 'drop_local') && (!takes || stopped())) {
          // Left for the next full sync: nothing written, nothing recorded.
          wait(rel);
          continue;
        }
        switch (what) {
          case 'same':
            state[key] = l;
          case 'take':
            try {
              final bytes = await repo.blob(r);
              if (blobSha(bytes) != r) {
                throw const FormatException('bad download');
              }
              if (stopped()) throw const _Stopped();
              if (l.isNotEmpty) {
                await _write(
                  p.joinAll([backups, stamp, ...key.split('/')]),
                  await lf.readAsBytes(),
                );
              }
              await _write(lp, bytes, unchanged: l, stop: stopTakes);
              state[key] = r;
              if (l.isEmpty) {
                state.remove('$_wasPrefix$key');
              } else {
                state['$_wasPrefix$key'] = l;
              }
              if (!rep.took.contains(rel)) rep.took.add(rel);
            } on _Stopped {
              wait(rel);
            } catch (e) {
              rep.error ??= 'could not take $rel ($e)';
            }
          case 'drop_local':
            try {
              final bytes = await lf.readAsBytes();
              if (blobSha(bytes) != l) throw const _Changed();
              await _write(
                p.joinAll([backups, stamp, ...key.split('/')]),
                bytes,
              );
              if (stopped()) throw const _Stopped();
              // Read again right before: a game that saved meanwhile wins.
              if (blobSha(await lf.readAsBytes()) != l) throw const _Changed();
              await lf.delete();
              state
                ..remove(key)
                ..remove('$_wasPrefix$key');
              if (!rep.dropped.contains(rel)) rep.dropped.add(rel);
              _prune(p.dirname(lp), m.local);
            } on _Stopped {
              wait(rel);
            } catch (e) {
              rep.error ??= 'could not delete $rel to match ($e)';
            }
          case 'drop_repo':
            drop[key] = rel;
          case 'send':
            try {
              final bytes = await lf.readAsBytes();
              // Changed since the table was made: the next sync sends it.
              if (blobSha(bytes) == l) send[key] = (rel, bytes, l);
            } catch (e) {
              rep.error ??= 'could not read $rel ($e)';
            }
          case 'conflict':
            try {
              final copy = takes
                  ? await _keepRepoCopy(repo, lp, r, stamp)
                  : await _findRepoCopy(lp, r) ?? '';
              rep.conflicts.add(Conflict(key, lp, copy, r));
            } catch (e) {
              rep.error ??= 'could not keep the other copy of $rel ($e)';
            }
        }
      }
    }
    if (send.isEmpty && drop.isEmpty) return rep;
    try {
      final files = <String, String>{};
      for (final e in send.entries) {
        files[e.key] = await repo.putBlob(e.value.$2);
      }
      for (final key in drop.keys) {
        files[key] = '';
      }
      final tree = await repo.putTree(head.tree, files);
      final names = <String>[];
      for (final v in send.values) {
        final b = p.basenameWithoutExtension(v.$1.split('/').last);
        if (!names.contains(b)) names.add(b);
      }
      final n = drop.length;
      final gone = 'deleted $n file${n == 1 ? '' : 's'}';
      final message = names.isEmpty
          ? '$device: $gone'
          : '$device: ${names.take(6).join(', ')}'
                '${names.length > 6 ? ' and ${names.length - 6} more' : ''}'
                '${n > 0 ? ' ($gone)' : ''}';
      final commit = await repo.commit(message, tree, head.commit);
      if (await repo.moveBranch(commit)) {
        for (final e in send.entries) {
          state[e.key] = e.value.$3;
          state.remove('$_wasPrefix${e.key}');
          rep.sent.add(e.value.$1);
        }
        for (final e in drop.entries) {
          state
            ..remove(e.key)
            ..remove('$_wasPrefix${e.key}');
          rep.removed.add(e.value);
        }
        return rep;
      }
      // Someone pushed meanwhile: read the repo again and redo the table.
    } catch (e) {
      rep.error = "saved here, but couldn't send to GitHub yet ($e)";
      return rep;
    }
  }
  rep.error = "the repo kept changing; try again";
  return rep;
}

/// A file a delete was about to remove changed meanwhile: it stays.
class _Changed implements Exception {
  const _Changed();
  @override
  String toString() => 'it changed on this device meanwhile, so it stays';
}

/// Empty folders a delete left go too (a PS3 save is a folder), up to
/// [root] (the map's own folder, which stays).
void _prune(String dir, String root) {
  final top = p.normalize(root);
  var d = p.normalize(dir);
  while (p.isWithin(top, d)) {
    try {
      final here = Directory(d);
      if (!here.existsSync() || here.listSync().isNotEmpty) return;
      here.deleteSync();
    } catch (_) {
      return;
    }
    d = p.dirname(d);
  }
}

/// The conflict copy of [local] an earlier sync left with the repo's
/// [r], or null.
Future<String?> _findRepoCopy(String local, String r) async {
  final dir = Directory(p.dirname(local));
  final base = p.basenameWithoutExtension(local);
  if (await dir.exists()) {
    await for (final e in dir.list()) {
      final n = p.basename(e.path);
      if (e is File && n.startsWith('$base$conflictTag')) {
        if (blobSha(await e.readAsBytes()) == r) return e.path;
      }
    }
  }
  return null;
}

/// The repo's side of a conflict goes next to ours, once.
Future<String> _keepRepoCopy(
  SaveRepo repo,
  String local,
  String r,
  String stamp,
) async {
  final found = await _findRepoCopy(local, r);
  if (found != null) return found;
  final dir = Directory(p.dirname(local));
  final base = p.basenameWithoutExtension(local);
  final ext = p.extension(local);
  final copy = p.join(dir.path, '$base$conflictTag$stamp$ext');
  final bytes = await repo.blob(r);
  if (blobSha(bytes) != r) throw const FormatException('bad download');
  await _write(copy, bytes);
  return copy;
}

/// The player keeps this device's copy: the other one goes to backups and
/// the next sync sends ours.
Future<void> keepLocal(
  Conflict c,
  Map<String, String> state,
  String backups,
) async {
  final copy = File(c.copy);
  if (await copy.exists()) {
    final dest = p.join(backups, 'conflicts', p.basename(c.copy));
    await Directory(p.dirname(dest)).create(recursive: true);
    await copy.copy(dest);
    await copy.delete();
  }
  // R is now "what we last synced", so ours (changed) gets sent.
  state[c.key] = c.repoSha;
  state.remove('$_wasPrefix${c.key}');
}

/// The player takes the other device's copy: ours is backed up and replaced.
/// A conflict a send-only sync found has no copy ([Conflict.copy] ''): then
/// [download] (the repo's bytes, [Conflict.repoSha]) is used instead.
Future<void> keepOther(
  Conflict c,
  Map<String, String> state,
  String backups,
  DateTime now, {
  Uint8List? download,
}) async {
  final copy = File(c.copy);
  final bytes = c.copy.isEmpty && download != null
      ? download
      : await copy.readAsBytes();
  if (blobSha(bytes) != c.repoSha) {
    throw FileSystemException(
      "the other device's copy isn't the repo's any more, so nothing was "
      'changed (the next sync makes a new one)',
      c.copy,
    );
  }
  final local = File(c.local);
  if (await local.exists()) {
    await _write(
      p.joinAll([backups, _stamp(now), ...c.key.split('/')]),
      await local.readAsBytes(),
    );
  }
  await _write(c.local, bytes);
  if (c.copy.isNotEmpty) await copy.delete();
  state[c.key] = blobSha(bytes);
  state.remove('$_wasPrefix${c.key}');
}
