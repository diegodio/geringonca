// Imagem da vitória para compartilhar: o logo, a fase com a engenhoca montada,
// o tempo, as peças, o custo, as medalhas e o endereço do jogo. Retrato 4:5
// (1080 × 1350), o formato que o Instagram e o WhatsApp mostram inteiro.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Ink;
import 'package:google_fonts/google_fonts.dart';

import '../core/i18n.dart';
import '../core/model.dart';
import '../game/controller.dart';
import '../game/ink.dart';
import '../game/palette.dart';
import 'level_thumb.dart';
import 'logo.dart';

const kWinImageW = 1080.0, kWinImageH = 1350.0;

/// Desenha a imagem da vitória [i] da fase aberta e devolve o PNG.
Future<Uint8List> winImagePng(GameController g, Palette c, WinInfo i, {String by = ''}) async {
  final rec = ui.PictureRecorder();
  paintWinImage(Canvas(rec), g, c, i, by: by);
  final img = await rec.endRecording().toImage(kWinImageW.toInt(), kWinImageH.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

void paintWinImage(Canvas canvas, GameController g, Palette c, WinInfo i, {String by = ''}) {
  const w = kWinImageW, h = kWinImageH, pad = 60.0;
  canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = c.bg);

  double text(String s, double y, TextStyle st, {double x = pad, double maxW = w - pad * 2, TextAlign align = TextAlign.left}) {
    final tp = TextPainter(text: TextSpan(text: s, style: withSymbols(st)), textDirection: TextDirection.ltr, textAlign: align, maxLines: 1, ellipsis: '…')
      ..layout(minWidth: maxW, maxWidth: maxW);
    tp.paint(canvas, Offset(x, y));
    return y + tp.height;
  }

  // logo
  final logo = LogoArt.word();
  const logoH = 100.0;
  final logoW = logoH * logo.bounds.width / logo.bounds.height;
  canvas.save();
  canvas.translate((w - logoW) / 2, 48);
  LogoPainter(logo, c).paint(canvas, Size(logoW, logoH));
  canvas.restore();

  // nome da fase e "Fase concluída!"
  var y = text(tr('Fase concluída!'), 170, GoogleFonts.chakraPetch(fontSize: 40, fontWeight: FontWeight.w700, color: c.goalText), align: TextAlign.center);
  y = text(tr(g.level.name), y + 2, GoogleFonts.chakraPetch(fontSize: 58, fontWeight: FontWeight.w700, color: c.ink), align: TextAlign.center);

  // a bancada com a engenhoca, num cartão
  const thumbW = w - pad * 2, thumbH = thumbW * kH / kW;
  final top = y + 22;
  final card = RRect.fromRectAndRadius(Rect.fromLTWH(pad, top, thumbW, thumbH), const Radius.circular(18));
  canvas.save();
  canvas.clipRRect(card);
  canvas.translate(pad, top);
  final ink = Ink(g, c, mono: withSymbols(GoogleFonts.ibmPlexMono()).fontFamily!, display: withSymbols(GoogleFonts.chakraPetch()).fontFamily!);
  paintLevelThumb(canvas, const Size(thumbW, thumbH), g.level, ink, parts: g.parts, ball: g.ball0);
  canvas.restore();
  canvas.drawRRect(card, Paint()
    ..color = c.line
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3);

  // tempo grande, e peças e custo embaixo
  y = text('${fmt(i.t)} s', top + thumbH + 16, GoogleFonts.ibmPlexMono(fontSize: 108, fontWeight: FontWeight.w700, color: c.ink), align: TextAlign.center);
  y = text('${trN(i.n, '1 peça', '{n} peças')} · \$${i.c}', y, GoogleFonts.ibmPlexMono(fontSize: 38, color: c.muted), align: TextAlign.center);

  // medalhas da fase (só as que ela tem)
  final medals = [
    if (i.tg.t != null) (tr('Tempo'), i.m['t'] == true),
    if (i.tg.n != null) (tr('Peças'), i.m['n'] == true),
    if (i.tg.c != null) (tr('Custo'), i.m['c'] == true),
  ];
  if (medals.isNotEmpty) {
    const slot = 250.0;
    final x0 = (w - slot * medals.length) / 2, my = y + 14;
    for (final (k, (name, on)) in medals.indexed) {
      final cx = x0 + slot * k + slot / 2;
      final star = TextPainter(
          text: TextSpan(
              text: String.fromCharCode((on ? Icons.star : Icons.star_border).codePoint),
              style: TextStyle(fontFamily: Icons.star.fontFamily, package: Icons.star.fontPackage, fontSize: 56, color: on ? c.medal : c.muted)),
          textDirection: TextDirection.ltr)
        ..layout();
      star.paint(canvas, Offset(cx - star.width / 2, my));
      text(name, my + 60, GoogleFonts.ibmPlexSans(fontSize: 30, fontWeight: FontWeight.w600, color: on ? c.ink : c.muted), x: cx - slot / 2, maxW: slot, align: TextAlign.center);
    }
  }

  // rodapé: quem jogou e onde jogar
  final foot = by.isEmpty ? tr('Jogue grátis no navegador') : tr('{p} · jogue grátis no navegador', {'p': by});
  text(foot, h - 122, GoogleFonts.ibmPlexSans(fontSize: 32, color: c.muted), align: TextAlign.center);
  text('diegodio.github.io/geringonca', h - 76, GoogleFonts.ibmPlexMono(fontSize: 36, fontWeight: FontWeight.w700, color: c.accent), align: TextAlign.center);
}
