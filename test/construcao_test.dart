// Ferramentas da bancada: selecionar, duplicar, girar, mover, apagar e os limites.
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';

void main() {
  late GameController g;
  setUp(() {
    g = GameController(Store(null))
      ..clear()
      ..viewWidth = kW;
    // roda e barra soltas, longe da bola
    g.parts.addAll([Part.wheel('free', Pt(100, 350), 28), Part.rod('solid', Pt(180, 320), Pt(260, 320))]);
  });

  void drag(Pt a, Pt b) {
    g
      ..pointerDown(1, a)
      ..pointerMove(1, Pt((a.x + b.x) / 2, (a.y + b.y) / 2))
      ..pointerMove(1, b)
      ..pointerUp(1);
  }

  String snap() => [for (final q in g.parts) q.toJson()].toString();

  test('retângulo seleciona só o que está inteiro dentro; tocar no vazio limpa', () {
    g.setTool('select');
    drag(Pt(60, 300), Pt(140, 400));
    expect(g.sel, {g.parts[0]});
    drag(Pt(60, 290), Pt(290, 400));
    expect(g.sel, g.parts.toSet());
    expect(g.selText, '2 peças');
    drag(Pt(320, 290), Pt(321, 290));
    expect(g.sel, isEmpty);
    g.selectAll();
    expect(g.selText, '2 peças + bola');
  });

  test('duplicar cria peças novas em outro lugar, com desfazer', () {
    final before = snap();
    g.duplicateSel();
    expect(g.parts, hasLength(2), reason: 'nada selecionado');
    g
      ..sel = g.parts.toSet()
      ..duplicateSel();
    expect(g.parts, hasLength(4));
    expect(g.sel, g.parts.skip(2).toSet(), reason: 'a cópia fica selecionada');
    expect(g.parts[2].c!.key, isNot(g.parts[0].c!.key));
    expect(g.clashMap, isEmpty);
    expect(g.outOfZone, isEmpty);
    g.undo();
    expect(snap(), before);
    g.redo();
    expect(g.parts, hasLength(4));
  });

  test('duplicar não passa do limite de peças', () {
    while (g.parts.length < kLimit) {
      g.parts.add(Part.wheel('free', Pt(100, 350), 28));
    }
    g
      ..sel = {g.parts.first}
      ..duplicateSel();
    expect(g.parts, hasLength(kLimit));
    g.setTool('free');
    g
      ..pointerDown(1, Pt(300, 300))
      ..pointerUp(1);
    expect(g.parts, hasLength(kLimit));
    expect(g.hint, contains('150'));
  });

  test('girar 90° quatro vezes volta ao começo; sem espaço, recusa', () {
    final rod = g.parts[1];
    g.sel = {rod};
    g.rotateSel(90);
    expect(rod.a!.x, closeTo(rod.b!.x, .01), reason: 'ficou em pé');
    for (var i = 0; i < 3; i++) {
      g.rotateSel(90);
    }
    expect((rod.a!.x, rod.a!.y, rod.b!.x, rod.b!.y), (180, 320, 260, 320));
    final z = g.level.zone;
    // colada no alto da área verde: em pé, sairia dela
    rod.a!.y = rod.b!.y = z.y + 2;
    final before = snap();
    g.rotateSel(90);
    expect(snap(), before);
    expect(g.hint, contains('área verde'));
  });

  test('mover a seleção para na borda da área verde e desfaz de uma vez', () {
    final before = snap();
    g
      ..setTool('select')
      ..sel = {g.parts[0]};
    drag(Pt(100, 350), Pt(-400, 350));
    expect(g.parts[0].c!.x, closeTo(g.level.zone.x + 28, .01), reason: 'a roda inteira continua dentro');
    expect(g.parts[1].a!.x, 180, reason: 'a barra não estava selecionada');
    g.undo();
    expect(snap(), before);
  });

  test('segundo dedo no meio do arraste desfaz o arraste', () {
    final before = snap();
    g
      ..setTool('move')
      ..pointerDown(1, Pt(100, 350))
      ..pointerMove(1, Pt(120, 380))
      ..pointerDown(2, Pt(300, 300));
    expect(snap(), before);
    g
      ..pointerUp(2)
      ..pointerUp(1);
    expect(snap(), before);
  });

  test('mover o eixo de uma roda leva junto a barra presa na borda', () {
    final w = g.parts[0], rim = w.perim.first;
    final rod = Part.rod('solid', rim.copy(), Pt(rim.x + 60, rim.y - 60));
    g.parts
      ..removeLast()
      ..add(rod);
    final dx = rod.a!.x - w.c!.x, dy = rod.a!.y - w.c!.y;
    g.setTool('move');
    drag(Pt(100, 350), Pt(110, 370));
    expect(w.c!.y, isNot(350));
    expect(rod.a!.x - w.c!.x, closeTo(dx, .02));
    expect(rod.a!.y - w.c!.y, closeTo(dy, .02));
  });

  test('apagar: a ferramenta tira a peça tocada; a seleção sai inteira', () {
    g.setTool('del');
    g
      ..pointerDown(1, Pt(220, 320))
      ..pointerUp(1);
    expect(g.parts.single.isWheel, isTrue);
    g.deleteSel();
    expect(g.parts, hasLength(1), reason: 'nada selecionado');
    g
      ..selectAll()
      ..deleteSel();
    expect(g.parts, isEmpty);
  });
}
