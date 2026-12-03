import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Files exported with a controller in hand. A computer's save dialog is
/// the system's own and a controller can't drive it, so there the file
/// goes straight into Documents/Character Creator (named after the
/// character; a number added rather than writing over another). With a
/// mouse or keyboard the dialog asks as before; a phone shares it (the
/// share sheet takes the Retroid's d-pad).
abstract final class Exports {
  static const folderName = 'Character Creator';

  /// Where the files go in tests (instead of Documents).
  @visibleForTesting
  static Directory? folderOverride;

  /// Whether exports skip the save dialog when [pad] (tests: forced).
  @visibleForTesting
  static bool? directOverride;

  static bool direct(bool pad) =>
      directOverride ??
      (pad && (Platform.isWindows || Platform.isLinux || Platform.isMacOS));

  static Future<Directory> folder() async {
    if (folderOverride case final d?) return d;
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, folderName));
  }

  /// [name] cleaned up to be a file name ([fallback] if nothing is left).
  static String fileName(String name, String fallback) {
    final f = name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim();
    return f.isEmpty ? fallback : f;
  }

  /// Exports [bytes] as [fileName]; the message to show (null: cancelled).
  static Future<String?> save(
    Exporter exporter,
    String fileName,
    Uint8List bytes, {
    required bool pad,
    String? mimeType,
  }) async {
    if (!direct(pad)) {
      return exporter.exportFile(fileName, bytes, mimeType: mimeType);
    }
    final dir = await folder();
    await dir.create(recursive: true);
    final base = p.basenameWithoutExtension(fileName);
    final ext = p.extension(fileName);
    var file = File(p.join(dir.path, fileName));
    for (var n = 2; await file.exists(); n++) {
      file = File(p.join(dir.path, '$base $n$ext'));
    }
    final tmp = File('${file.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
    return 'Saved ${p.basename(file.path)} in Documents/$folderName';
  }
}
