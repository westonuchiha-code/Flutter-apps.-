import 'dart:typed_data';

import 'package:character_kit/facet.dart' show CharacterDesign;
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart' show ItemDesign;

import 'library.dart';
import 'rides/ride_controller.dart';
import 'theme.dart';

/// The storage name of a saved thing's picture ([kind]: c or r).
String savedThumbFile(String kind, String name) {
  final safe = name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  // (Names that only differ in signs still get their own picture.)
  return 'thumb_${kind}_${safe}_${name.hashCode.toUnsigned(20).toRadixString(36)}.png';
}

/// [name], or it with the first number that makes it one of a kind.
String freeName(String name, Iterable<String> taken) {
  final all = taken.toSet();
  if (!all.contains(name)) return name;
  final base = name.replaceFirst(RegExp(r' \d+$'), '');
  for (var n = 2; ; n++) {
    final next = '$base $n';
    if (!all.contains(next)) return next;
  }
}

/// What to do about a save that has the name already.
enum SaveOver { replace, keepBoth, cancel }

Future<SaveOver> askReplace(BuildContext context, String name) async =>
    await showDialog<SaveOver>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        child: SimpleDialog(
          title: Text('"$name" IS SAVED ALREADY', style: Cc.head(20)),
          children: [
            for (final (v, icon, label) in [
              (SaveOver.replace, Icons.save_outlined, 'Replace it'),
              (SaveOver.keepBoth, Icons.copy_outlined, 'Keep both'),
              (SaveOver.cancel, Icons.close, 'Cancel'),
            ])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, v),
                child: Row(
                  children: [
                    Icon(icon, color: Cc.amber, size: 20),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        label,
                        style: Cc.label(15),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ) ??
    SaveOver.cancel;

/// What was picked on the saves screen: a character, a ride, or the
/// Asset Locker's own browser.
sealed class SavePick {
  const SavePick();
}

class PickCharacter extends SavePick {
  const PickCharacter(this.design);
  final CharacterDesign design;
}

class PickRide extends SavePick {
  const PickRide(this.design);
  final ItemDesign design;
}

class PickLocker extends SavePick {
  const PickLocker();
}

/// The characters and rides saved on this device, with their pictures:
/// pick one to load it, or delete it. Works with a controller (d-pad,
/// south, east to close) and fingers.
Future<SavePick?> showSaves(
  BuildContext context, {
  required CharacterLibrary? characters,
  required RideLibrary? rides,
  bool ridesFirst = false,
}) => showDialog<SavePick>(
  context: context,
  builder: (context) => Theme(
    data: Cc.theme(),
    child: SavesDialog(
      characters: characters,
      rides: rides,
      ridesFirst: ridesFirst,
    ),
  ),
);

class SavesDialog extends StatefulWidget {
  const SavesDialog({
    super.key,
    required this.characters,
    required this.rides,
    this.ridesFirst = false,
  });
  final CharacterLibrary? characters;
  final RideLibrary? rides;
  final bool ridesFirst;

  @override
  State<SavesDialog> createState() => _SavesDialogState();
}

class _SavesDialogState extends State<SavesDialog> {
  Future<void> _delete(String name, Future<void> Function() remove) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        child: SimpleDialog(
          title: Text('DELETE "$name"?', style: Cc.head(20)),
          children: [
            for (final (v, label) in [(false, 'Keep it'), (true, 'Delete')])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, v),
                child: Text(
                  label,
                  style: Cc.label(15, color: v ? Cc.pink : Cc.text),
                ),
              ),
          ],
        ),
      ),
    );
    if (yes != true) return;
    await remove();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // (A delete shows at once, while its files are still going.)
    listenable: Listenable.merge([widget.characters, widget.rides]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final big = size.width >= 1400;
    final chars = widget.characters, rides = widget.rides;
    final tile = big
        ? 190.0
        : size.width < 500
        ? 100.0
        : 132.0;
    Widget section(String title, List<Widget> tiles) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            title.toUpperCase(),
            style: Cc.label(big ? 16 : 13, color: Cc.amber),
          ),
        ),
        if (tiles.isEmpty)
          Text('Nothing saved yet.', style: Cc.label(13, color: Cc.dim))
        else
          Wrap(spacing: 8, runSpacing: 8, children: tiles),
      ],
    );
    final charTiles = [
      for (final (i, c) in (chars?.items ?? const <CharacterDesign>[]).indexed)
        _SaveTile(
          key: ValueKey('c ${c.name}'),
          size: tile,
          name: c.name,
          icon: Icons.person,
          autofocus: i == 0 && !widget.ridesFirst,
          picture: chars!.thumb(c.name),
          onPick: () => Navigator.pop(context, PickCharacter(c)),
          onDelete: () => _delete(c.name, () => chars.delete(c.name)),
        ),
    ];
    final rideTiles = [
      for (final (i, r) in (rides?.items ?? const <ItemDesign>[]).indexed)
        _SaveTile(
          key: ValueKey('r ${r.name}'),
          size: tile,
          name: r.name,
          icon: Icons.skateboarding,
          autofocus: i == 0 && (widget.ridesFirst || charTiles.isEmpty),
          picture: rides!.thumb(r.name),
          onPick: () => Navigator.pop(context, PickRide(r)),
          onDelete: () => _delete(r.name, () => rides.delete(r.name)),
        ),
    ];
    final sections = [
      section('Characters', charTiles),
      section('Rides', rideTiles),
    ];
    return Dialog(
      insetPadding: const EdgeInsets.all(10),
      backgroundColor: Cc.panel,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Cc.bevelHi, width: 2),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: big ? 1300 : 760),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('MY SAVES', style: Cc.head(big ? 30 : 22)),
                  ),
                  TextButton.icon(
                    key: const Key('savesLocker'),
                    autofocus: charTiles.isEmpty && rideTiles.isEmpty,
                    onPressed: () => Navigator.pop(context, const PickLocker()),
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: Text(
                      'Asset Locker',
                      style: Cc.label(14, color: Cc.amber),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Cc.text),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: widget.ridesFirst
                        ? sections.reversed.toList()
                        : sections,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveTile extends StatefulWidget {
  const _SaveTile({
    super.key,
    required this.size,
    required this.name,
    required this.icon,
    required this.picture,
    required this.onPick,
    required this.onDelete,
    this.autofocus = false,
  });
  final double size;
  final String name;
  final IconData icon;
  final Future<Uint8List?> picture;
  final VoidCallback onPick, onDelete;
  final bool autofocus;

  @override
  State<_SaveTile> createState() => _SaveTileState();
}

class _SaveTileState extends State<_SaveTile> {
  bool _focused = false, _binFocused = false;
  Uint8List? _png;

  @override
  void initState() {
    super.initState();
    widget.picture.then((p) {
      if (mounted && p != null) setState(() => _png = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            autofocus: widget.autofocus,
            onTap: widget.onPick,
            onFocusChange: (f) {
              setState(() => _focused = f);
              if (f) {
                Scrollable.ensureVisible(
                  context,
                  alignment: 0.5,
                  duration: const Duration(milliseconds: 120),
                );
              }
            },
            focusColor: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: Cc.night,
                border: Border.all(
                  color: _focused ? Cc.cyan : Cc.line,
                  width: _focused ? 3 : 1.5,
                ),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: s,
                    height: s - 3,
                    child: _png == null
                        ? Icon(widget.icon, color: Cc.line, size: s * 0.5)
                        : Image.memory(
                            _png!,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.none,
                            gaplessPlayback: true,
                            // (A picture that can't be read: the icon.)
                            errorBuilder: (_, _, _) => Icon(
                              widget.icon,
                              color: Cc.line,
                              size: s * 0.5,
                            ),
                          ),
                  ),
                  Container(
                    width: double.infinity,
                    height: 34,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    color: _focused ? Cc.cyan : Colors.transparent,
                    child: Text(
                      widget.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Cc.label(
                        s > 150 ? 15 : 12,
                        color: _focused ? Cc.ink : Cc.text,
                      ).copyWith(height: 1.05),
                    ),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: widget.onDelete,
            onFocusChange: (f) => setState(() => _binFocused = f),
            focusColor: Colors.transparent,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(
                  color: _binFocused ? Cc.pink : Colors.transparent,
                  width: 3,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: _binFocused ? Cc.pink : Cc.dim,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Delete',
                    style: Cc.label(12, color: _binFocused ? Cc.pink : Cc.dim),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
