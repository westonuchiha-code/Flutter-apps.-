// flutter test tool/brush2_piece_test.dart --dart-define=OUT=<folder>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

import 'brush2_piece.dart';

void main() {
  test('piece', () {
    const out = String.fromEnvironment('OUT', defaultValue: '.');
    final e = brush2Piece();
    File('$out/piece_x6.png')
        .writeAsBytesSync(px.spriteSheetPng(e.sprite, scale: 6));
  });
}
