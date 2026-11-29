import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../mapping/mapping.dart';
import '../mapping/store.dart';
import '../model/controls.dart';
import '../model/lab.dart';
import 'pad_canvas.dart';
import 'exports_page.dart';

/// The owner's saved mappings (the app's gamecontrollerdb.txt), with
/// delete, and the way to the exports.
class MappingsPage extends StatelessWidget {
  const MappingsPage({super.key, required this.lab, this.documents});

  final ControllerLab lab;

  /// Passed on to [ExportsPage] (tests).
  final Future<Directory> Function()? documents;

  Future<void> _delete(BuildContext context, SavedMapping m) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this mapping?'),
        content: Text(m.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    lab.deleteMapping(m);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Deleted. SDL keeps using it until Controller Lab restarts.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved mappings'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ExportsPage(lab: lab, documents: documents),
              ),
            ),
            icon: const Icon(Icons.ios_share),
            label: const Text('Exports'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: lab,
          builder: (context, _) {
            final store = lab.mappings;
            final items = store?.items ?? const <SavedMapping>[];
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              children: [
                Text(
                  store == null
                      ? 'Mappings are not available here.'
                      : 'Kept in ${store.file.path} and given to SDL each '
                            'time Controller Lab starts.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No mappings yet. Open a controller and tap Map '
                      'buttons (the tune icon next to Test / Raw / Info).',
                    ),
                  ),
                for (final m in items)
                  _MappingCard(m, () => _delete(context, m)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MappingCard extends StatelessWidget {
  const _MappingCard(this.m, this.onDelete);

  final SavedMapping m;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (vid, pid) = guidIds(m.guid);
    final info = [
      m.kind?.title ?? 'Custom',
      if (vid != 0 || pid != 0)
        '${ControllerInfo.hex4(vid)}:${ControllerInfo.hex4(pid)}',
      '${m.mapping.bindings.length} controls',
      if (m.platform.isNotEmpty) m.platform,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.name,
                        style: theme.textTheme.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(info, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copy the mapping',
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: m.mapping.line)),
                  icon: const Icon(Icons.copy),
                ),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                m.mapping.line,
                style: monoStyle(11),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
