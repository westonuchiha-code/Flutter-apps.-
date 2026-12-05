// Battery on Android: the 3D preview is drawn at most 60 times a second.
// Phones with 90 or 120 Hz screens would otherwise draw it up to twice as
// often for no visible gain (the motion is keyed well below that). Nothing
// changes on 60 Hz screens (the Retroid), on Windows or on Linux.
import 'dart:io' show Platform;

/// The shortest time between two drawn frames on Android (a hair under
/// 1/60 s, so a 60 Hz screen keeps every frame).
const androidFrameGap = Duration(microseconds: 15500);

final bool _capped = Platform.isAndroid;

/// Whether the frame at [now] can be skipped, the last one drawn having
/// been at [last] (Duration.zero: none yet).
bool skipFrame(Duration now, Duration last, {bool? capped}) =>
    (capped ?? _capped) &&
    last != Duration.zero &&
    now - last < androidFrameGap;
