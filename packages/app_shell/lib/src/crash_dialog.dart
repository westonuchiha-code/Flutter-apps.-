import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:qr/qr.dart';

import 'crash_report.dart';

/// Shows [report] at start: what happened, the last actions, and a QR code
/// of the whole report to scan with a phone. A controller's A (or B,
/// Start) closes it, as do Enter, Escape and a tap on OK.
Future<void> showCrashReportDialog(BuildContext context, CrashReport report) =>
    showDialog<void>(
      context: context,
      builder: (_) => CrashReportDialog(report: report),
    );

class CrashReportDialog extends StatelessWidget {
  const CrashReportDialog({super.key, required this.report});
  final CrashReport report;

  @override
  Widget build(BuildContext context) {
    final payload = report.qrPayload();
    void close() => Navigator.of(context).maybePop();
    final theme = Theme.of(context);
    final summary = report.summary();
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width > 700;
    final side = (screen.shortestSide * (wide ? 0.6 : 0.7)).clamp(140.0, 340.0);
    final qr = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: side,
          child: QrBox(data: payload),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: side,
          child: Text(
            'Scan with your phone and paste the text to Claude.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
    final text = Text(
      summary.join('\n'),
      style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
    );
    return PadListener(
      onButton: (b) {
        if (b == PadButton.south ||
            b == PadButton.east ||
            b == PadButton.start) {
          close();
        }
      },
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(report.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: text),
                              const SizedBox(width: 16),
                              SizedBox(width: side, child: qr),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(child: qr),
                              const SizedBox(height: 12),
                              text,
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    autofocus: true,
                    onPressed: close,
                    child: const Text('OK (A)'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A QR code of [data] (byte mode, lowest error correction: the most
/// room), black on a white square with the quiet zone round it.
class QrBox extends StatelessWidget {
  const QrBox({super.key, required this.data});
  final String data;

  /// The code's modules, or null if [data] is too long for any QR code.
  static QrImage? encode(String data) {
    try {
      final bytes = Uint8List.fromList(utf8.encode(data));
      return QrImage(
        QrCode(
          payload: QrPayload.fromTypedData(bytes),
          errorCorrectLevel: QrErrorCorrectLevel.low,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = encode(data);
    if (image == null) {
      return const ColoredBox(
        color: Colors.white,
        child: Center(child: Text('(too long for a QR code)')),
      );
    }
    return CustomPaint(painter: _QrPainter(image));
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image);
  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 4;
    final n = image.moduleCount;
    final side = size.shortestSide;
    final cell = side / (n + quiet * 2);
    canvas.drawRect(
      Offset.zero & Size.square(side),
      Paint()..color = Colors.white,
    );
    final dark = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    final path = Path();
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!image.isDark(y, x)) continue;
        path.addRect(
          Rect.fromLTWH(
            (x + quiet) * cell,
            (y + quiet) * cell,
            cell + 0.5,
            cell + 0.5,
          ),
        );
      }
    }
    canvas.drawPath(path, dark);
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}
