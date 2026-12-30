// A bancada desenha tudo sem erro: cada ferramenta do editor (rascunho, alças e
// medidas), a lupa, as marcas e as peças rodando.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show initializeForge2D;
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/game_page.dart';

import 'levels_test.dart' show solutionsWithBall;

void main() {
  setUpAll(() async => initializeForge2D());

  Future<GameController> bench(WidgetTester t, void Function(GameController) prepare) async {
    t.view
      ..physicalSize = const Size(1200, 900)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameController(Store(null));
    prepare(g);
    await t.pumpWidget(MaterialApp(home: GamePage(g: g)));
    await t.pump(const Duration(milliseconds: 16));
    return g;
  }

  Future<void> frame(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 16));
    expect(t.takeException(), isNull);
  }

  testWidgets('editor: desenhar, selecionar, arrastar e apagar cada elemento', (t) async {
    final g = await bench(t, (g) => g.newLevel());
    final lv = g.editLevel!;
    final kinds = <String, int Function(Level)>{
      'block': (l) => l.blocks.length,
      'crate': (l) => l.crates.length,
      'hill': (l) => l.hills.length,
      'plat': (l) => l.plats.length,
      'lift': (l) => l.lifts.length,
      'seesaw': (l) => l.seesaws.length,
      'door': (l) => l.doors.length,
      'button': (l) => l.buttons.length,
      'magN': (l) => l.magnets.length,
      'magS': (l) => l.magnets.length,
    };
    expect(lv.ground, isTrue);
    for (final MapEntry(key: tool, value: count) in kinds.entries) {
      final n = count(g.editLevel!);
      g
        ..setETool(tool)
        ..pointerDown(1, Pt(460, 120));
      await frame(t);
      g.pointerMove(1, Pt(620, 220));
      await frame(t); // rascunho e medidas
      g.pointerUp(1);
      await frame(t);
      expect(count(g.editLevel!), n + 1, reason: tool);
      // selecionado: contorno e alças; arrastando, as medidas
      g.setETool('eselect');
      final at = tool == 'button' || tool.startsWith('mag') || tool == 'lift' ? Pt(460, 120) : Pt(540, tool == 'hill' ? 200 : 170);
      g.pointerDown(1, at);
      await frame(t);
      expect(g.selected, isNotNull, reason: '$tool selecionado');
      g.pointerMove(1, Pt(at.x + 40, at.y + 40));
      await frame(t);
      g.pointerUp(1);
      await frame(t);
      g
        ..setETool('edel')
        ..pointerDown(1, Pt(at.x + 40, at.y + 40))
        ..pointerUp(1);
      await frame(t);
      expect(count(g.editLevel!), n, reason: '$tool apagado');
    }
  });

  testWidgets('lupa em cada posição, com o dedo nos dois lados', (t) async {
    final g = await bench(t, (g) => g.clear());
    for (final pos in LensPos.values) {
      g.setLensPos(pos);
      for (final x in [60.0, 330.0]) {
        g
          ..setTool('rod')
          ..pointerDown(1, Pt(200, 300))
          ..pointerMove(1, Pt(x, 290));
        await frame(t);
        expect(g.action, isNotNull);
        g.pointerUp(1);
        await frame(t);
        g.clear();
      }
    }
  });

  testWidgets('rodar as fases com cenário que se mexe, com pausa e câmera lenta', (t) async {
    final ref = solutionsWithBall();
    bool moving(Level l) => l.lifts.isNotEmpty || l.seesaws.isNotEmpty || l.doors.isNotEmpty || l.crates.isNotEmpty || l.magnets.isNotEmpty;
    final g = await bench(t, (_) {});
    for (final lv in kBuiltin.where((l) => moving(l) && ref.containsKey(l.id)).take(20)) {
      final (parts, ball) = ref[lv.id]!;
      g
        ..selectLevel(lv.id!)
        ..parts = parts.map((q) => q.copy()).toList();
      if (ball != null) g.ball0 = ball.copy();
      g.togglePlay();
      expect(g.mode, Mode.run, reason: lv.id);
      for (var i = 0; i < 20; i++) {
        await frame(t);
      }
      g
        ..setSpeed(.25)
        ..togglePause();
      await frame(t);
      g
        ..stepForward()
        ..setSpeed(1)
        ..stop();
      await frame(t);
    }
  });
}
