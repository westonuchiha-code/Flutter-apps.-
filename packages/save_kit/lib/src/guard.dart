/// A misread must never wipe a card (owner's rule, 2026-11-29): a card that
/// reads as having no saves, or fewer than its own block count says are in
/// use, while it holds data the reader can't account for, is never changed.
/// Reading, exporting and backing it up stay allowed.
///
/// Where it comes from: real cards that read empty yet hold saves, such as
/// a GameCube card whose newer directory copy is empty while the older one
/// still lists a save (deleted, recoverable), a VMU whose directory is
/// empty over leftover blocks, or a Saturn card with an entry the reader
/// skips. Writing to any of them would replace that data.
library;

import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'bytes.dart';
import 'card_image.dart';
import 'cards.dart';
import 'ops.dart';

import 'formats/dreamcast.dart';
import 'formats/gamecube.dart';
import 'formats/n64.dart';
import 'formats/neogeo.dart';
import 'formats/ps1.dart';
import 'formats/saturn.dart';
import 'model.dart';

abstract final class CardGuard {
  static const notice =
      "This card has data the Save Manager can't read; it won't change it";

  /// '' = [card] (as just read from [image], the plain card bytes) may be
  /// changed; else [notice].
  static String refusal(MemoryCard card, Uint8List image) =>
      unaccounted(card, image) ? notice : '';

  /// For CardStore, about to replace the file at [path] holding [current]
  /// with [next] (null: delete it): [notice] when a card in it that would
  /// change holds data its saves don't explain, else ''. Files that aren't
  /// card images (one save per file) are never refused here.
  static String fileRefusal(String path, Uint8List current, Uint8List? next) {
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    final List<({String system, int offset, int span, bool gzip})> parts;
    try {
      parts = CardImage.find(current, ext);
    } catch (_) {
      return '';
    }
    for (final part in parts) {
      MemoryCard spot() => MemoryCard()
        ..system = part.system
        ..offset = part.offset
        ..span = part.span
        ..gzip = part.gzip
        ..path = path;
      final Uint8List image;
      try {
        image = CardImage.take(current, spot());
      } catch (_) {
        continue;
      }
      if (image.isEmpty) continue;
      if (next != null) {
        try {
          if (Bytes.same(CardImage.take(next, spot()), image)) continue;
        } catch (_) {}
      }
      final card = MemoryCards.parse(image, spot());
      if (card.error.isEmpty && unaccounted(card, image)) return notice;
    }
    return '';
  }

  /// The card holds data its saves don't explain.
  static bool unaccounted(MemoryCard card, Uint8List image) {
    if (card.isFolder || image.isEmpty) return false;
    // The card's own block count says more is used than its saves take.
    final listed = card.saves.fold<int>(0, (n, s) => n + s.blocks);
    // (A PS2 card's own file system takes clusters, and its saves carry no
    // block count: only the save area check below counts there.)
    if (!_ownBlocks.contains(card.system) &&
        card.total > 0 &&
        card.free >= 0 &&
        (listed > 0 || card.saves.isEmpty) &&
        card.total - card.free > listed) {
      return true;
    }
    if (card.saves.isNotEmpty) return false;
    // Reads as empty: then its save area must be blank.
    final area = dataArea(card.system, image, card.total);
    if (area == null) return false;
    if (card.system == 'PS1' && Ps1Writer.deleted(image).isNotEmpty) {
      return false; // deleted saves it lists: Undelete brings them back
    }
    return !blank(
      image,
      area.$1,
      area.$2,
      known: card.system == 'DC' ? flycastFresh : const {},
      fresh: CardOps.blankLike(card.system, image),
    );
  }

  /// [d] with its save area as a fresh card of its kind has it, when it
  /// holds no saves any more (after this app deleted the last one, backed
  /// up first): what the deleted saves left there is not data the reader
  /// can't account for. PS1 keeps them (Undelete reads them back from the
  /// card); other cards and systems come back as they are.
  static Uint8List clearEmpty(String system, Uint8List d) {
    if (system == 'PS1') return d;
    final area = dataArea(system, d, 0);
    if (area == null) return d;
    final card = MemoryCards.parse(d, MemoryCard()..system = system);
    if (card.error.isNotEmpty || card.saves.isNotEmpty) return d;
    final fresh = CardOps.blankLike(system, d);
    if (fresh.length != d.length) return d;
    return Uint8List.fromList(d)..setRange(area.$1, area.$2, fresh, area.$1);
  }

  static const _ownBlocks = {'PS2', 'PS3'};

  /// The few bytes in blocks 0 and 11 of the blank VMU Flycast makes
  /// (vmu_save_B1..D1.bin, never used): not a save.
  static const flycastFresh = {
    0: 0xc4, 2: 0xa4, 5: 0x4f, 6: 0x97, 6024: 0x04, 6028: 0x1d, 6029: 0x8c, //
    6030: 0x06, 6032: 0x90, 6034: 0xa4, 6036: 0x90, 6038: 0xa4, 6040: 0x38,
    6042: 0x93, 6044: 0x38, 6046: 0x93, 6049: 0x60, 6050: 0x98, 6053: 0xa0,
    6054: 0x0a,
  };

  /// Where [system]'s saves live in a card image ([start], [end]); null:
  /// not known (only the block count is checked).
  static (int, int)? dataArea(String system, Uint8List d, int total) {
    final n = d.length;
    (int, int)? from(int start, [int? end]) {
      final e = end ?? n;
      return start < e && e <= n ? (start, e) : null;
    }

    return switch (system) {
      'GC' => from(GcWriter.firstData * GcWriter.block),
      'PS1' => from(8192),
      'DC' => from(0, 200 * VmuWriter.block),
      'N64' => from(PakWriter.firstData * PakWriter.page),
      'SATURN' => from(2 * SaturnWriter.blockSize(n)),
      'NEO GEO' => from((n <= NeoWriter.size ? 5 : 13) * NeoWriter.block),
      _ => null,
    };
  }

  /// Nothing but 0x00 and 0xFF in [start]..[end] (what formatting leaves),
  /// besides [known] bytes (offset → value) a blank card of some emulator
  /// has.
  /// [fresh]: a newly formatted card of the same kind (a Neo Geo card's
  /// erased blocks read as their own addresses).
  static bool blank(
    Uint8List d,
    int start,
    int end, {
    Map<int, int> known = const {},
    Uint8List? fresh,
  }) {
    final f = fresh != null && fresh.length == d.length ? fresh : null;
    for (var i = start; i < end; i++) {
      final b = d[i];
      if (b != 0 && b != 0xFF && known[i] != b && f?[i] != b) return false;
    }
    return true;
  }
}
