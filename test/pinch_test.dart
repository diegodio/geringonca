// Pinça-zoom: a bancada acompanha os dedos, e a tela só é refeita quando o
// estado de zoom muda (aparece o botão de ver a bancada inteira).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/game_page.dart';

void main() {
  setUpAll(() async => initializeForge2D());

  testWidgets('pinça-zoom: avisa a tela só ao entrar e sair do zoom', (t) async {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameController(Store(null));
    await t.pumpWidget(MaterialApp(home: GamePage(g: g)));
    await t.pump(const Duration(milliseconds: 16));
    var notes = 0, redraws = 0;
    g.addListener(() => notes++);
    final wake = g.redrawOut!;
    g.redrawOut = () {
      redraws++;
      wake();
    };
    expect(find.byTooltip('Ver a bancada inteira'), findsNothing);
    g.pointerDown(1, Pt(100, 300));
    g.pointerDown(2, Pt(200, 300));
    notes = 0;
    for (var i = 1; i <= 30; i++) {
      g.pointerMove(2, Pt(200.0 + i * 4, 300));
    }
    expect(g.cam.z, closeTo(2.2, 1e-9));
    expect(notes, 1, reason: 'só quando passou a ter zoom');
    expect(redraws, 29);
    await t.pump(const Duration(milliseconds: 16));
    expect(find.byTooltip('Ver a bancada inteira'), findsOneWidget);
    // voltando ao tamanho normal, avisa de novo
    for (var i = 29; i >= 0; i--) {
      g.pointerMove(2, Pt(200.0 + i * 4, 300));
    }
    expect(g.cam.z, 1);
    expect(notes, 2);
    g.pointerUp(2);
    g.pointerUp(1);
    await t.pump(const Duration(milliseconds: 16));
    expect(find.byTooltip('Ver a bancada inteira'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
