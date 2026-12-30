// Medidas de desempenho (não roda com os testes normais).
//   flutter test tool/bench/bench_test.dart
// Cada medida imprime "BENCH nome: valor". Rode antes e depois de uma mudança,
// na mesma máquina, e compare. Os números de widget são do modo de teste (JIT,
// sem GPU): valem para comparar, não como tempo real de quadro no aparelho.
import 'dart:ui';

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/clash.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/core/sim.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/ink.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geringonca/ui/menu_page.dart';

import 'package:geringonca/game/account.dart';

import '../../test/account_test.dart' show FakeBackend, settle;
import '../../test/levels_test.dart' show solutionsWithBall;

/// Média em microssegundos de [f], depois de aquecer.
double _us(void Function() f, {int warm = 20, int runs = 200}) {
  for (var i = 0; i < warm; i++) {
    f();
  }
  final sw = Stopwatch()..start();
  for (var i = 0; i < runs; i++) {
    f();
  }
  return sw.elapsedMicroseconds / runs;
}

void _report(String name, num v, String unit) => debugPrint('BENCH $name: ${v.toStringAsFixed(1)} $unit');

void main() {
  setUpAll(() async => initializeForge2D());

  // as engenhocas de referência com mais peças (o pior caso realista)
  final refs = solutionsWithBall().entries.toList()..sort((a, b) => b.value.$1.length.compareTo(a.value.$1.length));
  final big = refs.take(5).toList();

  test('peças mal postas e fora da área (calculado a cada quadro de desenho na construção)', () {
    var total = 0.0;
    for (final MapEntry(key: id, value: (parts, ball)) in big) {
      final lv = kBuiltin.firstWhere((l) => l.id == id);
      final b = ball ?? lv.ball;
      total += _us(() {
        clashes(parts, lv, b);
        parts.where((q) => !partInZone(q, lv.zone)).toList();
      });
    }
    _report('clash_por_quadro (média das 5 maiores, ${big.map((e) => e.value.$1.length).join("/")} peças)', total / big.length, 'µs');
  });

  // engenhoca grande, como um jogador pode montar (o limite é kLimit peças):
  // treliça de barras ligadas, com rodas nos nós
  List<Part> lattice(int n) {
    final out = <Part>[];
    for (var i = 0; out.length < n; i++) {
      final x = 20.0 + (i % 12) * 40, y = 40.0 + (i ~/ 12) * 40;
      out.add(Part.rod(i.isEven ? 'solid' : 'water', Pt(x, y), Pt(x + 40, y)));
      if (out.length < n && i % 3 == 0) out.add(Part.wheel('free', Pt(x, y + 20), 16));
      if (out.length < n) out.add(Part.rod('solid', Pt(x, y), Pt(x, y + 40)));
    }
    return out;
  }

  for (final n in [40, 150]) {
    test('peças mal postas, engenhoca de $n peças', () {
      final lv = kBuiltin.first, parts = lattice(n);
      _report('clash_${n}_pecas', _us(() => clashes(parts, lv, lv.ball), warm: 3, runs: 30) / 1000, 'ms');
      // impressão digital do resultado (tem que ser igual antes e depois)
      final r = clashes(parts, lv, lv.ball);
      debugPrint('BENCH clash_${n}_resultado: ${[for (final (i, q) in parts.indexed) if (r.containsKey(q)) '$i:${r[q]}'].join(',')}');
    });
  }

  test('desenho da engenhoca em construção (um quadro)', () {
    final g = GameController(Store(null));
    final ink = Ink(g, Palette.light, mono: 'IBMPlexMono', display: 'ChakraPetch');
    var total = 0.0;
    for (final MapEntry(key: id, value: (parts, ball)) in big) {
      g.chooseLevel(id);
      g.parts = parts;
      if (ball != null) g.ball0 = ball;
      total += _us(() {
        final rec = PictureRecorder();
        final i = ink.on(Canvas(rec));
        i.parts(g.parts);
        for (final _ in g.clashMap.keys) {}
        for (final _ in g.outOfZone) {}
        rec.endRecording().dispose();
      });
    }
    _report('quadro_construcao', total / big.length, 'µs');
  });

  test('quadro da construção com 150 peças: parado e arrastando uma peça', () {
    final g = GameController(Store(null));
    final ink = Ink(g, Palette.light, mono: 'IBMPlexMono', display: 'ChakraPetch');
    g.parts = lattice(150);
    void frame() {
      final rec = PictureRecorder();
      ink.on(Canvas(rec)).parts(g.parts);
      for (final _ in g.clashMap.keys) {}
      for (final _ in g.outOfZone) {}
      rec.endRecording().dispose();
    }

    _report('quadro_150_parado', _us(frame, warm: 3, runs: 30) / 1000, 'ms');
    final moving = g.parts.first.b!;
    var k = 0;
    _report('quadro_150_arrastando', _us(() {
          moving.x += (k++).isEven ? 1 : -1;
          frame();
        }, warm: 3, runs: 30) /
        1000, 'ms');
  });

  test('cenário com peças que se mexem (redesenhado a cada quadro ao rodar)', () {
    final g = GameController(Store(null));
    final ink = Ink(g, Palette.light, mono: 'IBMPlexMono', display: 'ChakraPetch');
    final all = kBuiltin.where((l) => (l.lifts.isNotEmpty || l.crates.isNotEmpty || l.doors.isNotEmpty) && l.blocks.length + l.hills.length > 1).toList();
    var total = 0.0, worst = 0.0;
    for (final lv in all) {
      final us = _us(() {
        final rec = PictureRecorder();
        ink.on(Canvas(rec)).scenery(lv, null);
        rec.endRecording().dispose();
      }, warm: 5, runs: 40);
      total += us;
      if (us > worst) worst = us;
    }
    _report('cenario_movel (média de ${all.length} fases)', total / all.length, 'µs');
    _report('cenario_movel (pior fase)', worst, 'µs');
  });

  test('registrar uma vitória com quase todas as fases feitas', () {
    final g = GameController(Store(null));
    for (final l in kBuiltin.take(100)) {
      g.progress.recordWin(l, 5, [], l.ball);
    }
    _report('registrar_vitoria', _us(() => g.progress.recordWin(kBuiltin[100], 5, [], kBuiltin[100].ball), warm: 5, runs: 50), 'µs');
  });

  test('ler uma fase do JSON (cartões da comunidade faziam isto a cada build)', () {
    final data = kBuiltin.firstWhere((l) => l.id == 'l103').toJson(withId: false);
    _report('level_from_json', _us(() => Level.fromJson(data), runs: 2000), 'µs');
  });

  test('estilo de texto com a fonte do jogo (cada cartão pede vários)', () {
    _report('google_fonts_estilo', _us(() => withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.black)), runs: 2000), 'µs');
  });

  test('física: um passo de 1/60 s', () {
    var steps = 0;
    final sw = Stopwatch();
    for (final MapEntry(key: id, value: (parts, ball)) in refs) {
      final lv = kBuiltin.firstWhere((l) => l.id == id);
      final s = Sim(lv, parts, ball ?? lv.ball);
      sw.start();
      for (var i = 0; i < 300 && !s.won(); i++) {
        s.step();
        steps++;
      }
      sw.stop();
      s.dispose();
    }
    _report('passo_fisica (${refs.length} fases)', sw.elapsedMicroseconds / steps, 'µs');
  });

  test('rodar no controlador: passo + rastro (2 min de simulação)', () {
    final g = GameController(Store(null));
    final (parts, ball) = solutionsWithBall()['l1']!;
    g.parts = parts;
    if (ball != null) g.ball0 = ball;
    // uma fase sem meta alcançável roda até o limite do rastro
    g.togglePlay();
    g.won = true; // não para ao vencer
    final sw = Stopwatch()..start();
    for (var i = 0; i < 7200; i++) {
      g.tick(1 / 60);
    }
    _report('tick_controlador (7200 passos)', sw.elapsedMicroseconds / 7200, 'µs');
  });

  testWidgets('tela de jogo: reconstruir depois de um aviso do controlador', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameController(Store(null));
    await t.pumpWidget(MaterialApp(home: GamePage(g: g)));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    // pinça-zoom: dois dedos se afastando, um movimento por quadro
    g.pointerDown(1, Pt(100, 300));
    g.pointerDown(2, Pt(200, 300));
    await t.pump(const Duration(milliseconds: 16));
    final sw = Stopwatch()..start();
    for (var i = 0; i < 60; i++) {
      g.pointerMove(2, Pt(210.0 + i * 2, 300));
      await t.pump(const Duration(milliseconds: 16));
    }
    _report('game_page_quadro_pinca_zoom', sw.elapsedMicroseconds / 60 / 1000, 'ms');
    g.pointerUp(2);
    g.pointerUp(1);
    final sw2 = Stopwatch()..start();
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    _report('game_page_quadro_sem_aviso', sw2.elapsedMicroseconds / 60 / 1000, 'ms');
  });

  testWidgets('jogando com o menu e a lista de fases por baixo: quadro por aviso', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameController(Store(null));
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: MenuPage(g: g)));
    for (final w in [LevelsPage(g: g), GamePage(g: g)]) {
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => w));
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }
    final sw = Stopwatch()..start();
    for (var i = 0; i < 30; i++) {
      g.notifyListeners();
      await t.pump(const Duration(milliseconds: 16));
    }
    _report('jogo_sobre_o_menu_quadro_por_aviso', sw.elapsedMicroseconds / 30 / 1000, 'ms');
  });

  testWidgets('comunidade com 40 fases: quadro depois de um aviso', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
    final g1 = GameController(Store(null));
    final a1 = Account(fb, g1.progress, pushDelay: Duration.zero);
    await t.runAsync(() async {
      await a1.signIn('ana@x.com', 'segredo');
      await settle();
      for (var i = 0; i < 40; i++) {
        final id = g1.progress.saveLevel(Level.fromJson(kBuiltin[i].toJson(withId: false))..name = 'Fase $i');
        g1.progress.markVerified(id);
        await a1.publish(id, true);
      }
      fb.user = null;
    });
    final g = GameController(Store(null))..account = Account(fb, GameController(Store(null)).progress, pushDelay: Duration.zero);
    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g)));
    await t.runAsync(() => settle());
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    final sw = Stopwatch()..start();
    for (var i = 0; i < 30; i++) {
      g.notifyListeners();
      await t.pump(const Duration(milliseconds: 16));
    }
    _report('comunidade_quadro_por_aviso', sw.elapsedMicroseconds / 30 / 1000, 'ms');
  });

  testWidgets('telas do menu: primeiro quadro', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameController(Store(null));
    Future<double> first(Widget w) async {
      await t.pumpWidget(const SizedBox());
      final sw = Stopwatch()..start();
      await t.pumpWidget(MaterialApp(home: w));
      return sw.elapsedMicroseconds / 1000;
    }

    // aquece bastante: com pouco aquecimento, o número depende dos testes de antes
    for (var i = 0; i < 30; i++) {
      await first(LevelsPage(g: g));
      await first(MenuPage(g: g));
    }
    var ms = 0.0;
    for (var i = 0; i < 5; i++) {
      ms += await first(LevelsPage(g: g));
    }
    _report('levels_page_primeiro_quadro', ms / 5, 'ms');
    ms = 0;
    for (var i = 0; i < 5; i++) {
      ms += await first(MenuPage(g: g));
    }
    _report('menu_page_primeiro_quadro', ms / 5, 'ms');
    // rolar a lista de fases: quadros seguintes
    await t.pumpWidget(MaterialApp(home: LevelsPage(g: g)));
    final sw = Stopwatch()..start();
    for (var i = 0; i < 30; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await t.pump(const Duration(milliseconds: 16));
    }
    _report('levels_page_rolagem (por quadro)', sw.elapsedMicroseconds / 30 / 1000, 'ms');
  });
}
