// A bancada de verdade (Flame): dedos, mouse, o que aparece ao construir,
// a lupa, as marcas curtas e o logotipo.
import 'dart:ui' as ui;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Draggable, Ink;
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show initializeForge2D;
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/fx.dart';
import 'package:geringonca/game/ink.dart';
import 'package:geringonca/game/oficina_game.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/logo.dart';

import 'ajuda.dart';

final _bench = find.byWidgetPredicate((w) => w is GameWidget);

OficinaGame _game(WidgetTester t) => (t.widget(_bench) as GameWidget).game! as OficinaGame;

/// Ponto da bancada (sem zoom) na tela.
Offset _at(WidgetTester t, Pt p) {
  final r = t.getRect(_bench);
  return r.topLeft + Offset(p.x * r.width / kW, p.y * r.height / kH);
}

Future<GameController> _open(WidgetTester t) async {
  screen(t);
  final g = GameController(Store(null))..clear();
  await t.pumpWidget(MaterialApp(home: GamePage(g: g)));
  await frames(t);
  return g;
}

/// Encosta o dedo em [a] e arrasta até [b], sem soltar.
Future<TestGesture> _hold(WidgetTester t, Pt a, Pt b) async {
  final d = await t.startGesture(_at(t, a));
  await t.pump(const Duration(milliseconds: 16));
  for (var i = 1; i <= 5; i++) {
    await d.moveTo(_at(t, Pt(a.x + (b.x - a.x) * i / 5, a.y + (b.y - a.y) * i / 5)));
    await t.pump(const Duration(milliseconds: 16));
  }
  return d;
}

/// Pixels de uma área da bancada, para saber se o desenho mudou.
Future<List<int>> _shot(WidgetTester t) async {
  final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
  final r = t.getRect(_bench);
  return (await t.runAsync(() async {
    final img = await layer.toImage(r);
    final b = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List().toList();
    img.dispose();
    return b;
  }))!;
}

void main() {
  setUpAll(() async => initializeForge2D());

  testWidgets('dedo: toque põe roda, arraste faz barra, com o rascunho na tela', (t) async {
    final g = await _open(t);
    g.setTool('free');
    await t.tapAt(_at(t, Pt(100, 350)));
    await frames(t, 5);
    expect(g.parts.single.isWheel, isTrue);
    g.setTool('rod');
    final d = await _hold(t, Pt(100, 350), Pt(200, 300));
    expect(g.action?.type, 'draft');
    expect(g.action!.d!.b!.x, closeTo(200, .5));
    await d.up();
    await frames(t, 5);
    expect(g.parts, hasLength(2));
    expect(g.parts.last.a!.key, g.parts.first.c!.key, reason: 'encaixou no eixo');
    // roda e ímã em rascunho, um deles saindo da área verde; a caixa de seleção
    for (final (tool, from) in [('cw', Pt(300, 320)), ('magS', Pt(45, 300))]) {
      g.setTool(tool);
      final h = await _hold(t, from, Pt(from.x + 40, from.y));
      expect(g.action?.type, 'draft');
      await h.up();
      await frames(t, 3);
    }
    g.setTool('select');
    final before = await _shot(t);
    final band = await _hold(t, Pt(60, 290), Pt(330, 420));
    expect(g.action?.type, 'band');
    expect(await _shot(t), isNot(before), reason: 'o retângulo da seleção aparece');
    await band.up();
    await frames(t, 5);
    expect(g.sel, isNotEmpty);
    // com a barra selecionada, o contorno fica na tela; perto do eixo, o encaixe
    g.setTool('rod');
    final near = await _hold(t, Pt(250, 290), Pt(103, 352));
    expect(g.snapHint, isNotNull);
    await near.up();
    await frames(t, 5);
  });

  testWidgets('movimento único e rápido termina onde o dedo parou', (t) async {
    final g = await _open(t);
    g
      ..setTool('rod')
      ..snapOn = false;
    final d = await t.startGesture(_at(t, Pt(100, 300)));
    await t.pump(const Duration(milliseconds: 16));
    await d.moveTo(_at(t, Pt(220, 360)));
    await d.up();
    await frames(t, 3);
    expect(g.parts.single.b!.x, closeTo(220, .5));
    expect(g.parts.single.b!.y, closeTo(360, .5));
  });

  testWidgets('peças mal postas ficam em vermelho', (t) async {
    final g = await _open(t);
    final clean = await _shot(t);
    g.parts = [
      Part.rod('solid', Pt(80, 300), Pt(180, 300)),
      Part.rod('solid', Pt(130, 280), Pt(130, 380)),
      Part.rod('solid', Pt(500, 200), Pt(600, 200)),
      Part.wheel('free', Pt(700, 200), 30),
    ];
    g.refresh();
    await frames(t, 5);
    expect(g.outOfZone, hasLength(2));
    expect(g.clashMap, isNotEmpty);
    expect(await _shot(t), isNot(clean));
    // a barra em rascunho que vai cruzar outra também
    g.setTool('rod');
    final d = await _hold(t, Pt(220, 280), Pt(220, 260));
    final fine = await _shot(t);
    await d.moveTo(_at(t, Pt(100, 330)));
    await frames(t, 3);
    expect(g.action?.type, 'draft');
    expect(await _shot(t), isNot(fine));
    await d.up();
    await frames(t, 3);
    expect(g.parts, hasLength(4));
  });

  testWidgets('mover uma junta mostra a lupa no canto escolhido', (t) async {
    final g = await _open(t);
    g
      ..parts = [Part.rod('solid', Pt(80, 300), Pt(180, 300))]
      ..setTool('move');
    final shots = <List<int>>[];
    for (final pos in [LensPos.left, LensPos.right]) {
      g.setLensPos(pos);
      final d = await _hold(t, Pt(180, 300), Pt(200, 330));
      expect(g.action?.type, 'drag');
      shots.add(await _shot(t));
      await d.moveTo(_at(t, Pt(180, 300)));
      await d.up();
      await frames(t, 5);
    }
    expect(shots[0], isNot(shots[1]));
  });

  testWidgets('dois dedos aproximam; Ctrl + rolagem também', (t) async {
    final g = await _open(t);
    final a = await t.startGesture(_at(t, Pt(400, 300)), pointer: 11);
    final b = await t.startGesture(_at(t, Pt(500, 300)), pointer: 12);
    for (var i = 1; i <= 5; i++) {
      await a.moveTo(_at(t, Pt(400 - 20.0 * i, 300)));
      await b.moveTo(_at(t, Pt(500 + 20.0 * i, 300)));
      await t.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await frames(t, 5);
    expect(g.cam.z, greaterThan(1.5));
    g.zoomFit();
    final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(_at(t, Pt(500, 300)));
    await t.sendEventToBinding(mouse.scroll(const Offset(0, -50)));
    expect(g.cam.z, 1, reason: 'rolar sem Ctrl não aproxima');
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendEventToBinding(mouse.scroll(const Offset(0, -50)));
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await frames(t, 3);
    expect(g.cam.z, closeTo(1.65, .01));
  });

  testWidgets('toque interrompido pelo sistema é solto; arraste sem toque começa ali', (t) async {
    final g = await _open(t);
    g.setTool('rod');
    final d = await t.startGesture(_at(t, Pt(100, 300)));
    await t.pump(const Duration(milliseconds: 16));
    expect(g.action, isNotNull);
    await d.cancel();
    await frames(t, 10);
    expect(g.action, isNull);
    expect(g.parts, isEmpty);
    // o Flame entrega um arraste sem o toque de antes
    final game = _game(t);
    final input = game.camera.viewport.children.whereType<DragCallbacks>().single;
    final start = DragStartEvent(7, game, DragStartDetails(globalPosition: _at(t, Pt(100, 300))))..renderingTrace.add(Vector2(100, 300));
    input.onDragStart(start);
    expect(g.action?.type, 'draft');
    input.onDragEnd(DragEndEvent(7, DragEndDetails()));
    expect(g.action, isNull);
    await frames(t, 5);
  });

  testWidgets('tutorial marca onde pôr a roda e qual barra falta', (t) async {
    final g = await _open(t);
    g.startTutorial();
    while (g.tutSpot == null && g.tutOn) {
      g.tutNext();
    }
    await frames(t, 5);
    final spot = g.tutSpot!;
    await t.tapAt(_at(t, spot));
    await frames(t, 5);
    for (var i = 0; i < 20 && g.tutLine == null && g.tutOn; i++) {
      final s = g.tutSpot;
      s == null ? g.tutNext() : await t.tapAt(_at(t, s));
      await frames(t, 5);
    }
    expect(g.tutLine, isNotNull);
    g.endTutorial(skipped: true);
    await frames(t, 5);
  });

  testWidgets('trocar o tema redesenha; ao sair, os desenhos guardados são soltos', (t) async {
    final g = await _open(t);
    final light = await _shot(t);
    await t.pumpWidget(MaterialApp(themeMode: ThemeMode.dark, darkTheme: ThemeData.dark(), home: GamePage(g: g)));
    await frames(t);
    final game = _game(t);
    game.palette = Palette.dark;
    game.palette = Palette.dark; // igual: não faz nada
    await frames(t, 5);
    expect(await _shot(t), isNot(light));
    game.world.removeAll(game.world.children.toList());
    game.wake();
    await frames(t, 5);
    expect(game.world.children, isEmpty);
  });

  testWidgets('menos movimento no sistema: vitória com um círculo só', (t) async {
    final g = GameController(Store(null));
    Future<List<int>> draw() async => (await t.runAsync(() async {
          final rec = ui.PictureRecorder();
          final ink = Ink(g, Palette.light, mono: 'm', display: 'd').on(Canvas(rec));
          drawMarks(ink, [
            for (final k in FxKind.values) FxMark(k, Pt(100, 100), 1)..age = .1,
          ]);
          final img = await rec.endRecording().toImage(200, 200);
          return (await img.toByteData())!.buffer.asUint8List().toList();
        }))!;
    int painted(List<int> px) => [for (var i = 3; i < px.length; i += 4) px[i]].where((a) => a > 0).length;
    final full = painted(await draw());
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    expect(reduceMotion, isTrue);
    final calm = painted(await draw());
    expect(calm, greaterThan(0));
    expect(calm, lessThan(full));
    g.dispose();
  });

  group('logotipo', () {
    test('o pingo pula alto, depois baixo, e descansa; achata ao tocar', () {
      expect(pingoAt(0).$1, 0);
      expect(pingoAt(.17).$1, closeTo(LogoArt.jump, 1e-9));
      expect(pingoAt(.42).$1, closeTo(LogoArt.jump * .28, 1e-9));
      expect(pingoAt(.8), (0, 0));
      expect(pingoAt(.34).$2, 1);
      expect(pingoAt(.5).$2, .5);
    });

    testWidgets('com o quique, o desenho muda no meio do pulo', (t) async {
      final art = LogoArt.word();
      Future<List<int>> at(double v) async => (await t.runAsync(() async {
            final rec = ui.PictureRecorder();
            LogoPainter(art, Palette.light, bounce: AlwaysStoppedAnimation(v)).paint(Canvas(rec), const Size(400, 80));
            final img = await rec.endRecording().toImage(400, 80);
            return (await img.toByteData())!.buffer.asUint8List().toList();
          }))!;
      expect(await at(.17), isNot(await at(.8)));
      final p = LogoPainter(art, Palette.light);
      expect(p.shouldRepaint(LogoPainter(art, Palette.dark)), isTrue);
      expect(p.shouldRepaint(LogoPainter(art, Palette.light)), isFalse);
    });

    testWidgets('ícone: cantos redondos; o adaptável vai até a borda', (t) async {
      Future<int> corner(bool maskable) async => (await t.runAsync(() async {
            final rec = ui.PictureRecorder();
            paintAppIcon(Canvas(rec), 96, Palette.light, maskable: maskable);
            final img = await rec.endRecording().toImage(96, 96);
            return (await img.toByteData())!.getUint8(3);
          }))!;
      expect(await corner(false), 0);
      expect(await corner(true), 255);
    });
  });
}
