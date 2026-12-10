// Imagens das prévias de link (WhatsApp, Instagram etc.): a miniatura de cada
// fase da comunidade, com o mesmo desenho dos cartões do menu, e a imagem geral
// do jogo (logotipo sobre o papel milimetrado).
// Rodar (depois de `python3 tool/gen_previews.py fetch <pasta>`):
//   PREVIEW_DIR=<pasta> flutter test tool/make_previews_test.dart
// Lê <pasta>/previews.json e grava <pasta>/og.png e <pasta>/f/<código>/og.png.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/ink.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/level_thumb.dart';
import 'package:geringonca/ui/logo.dart';

// tamanho recomendado para prévias grandes (proporção 1,91:1)
const _w = 1200, _h = 630;

Future<void> _png(String path, void Function(Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final img = await rec.endRecording().toImage(_w, _h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  setUpAll(() async => initializeForge2D());
  test('gera as imagens das prévias de link', () async {
    final dir = Platform.environment['PREVIEW_DIR'];
    if (dir == null) return; // rodado junto dos testes comuns: nada a fazer
    const c = Palette.light;
    final ink = Ink(GameController(Store(null)), c, mono: 'monospace', display: 'sans-serif');
    // a fase ocupa a altura toda, centrada; o papel continua dos lados
    const th = _h * 1.0, tw = th * kW / kH;
    void level(Canvas cv, Level lv) {
      cv.drawRect(const Rect.fromLTWH(0, 0, _w * 1.0, _h * 1.0), Paint()..color = c.paper);
      cv.save();
      cv.translate((_w - tw) / 2, 0);
      paintLevelThumb(cv, const Size(tw, th), lv, ink);
      cv.restore();
    }

    // imagem geral: o logotipo no meio do papel
    await _png('$dir/og.png', (cv) {
      cv.drawRect(const Rect.fromLTWH(0, 0, _w * 1.0, _h * 1.0), Paint()..color = c.paper);
      final grid = Paint()
        ..color = c.gridMajor
        ..strokeWidth = 1.5;
      for (var x = 0.0; x <= _w; x += 60) {
        cv.drawLine(Offset(x, 0), Offset(x, _h * 1.0), grid);
      }
      for (var y = 0.0; y <= _h; y += 60) {
        cv.drawLine(Offset(0, y), Offset(_w * 1.0, y), grid);
      }
      final word = LogoArt.word();
      const lw = 960.0;
      final lh = lw * word.bounds.height / word.bounds.width;
      cv.save();
      cv.translate((_w - lw) / 2, (_h - lh) / 2);
      LogoPainter(word, c).paint(cv, Size(lw, lh));
      cv.restore();
    });

    final list = jsonDecode(File('$dir/previews.json').readAsStringSync())['levels'] as List;
    var n = 0;
    for (final e in list) {
      final code = e['code'] as String;
      await _png('$dir/f/$code/og.png', (cv) => level(cv, Level.fromJson(e['data'])));
      n++;
    }
    // ignore: avoid_print
    print('prévias: $n fases');
  });
}
