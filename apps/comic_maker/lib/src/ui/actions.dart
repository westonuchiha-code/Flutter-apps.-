import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart';

import '../demo.dart';
import '../editor.dart';
import '../export.dart';
import '../fonts.dart';
import '../library.dart';
import '../model.dart';
import 'page_canvas.dart';

void toast(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> _lockerReady(BuildContext context) async {
  final locker = Shell.of(context).locker;
  if (locker.ready) return true;
  return locker.connect();
}

/// Runs [work] with a "working" dialog; errors become a message.
Future<T?> busy<T>(
  BuildContext context,
  String label,
  Future<T> Function() work,
) async {
  final nav = Navigator.of(context, rootNavigator: true);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    return await work();
  } catch (err) {
    if (context.mounted) toast(context, 'Something went wrong: $err');
    return null;
  } finally {
    nav.pop();
  }
}

// ---- Art thumbnails ----

final _thumbs = Expando<Future<ui.Image>>();

Future<ui.Image> _artImage(Art a) {
  final px = Uint32List.fromList(a.frames.first);
  for (var i = 0; i < px.length; i++) {
    final c = px[i], al = c >>> 24;
    if (al == 255) continue;
    // Premultiplied for the engine.
    int ch(int v) => v * al ~/ 255;
    px[i] =
        (al << 24) |
        (ch((c >> 16) & 255) << 16) |
        (ch((c >> 8) & 255) << 8) |
        ch(c & 255);
  }
  return pixelsToImage(px, a.width, a.height);
}

class ArtThumb extends StatelessWidget {
  const ArtThumb(this.art, {super.key, this.size = 48});
  final Art art;
  final double size;

  @override
  Widget build(BuildContext context) {
    final f = _thumbs[art] ??= _artImage(art);
    return SizedBox.square(
      dimension: size,
      child: FutureBuilder<ui.Image>(
        future: f,
        builder: (context, snap) => snap.hasData
            ? RawImage(
                image: snap.data,
                filterQuality: FilterQuality.none,
                fit: BoxFit.contain,
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

// ---- Picking art ----

/// Built-in art of [kind] (sprites, or pictures for backgrounds).
Map<String, Art> builtIn(ArtKind kind) => {
  for (final e in demoArt().entries)
    if (e.value.kind == kind) e.key: e.value,
};

/// Asks for a sprite (built-in or from the Locker) and adds it to the
/// selected panel.
Future<void> addSpriteFlow(BuildContext context, Editor e) async {
  final id = await _chooseArt(context, e, ArtKind.sprite, 'Add a sprite', [
    AssetType.sprite,
  ]);
  if (id != null) e.addSprite(id);
}

/// Picture background: built-in or from the Locker (pictures or sprites).
Future<void> pictureBackgroundFlow(BuildContext context, Editor e) async {
  final id = await _chooseArt(
    context,
    e,
    ArtKind.picture,
    'Background picture',
    [AssetType.picture, AssetType.sprite],
  );
  if (id != null) _setBackgroundArt(e, id, BackgroundKind.picture);
}

Future<void> tileMapBackgroundFlow(BuildContext context, Editor e) async {
  if (!await _lockerReady(context) || !context.mounted) return;
  final locker = Shell.of(context).locker;
  final info = await pickFromLocker(context, locker, types: [AssetType.map]);
  if (info == null || !context.mounted) return;
  final art = await busy(
    context,
    'Opening ${info.name}…',
    () => ComicLibrary(locker).tileMap(info),
  );
  if (art == null) return;
  _setBackgroundArt(
    e,
    e.addArt(art, id: 'locker:${info.id}'),
    BackgroundKind.tileMap,
  );
}

void _setBackgroundArt(Editor e, String id, BackgroundKind kind) {
  final art = e.comic.library[id];
  final i = e.selection.panel;
  if (art == null || i < 0) return;
  final r = e.geometry.panels[i];
  // Smallest whole scale that covers the panel's height (max 8).
  var scale = 1;
  while (scale < 8 && art.height * scale < r.h) {
    scale++;
  }
  e.setBackground(
    (b) => b
      ..kind = kind
      ..asset = id
      ..scale = scale
      ..dx = (r.w - art.width * scale) ~/ 2
      ..dy = r.h - art.height * scale,
  );
  e.select(Selection(SelKind.background, panel: i));
}

Future<String?> _chooseArt(
  BuildContext context,
  Editor e,
  ArtKind kind,
  String title,
  List<AssetType> types,
) async {
  final inComic = {
    for (final en in e.comic.library.entries)
      if (en.value.kind == kind ||
          (kind == ArtKind.sprite && en.value.kind == ArtKind.picture))
        en.key: en.value,
  };
  final choices = {...builtIn(kind), ...inComic};
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.pop(context, '@locker'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('From the Asset Locker…'),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final en in choices.entries)
                        Tooltip(
                          message: en.value.name,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => Navigator.pop(context, en.key),
                            child: Container(
                              width: 88,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Theme.of(context).dividerColor,
                                ),
                              ),
                              child: Column(
                                children: [
                                  ArtThumb(en.value, size: 56),
                                  const SizedBox(height: 4),
                                  Text(
                                    en.value.name.replaceAll(' (built-in)', ''),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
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
    ),
  );
  if (picked == null || !context.mounted) return null;
  if (picked != '@locker') {
    final art = choices[picked]!;
    if (!e.comic.library.containsKey(picked)) e.addArt(art, id: picked);
    return picked;
  }
  if (!await _lockerReady(context) || !context.mounted) return null;
  final locker = Shell.of(context).locker;
  final info = await pickFromLocker(context, locker, types: types);
  if (info == null || !context.mounted) return null;
  final lib = ComicLibrary(locker);
  final art = await busy(
    context,
    'Opening ${info.name}…',
    () =>
        kind == ArtKind.sprite ? lib.sprite(info) : lib.picture(info, e.comic),
  );
  if (art == null) return null;
  return e.addArt(art, id: 'locker:${kind.name}:${info.id}');
}

// ---- Palettes ----

/// Off, a built-in palette or one from the Locker.
Future<void> paletteFlow(BuildContext context, Editor e) async {
  final picked = await showDialog<Object>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Palette lock'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, 'off'),
          child: const Text('Off (any colour)'),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, 'locker'),
          child: const Text('From the Asset Locker…'),
        ),
        const Divider(),
        for (final p in builtInPalettes)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, p),
            child: Row(
              children: [
                Expanded(child: Text(p.name)),
                PaletteStrip(p, width: 96),
              ],
            ),
          ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked == 'off') return e.setPalette(null);
  if (picked is Palette) return e.setPalette(picked);
  if (!await _lockerReady(context) || !context.mounted) return;
  final locker = Shell.of(context).locker;
  final info = await pickFromLocker(
    context,
    locker,
    types: [AssetType.palette],
  );
  if (info == null || !context.mounted) return;
  final pal = await busy(
    context,
    'Opening ${info.name}…',
    () => ComicLibrary(locker).palette(info),
  );
  if (pal != null) e.setPalette(pal);
}

class PaletteStrip extends StatelessWidget {
  const PaletteStrip(
    this.palette, {
    super.key,
    this.width = 120,
    this.height = 14,
  });
  final Palette palette;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final cols = palette.colors.take(32).toList();
    return SizedBox(
      width: width,
      height: height,
      child: Row(
        children: [
          for (final c in cols)
            Expanded(child: ColoredBox(color: Color(c | 0xFF000000))),
        ],
      ),
    );
  }
}

// ---- Projects ----

Future<void> saveComicFlow(
  BuildContext context,
  Editor e,
  FontBank fonts,
) async {
  if (!await _lockerReady(context) || !context.mounted) return;
  final locker = Shell.of(context).locker;
  final lib = ComicLibrary(locker);
  final name = await askText(context, 'Save comic', 'Name', e.comic.name);
  if (name == null || !context.mounted) return;
  e.setComic((c) => c.name = name);
  final job = ExportJob(e.comic, Map.of(fonts.fonts));
  final info = await busy(context, 'Saving…', () async {
    final thumb = await runInBackground(exportThumbnail, job);
    final old = e.lockerId == null ? null : await lib.find(e.lockerId!);
    return lib.saveComic(e.comic, thumb, replace: old);
  });
  if (info == null || !context.mounted) return;
  e.lockerId = info.id;
  toast(context, 'Saved "${info.name}" to the Asset Locker');
}

Future<void> openComicFlow(BuildContext context, Editor e) async {
  if (!await _lockerReady(context) || !context.mounted) return;
  final locker = Shell.of(context).locker;
  final lib = ComicLibrary(locker);
  final list = await lib.comics();
  if (!context.mounted) return;
  if (list.isEmpty) {
    toast(context, 'No saved comics in the Asset Locker yet');
    return;
  }
  final info = await showDialog<AssetInfo>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Open a comic'),
      children: [
        for (final a in list)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, a),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: FutureBuilder<Uint8List?>(
                future: locker.thumbnail(a),
                builder: (context, s) => SizedBox.square(
                  dimension: 40,
                  child: s.data == null
                      ? const Icon(Icons.auto_stories_outlined)
                      : Image.memory(
                          s.data!,
                          filterQuality: FilterQuality.none,
                        ),
                ),
              ),
              title: Text(a.name),
              subtitle: Text('${a.extra['pages'] ?? '?'} pages · ${a.app}'),
            ),
          ),
      ],
    ),
  );
  if (info == null || !context.mounted) return;
  final c = await busy(
    context,
    'Opening ${info.name}…',
    () => lib.openComic(info),
  );
  if (c != null) e.load(c, lockerId: info.app == locker.appId ? info.id : null);
}

Future<void> newComicFlow(BuildContext context, Editor e) async {
  final size = await showDialog<PageSize>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('New comic — page size'),
      children: [
        for (final s in PageSize.values)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, s),
            child: Text('${s.label}  ·  ${s.width}×${s.height}'),
          ),
      ],
    ),
  );
  if (size == null) return;
  e.load(Comic(size: size));
}

Future<String?> askText(
  BuildContext context,
  String title,
  String label,
  String initial,
) async {
  final ctl = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctl,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, ctl.text),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  ctl.dispose();
  final t = r?.trim();
  return t == null || t.isEmpty ? null : t;
}

// ---- Export ----

enum ExportKind {
  page('This page (PNG)', Icons.image_outlined),
  allPages('Every page (PNGs)', Icons.collections_outlined),
  cbz('Comic book (.cbz)', Icons.auto_stories_outlined),
  gifPages('GIF: pages in turn', Icons.gif_box_outlined),
  gifPanels('GIF: this page\'s panels', Icons.view_carousel_outlined);

  const ExportKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

String _fileBase(String name) {
  final s = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return s.isEmpty ? 'comic' : s;
}

Future<void> exportFlow(BuildContext context, Editor e, FontBank fonts) async {
  final c = e.comic;
  final choice = await showModalBottomSheet<(ExportKind, bool)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Export at ×${c.exportScale} (${c.width * c.exportScale}×${c.height * c.exportScale})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final k in ExportKind.values)
              ListTile(
                leading: Icon(k.icon),
                title: Text(k.label),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: 'Save to the Asset Locker',
                      onPressed: () => Navigator.pop(context, (k, false)),
                      icon: const Icon(Icons.inventory_2_outlined),
                    ),
                    if (k != ExportKind.allPages)
                      IconButton(
                        tooltip: 'Share / Save as…',
                        onPressed: () => Navigator.pop(context, (k, true)),
                        icon: const Icon(Icons.ios_share),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final (kind, share) = choice;
  if (!share && (!await _lockerReady(context) || !context.mounted)) return;
  final services = Shell.of(context);
  final job = ExportJob(c, Map.of(fonts.fonts), page: e.pageIndex);
  final base = _fileBase(c.name);
  final pageNo = (e.pageIndex + 1).toString().padLeft(3, '0');

  if (kind == ExportKind.allPages) {
    final n = await busy(context, 'Drawing ${c.pages.length} pages…', () async {
      final pngs = await runInBackground(exportPagePngs, job);
      for (var i = 0; i < pngs.length; i++) {
        await services.locker.save(
          type: AssetType.picture,
          name: '${c.name} – page ${i + 1}',
          bytes: pngs[i],
          extension: 'png',
          tags: const ['comic', 'page'],
          thumbnail: pngs[i].length < 400000 ? pngs[i] : null,
        );
      }
      return pngs.length;
    });
    if (n != null && context.mounted) {
      toast(context, 'Saved $n pages to Pictures in the Asset Locker');
    }
    return;
  }

  final (work, label, ext, mime, type, name) = switch (kind) {
    ExportKind.page => (
      () => runInBackground(exportOnePage, job),
      'Drawing the page…',
      'png',
      'image/png',
      AssetType.picture,
      '${c.name} – page ${e.pageIndex + 1}',
    ),
    ExportKind.cbz => (
      () => runInBackground(exportCbz, job),
      'Making the comic book…',
      'cbz',
      'application/vnd.comicbook+zip',
      AssetType.other,
      c.name,
    ),
    ExportKind.gifPages => (
      () => runInBackground(exportGif, (job: job, panels: false)),
      'Making the GIF…',
      'gif',
      'image/gif',
      AssetType.picture,
      '${c.name} (GIF)',
    ),
    ExportKind.gifPanels => (
      () => runInBackground(exportGif, (job: job, panels: true)),
      'Making the GIF…',
      'gif',
      'image/gif',
      AssetType.picture,
      '${c.name} – page ${e.pageIndex + 1} panels (GIF)',
    ),
    ExportKind.allPages => throw StateError('handled above'),
  };
  final bytes = await busy(context, label, work);
  if (bytes == null || !context.mounted) return;
  if (share) {
    final file = switch (kind) {
      ExportKind.page => '${base}_p$pageNo.png',
      ExportKind.gifPanels => '${base}_p${pageNo}_panels.gif',
      _ => '$base.$ext',
    };
    final msg = await services.exporter.exportFile(file, bytes, mimeType: mime);
    if (msg != null && context.mounted) toast(context, msg);
    return;
  }
  final thumb = await runInBackground(exportThumbnail, job);
  if (!context.mounted) return;
  final info = await saveToLocker(
    context,
    services.locker,
    type: type,
    bytes: bytes,
    extension: ext,
    suggestedName: name,
    tags: ['comic', ext],
    thumbnail: thumb,
  );
  if (info != null && context.mounted) {
    toast(
      context,
      'Saved "${info.name}" to ${type.folder} in the Asset Locker',
    );
  }
}
