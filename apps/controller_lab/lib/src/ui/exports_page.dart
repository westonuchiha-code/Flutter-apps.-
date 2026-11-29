import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../mapping/exports.dart';
import '../mapping/store.dart';
import '../model/lab.dart';
import 'pad_canvas.dart';

/// Remembered export folders (saved with the settings, not shown there).
const retroarchFolderSetting = TextSetting(
  key: 'export.retroarch',
  title: 'RetroArch autoconfig folder',
);
const pcsx2FolderSetting = TextSetting(
  key: 'export.pcsx2',
  title: 'PCSX2 data folder',
);
const duckstationFolderSetting = TextSetting(
  key: 'export.duckstation',
  title: 'DuckStation data folder',
);

/// Where Documents is (tests point it at a temp folder).
Future<Directory> Function() documentsDirectory =
    getApplicationDocumentsDirectory;

TextSetting _emuSetting(Emulator e) => switch (e) {
  Emulator.pcsx2 => pcsx2FolderSetting,
  Emulator.duckstation => duckstationFolderSetting,
};

/// Hands the saved mappings to the programs that use them: the PC XMB
/// (a gamecontrollerdb.txt in Documents), RetroArch (autoconfig
/// profiles) and PCSX2 / DuckStation (their own mapping files). Says
/// exactly where each file went.
class ExportsPage extends StatefulWidget {
  const ExportsPage({
    super.key,
    required this.lab,
    this.documents,
    this.pickFolder,
  });

  final ControllerLab lab;

  /// The Documents folder (default: path_provider's; tests pass a temp).
  final Future<Directory> Function()? documents;

  /// Asks for a folder (default: the system's folder picker).
  final Future<String?> Function(String? initial)? pickFolder;

  @override
  State<ExportsPage> createState() => _ExportsPageState();
}

class _ExportsPageState extends State<ExportsPage> {
  Directory? _docs;
  final Map<String, String> _results = {};

  List<SavedMapping> get _items => widget.lab.mappings?.items ?? const [];

  @override
  void initState() {
    super.initState();
    (widget.documents ?? documentsDirectory)().then(
      (d) {
        if (mounted) setState(() => _docs = d);
      },
      onError: (Object e) {
        if (mounted) {
          setState(() => _results['xmb'] = 'No Documents folder: $e');
        }
      },
    );
  }

  SettingsStore get _settings => Shell.of(context).settings;

  String? _retroarchFolder() {
    final s = _settings.get(retroarchFolderSetting);
    if (s.isNotEmpty) return s;
    final found = findRetroarchAutoconfig();
    if (found != null) return found;
    final d = _docs;
    return d == null
        ? null
        : p.join(d.path, xmbFolder, 'RetroArch autoconfig sdl2');
  }

  String? _emuFolder(Emulator e) {
    final s = _settings.get(_emuSetting(e));
    if (s.isNotEmpty) return s;
    final d = _docs;
    if (d == null) return null;
    final guess = p.join(d.path, e.documentsFolder);
    return Directory(guess).existsSync() ? guess : null;
  }

  Future<void> _choose(TextSetting setting, String? current) async {
    final pick =
        widget.pickFolder ??
        (String? initial) => getDirectoryPath(initialDirectory: initial);
    final path = await pick(current);
    if (path == null || !mounted) return;
    setState(() => _settings.set(setting, path));
  }

  void _run(String key, String Function() job) {
    setState(() {
      try {
        _results[key] = job();
      } catch (e) {
        _results[key] = 'Could not write it: $e';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final none = items.isEmpty;
    final docs = _docs;
    final ra = _retroarchFolder();
    return Scaffold(
      appBar: AppBar(title: const Text('Exports')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _settings,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            children: [
              if (none)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'No saved mappings yet: make one first (open a '
                    'controller, Map buttons).',
                  ),
                )
              else
                Text(
                  '${items.length} saved mapping${items.length == 1 ? '' : 's'}: '
                  '${items.map((m) => m.name).join(', ')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              _Section(
                title: 'PC XMB (Godot 4.7, SDL3)',
                children: [
                  const Text(xmbNote),
                  const ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('The GDScript for it'),
                    children: [_CodeBox(xmbSnippet)],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton.icon(
                        onPressed: none || docs == null
                            ? null
                            : () => _run('xmb', () {
                                final f = writeXmbDb(docs, items);
                                return 'Wrote ${items.length} to ${f.path}';
                              }),
                        icon: const Icon(Icons.save_alt, size: 18),
                        label: const Text('Write gamecontrollerdb.txt'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => Clipboard.setData(
                          const ClipboardData(text: '$xmbNote\n\n$xmbSnippet'),
                        ),
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copy the note'),
                      ),
                    ],
                  ),
                  _Result(_results['xmb']),
                ],
              ),
              _Section(
                title: 'RetroArch (sdl2 controller driver)',
                children: [
                  const Text(
                    'One autoconfig profile per controller. In RetroArch: '
                    'Settings → Drivers → Controller: sdl2, then restart it. '
                    'It picks a profile by the controller\'s name and ids.',
                  ),
                  const SizedBox(height: 6),
                  _Folder(
                    path: ra,
                    onChoose: () => _choose(retroarchFolderSetting, ra),
                  ),
                  const SizedBox(height: 6),
                  FilledButton.icon(
                    onPressed: none || ra == null
                        ? null
                        : () => _run('retroarch', () {
                            final files = writeRetroarch(Directory(ra), items);
                            return 'Wrote:\n${files.map((f) => f.path).join('\n')}';
                          }),
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: const Text('Write .cfg files'),
                  ),
                  _Result(_results['retroarch']),
                ],
              ),
              _Section(
                title: 'PCSX2 and DuckStation',
                children: [
                  const Text(
                    'Both read SDL mapping files from their data folders '
                    '(usually Documents\\PCSX2 and Documents\\DuckStation): '
                    'PCSX2 game_controller_db.txt, DuckStation '
                    'gamecontrollerdb.txt. Copying puts your mappings into '
                    'that file and keeps everything else in it (the old '
                    'one stays as .bak). Restart the emulator after.',
                  ),
                  for (final e in Emulator.values) ...[
                    const SizedBox(height: 10),
                    Text(
                      e.title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    _Folder(
                      path: _emuFolder(e),
                      onChoose: () => _choose(_emuSetting(e), _emuFolder(e)),
                    ),
                    const SizedBox(height: 4),
                    FilledButton.tonalIcon(
                      onPressed: none || _emuFolder(e) == null
                          ? null
                          : () => _run(e.name, () {
                              final f = writeEmulatorDb(
                                e,
                                Directory(_emuFolder(e)!),
                                items,
                              );
                              return 'Wrote ${items.length} into ${f.path}';
                            }),
                      icon: const Icon(Icons.copy_all, size: 18),
                      label: Text('Copy ${e.fileName} there'),
                    ),
                    _Result(_results[e.name]),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 10),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    ),
  );
}

class _Folder extends StatelessWidget {
  const _Folder({required this.path, required this.onChoose});
  final String? path;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.folder_outlined, size: 18),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          path ?? 'No folder chosen',
          style: Theme.of(context).textTheme.bodySmall,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      TextButton(onPressed: onChoose, child: const Text('Choose…')),
    ],
  );
}

class _Result extends StatelessWidget {
  const _Result(this.text);
  final String? text;

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    final bad = text!.startsWith('Could not') || text!.startsWith('No ');
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SelectableText(
        text!,
        style: TextStyle(fontSize: 12, color: bad ? cs.error : cs.primary),
      ),
    );
  }
}

class _CodeBox extends StatelessWidget {
  const _CodeBox(this.code);
  final String code;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(6),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Text(
        code.replaceAll('\t', '    ').trimRight(),
        style: monoStyle(11),
      ),
    ),
  );
}
