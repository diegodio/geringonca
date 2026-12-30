// O que foi guardado para não refazer à toa (estilos, miniaturas, contornos do
// cenário, telas cobertas) continua certo quando as coisas mudam.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/ink.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/level_thumb.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:google_fonts/google_fonts.dart';

import 'account_test.dart' show FakeBackend, settle;

/// Servidor que demora um pouco para gravar, como a internet de verdade.
class _SlowBackend extends FakeBackend {
  @override
  Future<String> saveLevel(String? id, String name, Map<String, dynamic> data, bool verified) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.saveLevel(id, name, data, verified);
  }
}

Future<Uint8List> _scenery(Ink ink, Level lv) async {
  final rec = ui.PictureRecorder();
  ink.on(Canvas(rec)).scenery(lv, null, rulers: false);
  final img = await rec.endRecording().toImage(kW.toInt(), kH.toInt());
  return (await img.toByteData())!.buffer.asUint8List();
}

void main() {
  testWidgets('os estilos guardados são iguais aos do google_fonts', (t) async {
    final a = GameFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.red);
    expect(a, withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.red)));
    expect(GameFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.red), same(a));
    expect(GameFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.blue), isNot(a));
    expect(GameFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1), withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1)));
    expect(GameFonts.chakraPetch(height: 1.2), withSymbols(GoogleFonts.chakraPetch(height: 1.2)));
  });

  test('a posição de cada fase pronta sai certa pelo id', () {
    for (final (i, l) in kBuiltin.indexed) {
      expect(builtinIndex(l.id), i);
    }
    expect(builtinIndex('nada'), -1);
    expect(builtinIndex(null), -1);
    expect(isBuiltin(null), isFalse);
  });

  testWidgets('o cenário guardado acompanha as mudanças da fase', (t) async {
    await t.runAsync(() async {
      final ink = Ink(GameController(Store(null)), Palette.light, mono: 'IBMPlexMono', display: 'ChakraPetch');
      final lv = blankLevel()
        ..blocks.add(R(300, 400, 80, 100))
        ..hills.add(R(500, 420, 200, 80));
      final before = await _scenery(ink, lv);
      expect(await _scenery(ink, lv), before, reason: 'repetir não muda nada');
      final changes = <void Function()>[
        () => lv.blocks.first.x = 340, // arrastar no lugar
        () => lv.hills.first.h = 60,
        () => lv.blocks.add(R(380, 440, 60, 60)),
        () => lv.hills.clear(),
        () => lv.ground = false,
      ];
      var last = before;
      for (final change in changes) {
        change();
        final now = await _scenery(ink, lv);
        expect(now, isNot(last), reason: 'a mudança aparece');
        // igual ao de uma cópia, que nunca foi desenhada
        expect(now, await _scenery(ink, lv.copy()));
        last = now;
      }
    });
  });

  test('envios ao mesmo tempo não criam a fase duas vezes na nuvem', () async {
    final fb = _SlowBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
    final g = GameController(Store(null));
    final a = Account(fb, g.progress, pushDelay: const Duration(days: 1));
    await a.signIn('ana@x.com', 'segredo');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final id = g.progress.saveLevel(blankLevel()..name = 'Minha');
    g.progress.markVerified(id);
    // o envio automático começa e a pessoa toca em Publicar antes de ele acabar
    final auto = a.push();
    expect(await a.publish(id, true), isNull);
    await auto;
    expect(fb.levelsOf['u-ana@x.com'], hasLength(1));
    expect(fb.public, hasLength(1));
    // um envio que falha não trava os seguintes
    g.progress.saveLevel(blankLevel()..name = 'Outra');
    fb.offline = true;
    await a.push();
    expect(a.syncError, isNotNull);
    fb.offline = false;
    await a.push();
    expect(a.syncError, isNull);
    expect(fb.levelsOf['u-ana@x.com'], hasLength(2));
    a.dispose();
  });

  testWidgets('comunidade com 40 fases: só monta as de perto e chega até a última', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
    final g = GameController(Store(null));
    await t.runAsync(() async {
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      for (var i = 0; i < 40; i++) {
        final id = g.progress.saveLevel(Level.fromJson(kBuiltin[i].toJson(withId: false))..name = 'Fase $i');
        g.progress.markVerified(id);
        await a.publish(id, true);
      }
      g.account = a;
    });
    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g)));
    await t.runAsync(() => settle());
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('Fase 0'), 200, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(find.byType(LevelThumb).evaluate().length, lessThan(20));
    // um aviso do jogo não troca a fase das miniaturas (trocar faria redesenhar)
    final shown = t.widgetList<LevelThumb>(find.byType(LevelThumb)).map((w) => w.lv).toList();
    g.tell('oi');
    await t.pump();
    final again = t.widgetList<LevelThumb>(find.byType(LevelThumb)).map((w) => w.lv).toList();
    expect(again.length, shown.length);
    for (final (i, lv) in shown.indexed) {
      expect(again[i], same(lv));
    }
    await t.scrollUntilVisible(find.text('Fase 39'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('Fase 39'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    g.account!.dispose();
  });

  testWidgets('a lista de fases coberta pela bancada espera, e volta atualizada', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameController(Store(null));
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: LevelsPage(g: g)));
    Finder done(int n, {bool offstage = false}) => find.textContaining('$n/9', skipOffstage: !offstage);
    expect(done(0), findsWidgets);
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => GamePage(g: g)));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    g.progress.recordWin(kBuiltin.first, 5, [], kBuiltin.first.ball);
    g.tell('oi');
    await t.pump(const Duration(milliseconds: 16));
    expect(done(1, offstage: true), findsNothing, reason: 'coberta, não se reconstrói');
    nav.currentState!.pop();
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(done(1), findsWidgets, reason: 'na volta, já mostra a vitória');
    // e continua reagindo depois de voltar
    g.progress.recordWin(kBuiltin[1], 5, [], kBuiltin[1].ball);
    g.tell('oi');
    await t.pump();
    expect(done(2), findsWidgets);
  });
}
