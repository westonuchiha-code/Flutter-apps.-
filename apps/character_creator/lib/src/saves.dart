import 'dart:typed_data';

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart'
    show CharacterDesign, WeaponDesign, WeaponCarry;
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:ride_kit/ride_kit.dart' show ItemDesign;

import 'library.dart';
import 'pad_core.dart';
import 'rides/ride_controller.dart';
import 'weapons/weapon_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// The storage name of a saved thing's picture ([kind]: c, r or w).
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

/// A question's title.
Widget questionTitle(BuildContext context, String text) =>
    Text(text, style: Cc.head(compactUi(context) ? 20 : 24, color: Cc.amber));

/// One of a question's answers: an icon and a line of text, with the
/// controller's cursor drawn round it.
class QuestionOption extends StatefulWidget {
  const QuestionOption({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = Cc.text,
    this.focusNode,
    this.autofocus = false,
  });
  final FocusNode? focusNode;
  final bool autofocus;
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback onPressed;

  @override
  State<QuestionOption> createState() => _QuestionOptionState();
}

class _QuestionOptionState extends State<QuestionOption> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final big = !compactUi(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: InkWell(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onTap: widget.onPressed,
        onFocusChange: (f) => setState(() => _focused = f),
        focusColor: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(minHeight: big ? 58 : fingerSize),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: _focused ? const Color(0xFF34338C) : Cc.night,
            border: Border.all(
              color: _focused ? Cc.cyan : Cc.line,
              width: _focused ? 3 : 1.5,
            ),
          ),
          child: Row(
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, color: Cc.amber, size: big ? 26 : 20),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  style: Cc.head(big ? 20 : 16, color: widget.color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What to do about a save that has the name already.
enum SaveOver { replace, keepBoth, cancel }

Future<SaveOver> askReplace(BuildContext context, String name) async =>
    await showDialog<SaveOver>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        // (A controller: the cursor on "Replace it", B cancels.)
        child: PadScope(
          focusFirst: true,
          child: SimpleDialog(
            title: questionTitle(context, '"$name" IS SAVED ALREADY'),
            children: [
              for (final (v, icon, label) in [
                (SaveOver.replace, Icons.save_outlined, 'Replace it'),
                (SaveOver.keepBoth, Icons.copy_outlined, 'Keep both'),
                (SaveOver.cancel, Icons.close, 'Cancel'),
              ])
                QuestionOption(
                  icon: icon,
                  label: label,
                  onPressed: () => Navigator.pop(context, v),
                ),
            ],
          ),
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

class PickWeapon extends SavePick {
  const PickWeapon(this.design);
  final WeaponDesign design;
}

class PickLocker extends SavePick {
  const PickLocker();
}

/// The saves screen's tabs, in order.
enum SavesTab { characters, rides, weapons, locker }

/// The characters, rides and weapons saved on this device, with their
/// pictures, a
/// tab each (and one that goes on to the Asset Locker): pick one to load
/// it, or delete it. With a controller ([pad]: its kind) the bumpers flip
/// the tabs, the d-pad moves, A loads, X deletes and B closes; nothing
/// else is on screen. Fingers and the mouse get a Delete under each
/// picture and a Close button.
Future<SavePick?> showSaves(
  BuildContext context, {
  required CharacterLibrary? characters,
  required RideLibrary? rides,
  WeaponLibrary? weapons,
  SavesTab first = SavesTab.characters,
  PadKind? pad,
}) => showDialog<SavePick>(
  context: context,
  builder: (context) => Theme(
    data: Cc.theme(),
    child: SavesDialog(
      characters: characters,
      rides: rides,
      weapons: weapons,
      first: first,
      pad: pad,
    ),
  ),
);

class SavesDialog extends StatefulWidget {
  const SavesDialog({
    super.key,
    required this.characters,
    required this.rides,
    this.weapons,
    this.first = SavesTab.characters,
    this.pad,
  });
  final CharacterLibrary? characters;
  final RideLibrary? rides;
  final WeaponLibrary? weapons;
  final SavesTab first;
  final PadKind? pad;

  @override
  State<SavesDialog> createState() => SavesDialogState();
}

class SavesDialogState extends State<SavesDialog> {
  /// The tab on show: a [SavesTab]'s index.
  late int tab = widget.first.index;

  static final _locker = SavesTab.locker.index;
  static final _tabs = SavesTab.values.length;

  // (The cursor goes on a tab's first thing when it opens.)
  final _first = FocusNode(debugLabel: 'first save');

  /// What the cursor is on (a save's key), for X.
  String? _at;

  @override
  void initState() {
    super.initState();
    // (Nothing of the kind asked for, but some of another: that tab.)
    if (tab != _locker && _names(tab).isEmpty) {
      for (var t = 0; t < _locker; t++) {
        if (_names(t).isNotEmpty) {
          tab = t;
          break;
        }
      }
    }
    _focus();
  }

  @override
  void dispose() {
    _first.dispose();
    super.dispose();
  }

  List<String> _names(int t) => switch (t) {
    0 => [for (final c in widget.characters?.items ?? const []) c.name],
    1 => [for (final r in widget.rides?.items ?? const []) r.name],
    2 => [for (final w in widget.weapons?.items ?? const []) w.name],
    _ => const [],
  };

  void _focus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _first.context != null) _first.requestFocus();
  });

  void goTab(int t) {
    setState(() {
      tab = t % _tabs;
      _at = null;
    });
    _focus();
  }

  Future<void> _delete(String name, Future<void> Function() remove) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        // (A controller: the cursor on "Keep it".)
        child: PadScope(
          focusFirst: true,
          child: SimpleDialog(
            title: questionTitle(context, 'DELETE "$name"?'),
            children: [
              for (final (v, label) in [(false, 'Keep it'), (true, 'Delete')])
                QuestionOption(
                  label: label,
                  color: v ? Cc.pink : Cc.text,
                  onPressed: () => Navigator.pop(context, v),
                ),
            ],
          ),
        ),
      ),
    );
    if (yes != true) return;
    await remove();
    if (!mounted) return;
    setState(() => _at = null);
    _focus();
  }

  void _deleteAt() {
    final name = _at;
    if (name == null) return;
    if (tab == 0 && (widget.characters?.has(name) ?? false)) {
      _delete(name, () => widget.characters!.delete(name));
    } else if (tab == 1 && (widget.rides?.has(name) ?? false)) {
      _delete(name, () => widget.rides!.delete(name));
    } else if (tab == 2 && (widget.weapons?.has(name) ?? false)) {
      _delete(name, () => widget.weapons!.delete(name));
    }
  }

  bool _onPad(PadButton b) {
    switch (b) {
      case PadButton.l1:
        goTab(tab + _tabs - 1);
      case PadButton.r1:
        goTab(tab + 1);
      case PadButton.west:
        _deleteAt();
      default:
        return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // (A delete shows at once, while its files are still going.)
    listenable: Listenable.merge([
      widget.characters,
      widget.rides,
      widget.weapons,
    ]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final big = !compactUi(context);
    final chars = widget.characters,
        rides = widget.rides,
        weapons = widget.weapons;
    final pad = widget.pad;
    final Widget body;
    if (tab == _locker) {
      body = Align(
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: Text(
                'Everything this app and the others have saved to the '
                'Asset Locker: characters, rides and weapons are under '
                'Presets.',
                style: Cc.label(big ? 19 : 14, color: Cc.dim),
              ),
            ),
            QuestionOption(
              key: const Key('savesLocker'),
              focusNode: _first,
              icon: Icons.folder_open_outlined,
              label: 'Open the Asset Locker',
              onPressed: () => Navigator.pop(context, const PickLocker()),
            ),
          ],
        ),
      );
    } else if (_names(tab).isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(14),
        child: Text(switch (tab) {
          0 => 'No characters saved yet.',
          1 => 'No rides saved yet.',
          _ => 'No weapons saved yet.',
        }, style: Cc.label(big ? 20 : 15, color: Cc.dim)),
      );
    } else {
      body = SaveGrid(
        tiles: (size) => [
          if (tab == 0)
            for (final (i, c) in chars!.items.indexed)
              _SaveTile(
                key: ValueKey('c ${c.name}'),
                size: size,
                name: c.name,
                icon: Icons.person,
                focusNode: i == 0 ? _first : null,
                picture: chars.thumb(c.name),
                onPick: () => Navigator.pop(context, PickCharacter(c)),
                onFocus: () => _at = c.name,
                onDelete: pad != null
                    ? null
                    : () => _delete(c.name, () => chars.delete(c.name)),
              )
          else if (tab == 2)
            for (final (i, w) in weapons!.items.indexed)
              _SaveTile(
                key: ValueKey('w ${w.name}'),
                size: size,
                name: w.name,
                icon: weaponIcon(w),
                focusNode: i == 0 ? _first : null,
                picture: weapons.thumb(w.name),
                onPick: () => Navigator.pop(context, PickWeapon(w)),
                onFocus: () => _at = w.name,
                onDelete: pad != null
                    ? null
                    : () => _delete(w.name, () => weapons.delete(w.name)),
              )
          else
            for (final (i, r) in rides!.items.indexed)
              _SaveTile(
                key: ValueKey('r ${r.name}'),
                size: size,
                name: r.name,
                icon: Icons.skateboarding,
                focusNode: i == 0 ? _first : null,
                picture: rides.thumb(r.name),
                onPick: () => Navigator.pop(context, PickRide(r)),
                onFocus: () => _at = r.name,
                onDelete: pad != null
                    ? null
                    : () => _delete(r.name, () => rides.delete(r.name)),
              ),
        ],
      );
    }
    return PadScope(
      autofocus: false,
      onButton: _onPad,
      child: PickFrame(
        title: 'MY SAVES',
        pad: pad,
        tabs: [
          'Characters ${_names(0).length}',
          'Rides ${_names(1).length}',
          'Weapons ${_names(2).length}',
          'Asset Locker',
        ],
        tab: tab,
        onTab: goTab,
        prompts: [
          (PadButton.south, tab == _locker ? 'Open' : 'Load'),
          if (tab != _locker && _names(tab).isNotEmpty)
            (PadButton.west, 'Delete'),
          (PadButton.east, 'Close'),
        ],
        child: body,
      ),
    );
  }
}

/// The frame of a screen to pick a save on: it fills the screen inside
/// the safe area, with a title, tabs the bumpers flip ([tabs]), what is
/// to pick, and the controller's prompts along the bottom. Without a
/// controller it has a Close button instead.
class PickFrame extends StatelessWidget {
  const PickFrame({
    super.key,
    required this.title,
    required this.child,
    required this.prompts,
    this.pad,
    this.tabs = const [],
    this.tab = 0,
    this.onTab,
    this.closeNode,
    this.maxWidth,
  });

  /// The widest it gets (null: the screen's width on a big one).
  final double? maxWidth;
  final String title;
  final Widget child;
  final PadKind? pad;
  final List<String> tabs;
  final int tab;
  final ValueChanged<int>? onTab;
  final List<(PadButton, String)> prompts;
  final FocusNode? closeNode;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final big = !compactUi(context);
    final sx = big ? (size.width * 0.04).clamp(12.0, 64.0) : 6.0;
    final sy = big ? (size.height * 0.03).clamp(6.0, 28.0) : 6.0;
    final pad = this.pad;
    Widget bumper(PadButton b, int step) => pad == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: PadGlyph(b, pad, size: big ? 30 : 22),
          );
    final close = pad != null
        ? null
        : InkWell(
            key: const Key('pickClose'),
            focusNode: closeNode,
            onTap: () => Navigator.pop(context),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: fingerSize,
                minWidth: fingerSize,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.close, color: Cc.text, size: big ? 28 : 24),
                  if (big) ...[
                    const SizedBox(width: 6),
                    Text('Close', style: Cc.head(19)),
                  ],
                ],
              ),
            ),
          );
    // (A short screen, the Retroid's: the tabs say what this is.)
    final titled = tabs.isEmpty || size.height >= 520;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: sx, vertical: sy),
      backgroundColor: Cc.panel,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Cc.bevelHi, width: 2),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth ?? (big ? 1180 : 760)),
        child: Padding(
          padding: EdgeInsets.all(big ? 14 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (titled)
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          title,
                          style: Cc.title(big ? 30 : 22, color: Cc.amber),
                        ),
                      ),
                    ),
                    ?close,
                  ],
                ),
              if (tabs.isNotEmpty) ...[
                Row(
                  children: [
                    bumper(PadButton.l1, -1),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final (i, t) in tabs.indexed)
                              _PickTab(
                                key: ValueKey('pickTab$i'),
                                label: t,
                                selected: i == tab,
                                big: big,
                                onTap: () => onTab?.call(i),
                              ),
                          ],
                        ),
                      ),
                    ),
                    bumper(PadButton.r1, 1),
                    if (!titled) ?close,
                  ],
                ),
              ],
              Container(
                height: 2,
                color: Cc.orange,
                margin: EdgeInsets.only(top: 4, bottom: big ? 10 : 6),
              ),
              Expanded(child: child),
              if (pad != null)
                Container(
                  height: big ? 46 : 32,
                  margin: EdgeInsets.only(top: big ? 8 : 4),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Cc.line)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        for (final (b, what) in prompts)
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: big ? 12 : 6,
                            ),
                            child: Row(
                              children: [
                                PadGlyph(b, pad, size: big ? 30 : 22),
                                SizedBox(width: big ? 9 : 5),
                                Text(what, style: Cc.label(big ? 19 : 14)),
                              ],
                            ),
                          ),
                      ],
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

class _PickTab extends StatelessWidget {
  const _PickTab({
    super.key,
    required this.label,
    required this.selected,
    required this.big,
    required this.onTap,
  });
  final String label;
  final bool selected, big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: InkWell(
      canRequestFocus: false,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: fingerSize,
          minWidth: fingerSize,
        ),
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: big ? 16 : 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Cc.orange : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: selected ? Cc.amber : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: Cc.head(
            big ? 20 : 15,
            color: selected ? Cc.ink : Cc.text,
          ).copyWith(shadows: selected ? const [] : null),
        ),
      ),
    ),
  );
}

/// Saves as a grid of pictures that fills the width: [tiles] is given
/// the side each is to be.
class SaveGrid extends StatelessWidget {
  const SaveGrid({super.key, required this.tiles});
  final List<Widget> Function(double size) tiles;

  @override
  Widget build(BuildContext context) {
    final big = !compactUi(context);
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final want = big ? 172.0 : 104.0;
        final across = ((box.maxWidth + gap) / (want + gap)).floor().clamp(
          2,
          12,
        );
        // (A hair under, so rounding never drops the last one a row.)
        final size = ((box.maxWidth - gap * (across - 1)) / across - 0.1)
            .floorToDouble();
        return SingleChildScrollView(
          child: Wrap(spacing: gap, runSpacing: gap, children: tiles(size)),
        );
      },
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
    this.onDelete,
    this.onFocus,
    this.focusNode,
  });
  final double size;
  final String name;
  final IconData icon;
  final Future<Uint8List?> picture;
  final VoidCallback onPick;
  final VoidCallback? onDelete;

  /// The cursor came onto it.
  final VoidCallback? onFocus;
  final FocusNode? focusNode;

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
            focusNode: widget.focusNode,
            onTap: widget.onPick,
            onFocusChange: (f) {
              setState(() => _focused = f);
              if (f) {
                widget.onFocus?.call();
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
                    height: s > 150 ? 48 : 34,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    color: _focused ? Cc.cyan : Colors.transparent,
                    child: Text(
                      widget.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Cc.label(
                        s > 150 ? 19 : 13,
                        color: _focused ? Cc.ink : Cc.text,
                      ).copyWith(height: 1.05),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.onDelete != null)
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
                      size: s > 150 ? 24 : 18,
                      color: _binFocused ? Cc.pink : Cc.dim,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Delete',
                      style: Cc.label(
                        s > 150 ? 17 : 13,
                        color: _binFocused ? Cc.pink : Cc.dim,
                      ),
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

/// The icon of a weapon (a sword or a shield).
IconData weaponIcon(WeaponDesign w) =>
    w.carry == WeaponCarry.leftForearm ? Icons.shield_outlined : Icons.colorize;

/// Whether [info] is a character, a ride or a weapon the creator saved
/// (or another app put in the Locker as one).
bool isCreation(AssetInfo info) {
  if (info.type != AssetType.preset) return false;
  final kind = info.extra['kind'];
  if (kind == CharacterDesign.kind ||
      kind == ItemDesign.kind ||
      kind == WeaponDesign.kind) {
    return true;
  }
  return kind == null &&
      info.extension == 'json' &&
      info.tags.contains('character creator');
}

/// Picks a character, a ride or a weapon ([kinds]: only those) from the
/// Asset Locker (its Presets), newest
/// first, with their pictures. Unlike the Locker's own browser (a search
/// box first, long presses), a controller drives it: the d-pad moves, A
/// opens, B closes; fingers tap.
Future<AssetInfo?> pickCreation(
  BuildContext context,
  AssetLocker locker, {
  PadKind? pad,
  Set<String>? kinds,
}) => showDialog<AssetInfo>(
  context: context,
  builder: (context) => Theme(
    data: Cc.theme(),
    child: PadScope(
      autofocus: false,
      child: LockerPickDialog(locker: locker, pad: pad, kinds: kinds),
    ),
  ),
);

class LockerPickDialog extends StatefulWidget {
  const LockerPickDialog({
    super.key,
    required this.locker,
    this.pad,
    this.kinds,
  });
  final AssetLocker locker;
  final PadKind? pad;

  /// Only these kinds (null: all the creator's).
  final Set<String>? kinds;

  @override
  State<LockerPickDialog> createState() => _LockerPickDialogState();
}

class _LockerPickDialogState extends State<LockerPickDialog> {
  List<AssetInfo>? _items;
  Object? _error;
  // (The list comes after the dialog: the cursor goes on its first
  // thing then, or on Close when there is nothing.)
  final _first = FocusNode(debugLabel: 'first in the Locker');
  final _close = FocusNode(debugLabel: 'close the Locker');

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _first.dispose();
    _close.dispose();
    super.dispose();
  }

  void _focus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    (_items?.isNotEmpty ?? false)
        ? _first.requestFocus()
        : _close.requestFocus();
  });

  Future<void> _read() async {
    try {
      final all = await widget.locker.list(type: AssetType.preset);
      final kinds = widget.kinds;
      final mine =
          all
              .where(
                (a) =>
                    isCreation(a) &&
                    (kinds == null || kinds.contains(a.extra['kind'])),
              )
              .toList()
            ..sort((a, b) => b.created.compareTo(a.created));
      if (mounted) setState(() => _items = mine);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    _focus();
  }

  @override
  Widget build(BuildContext context) {
    final big = !compactUi(context);
    final items = _items;
    final Widget body;
    if (_error != null) {
      body = Text(
        'Could not read the Asset Locker: $_error',
        style: Cc.label(big ? 20 : 15, color: Cc.pink),
      );
    } else if (items == null) {
      body = const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (items.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          widget.kinds == null
              ? 'No characters, rides or weapons in the Asset Locker yet.'
              : 'Nothing of that kind in the Asset Locker yet.',
          style: Cc.label(big ? 20 : 15, color: Cc.dim),
        ),
      );
    } else {
      body = SaveGrid(
        tiles: (size) => [
          for (final (i, a) in items.indexed)
            _SaveTile(
              key: ValueKey('l ${a.id}'),
              size: size,
              name: a.name,
              icon: switch (a.extra['kind']) {
                ItemDesign.kind => Icons.skateboarding,
                WeaponDesign.kind => Icons.shield_outlined,
                _ => Icons.person,
              },
              focusNode: i == 0 ? _first : null,
              picture: a.hasThumbnail
                  ? widget.locker.thumbnail(a)
                  : Future.value(),
              onPick: () => Navigator.pop(context, a),
            ),
        ],
      );
    }
    return PickFrame(
      title: 'ASSET LOCKER',
      pad: widget.pad,
      closeNode: _close,
      prompts: [
        if (items?.isNotEmpty ?? false) (PadButton.south, 'Load'),
        (PadButton.east, 'Close'),
      ],
      child: body,
    );
  }
}
