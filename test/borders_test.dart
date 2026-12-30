// Bordas da fase: cada lado fecha ou abre, no editor e na física. E a etiqueta
// "NOVA" das fases que acabaram de entrar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Vector2, initializeForge2D;
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/core/sim.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/progress.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Onde a bola está depois de [secs] segundos com uma velocidade inicial.
Pt _after(Level lv, double vx, double vy, double secs) {
  final s = Sim(lv, [], lv.ball.copy());
  try {
    s.ball.linearVelocity = Vector2(vx, vy);
    while (s.t < secs) {
      s.step();
    }
    final p = s.pose(s.ball);
    return Pt(p.x, p.y);
  } finally {
    s.dispose();
  }
}

Level _lab({bool top = false, bool left = false, bool right = false}) => Level(
    name: 'lab', zone: R(0, 0, 100, 100), goal: R(480, 0, 10, 10), ball: Pt(500, 300), topClosed: top, leftOpen: left, rightOpen: right);

void main() {
  setUpAll(() async => initializeForge2D());

  test('lado fechado segura a bola, lado aberto deixa sair', () {
    expect(_after(_lab(), 15, 0, 2).x, lessThan(kW));
    expect(_after(_lab(right: true), 15, 0, 2).x, greaterThan(kW));
    expect(_after(_lab(), -15, 0, 2).x, greaterThan(0));
    expect(_after(_lab(left: true), -15, 0, 2).x, lessThan(0));
    expect(_after(_lab(), 0, -12, .8).y, lessThan(0));
    expect(_after(_lab(top: true), 0, -12, .8).y, greaterThan(0));
  });

  test('as bordas são salvas; fase sem mudança grava como antes', () {
    final plain = _lab().toJson();
    expect(plain.keys, isNot(anyOf(contains('topClosed'), contains('leftOpen'), contains('rightOpen'))));
    final b = Level.fromJson(_lab(top: true, right: true).toJson());
    expect([b.topClosed, b.leftOpen, b.rightOpen], [true, false, true]);
  });

  test('editor: botões, atalhos, desfazer e espelhar', () {
    final g = GameController(Store(null))..newLevel();
    List<bool> sides() => [for (final s in ['top', 'bottom', 'left', 'right']) g.sideClosed(s)];
    expect(sides(), [false, true, true, true]);
    g.toggleSide('top');
    g.toggleSide('left');
    expect(sides(), [true, true, false, true]);
    g.mirrorLevel();
    expect(sides(), [true, true, true, false]);
    g.setSides({'top': false, 'bottom': false, 'left': false, 'right': false});
    expect(sides(), [false, false, false, false]);
    g.editUndo();
    expect(sides(), [true, true, true, false]);
  });

  test('etiqueta NOVA sai quando a fase é aberta, e isso fica salvo', () async {
    SharedPreferences.setMockInitialValues({});
    final store = Store(await SharedPreferences.getInstance());
    expect(kNewLevels, everyElement(predicate(isBuiltin)));
    final g = GameController(store);
    expect(g.progress.isNew('l105'), isTrue);
    expect(g.progress.isNew('l1'), isFalse);
    g.selectLevel('l105');
    expect(g.progress.isNew('l105'), isFalse);
    expect(Progress(store).isNew('l105'), isFalse);
    expect(Progress(store).isNew('l106'), isTrue);
  });

  for (final size in const [Size(390, 844), Size(844, 390), Size(1280, 800)]) {
    testWidgets('tela inicial: cartões do mesmo tamanho em ${size.width.round()}×${size.height.round()}', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: MenuPage(g: GameController(Store(null)))));
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      final cards = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_HomeCard', skipOffstage: false);
      final sizes = {for (final e in cards.evaluate()) e.size};
      expect(cards.evaluate().length, greaterThanOrEqualTo(5));
      expect(sizes, hasLength(1));
    });
  }
}
