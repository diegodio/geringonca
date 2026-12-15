import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show initializeForge2D;
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';

/// Um toque com arraste na bancada (sem zoom, coordenadas da tela = da bancada).
void _drag(GameController g, Pt from, Pt to) {
  g.pointerDown(1, from);
  g.pointerMove(1, Pt((from.x + to.x) / 2, (from.y + to.y) / 2));
  g.pointerMove(1, to);
  g.pointerUp(1);
}

void _tap(GameController g, Pt p) {
  g.pointerDown(1, p);
  g.pointerUp(1);
}

GameController _editor() => GameController(Store(null))..newLevel();

void main() {
  setUpAll(() async => initializeForge2D()); // no navegador o Box2D precisa ser carregado antes

  group('ajustar o cenário', () {
    test('arrastar um bloco o move de 20 em 20, e desfazer volta', () {
      final g = _editor()..setETool('block');
      _drag(g, Pt(500, 300), Pt(600, 380));
      final b = g.editLevel!.blocks.single;
      expect([b.x, b.y, b.w, b.h], [500, 300, 100, 80]);
      g.setETool('eselect');
      _drag(g, Pt(550, 340), Pt(593, 318)); // 43, -22 → 40, -20 na grade
      expect([b.x, b.y], [540, 280]);
      g.editUndo();
      final back = g.editLevel!.blocks.single;
      expect([back.x, back.y], [500, 300]);
    });

    test('só tocar seleciona sem criar passo de desfazer', () {
      final g = _editor()..setETool('block');
      _drag(g, Pt(500, 300), Pt(600, 380));
      g.setETool('eselect');
      _tap(g, Pt(550, 340));
      expect(g.esel, (kind: 'block', i: 0));
      g.editUndo(); // desfaz o desenho, não o toque
      expect(g.editLevel!.blocks, isEmpty);
    });

    test('a alça do canto redimensiona, com o canto oposto parado', () {
      final g = _editor()..setETool('block');
      _drag(g, Pt(500, 300), Pt(600, 380));
      g.setETool('eselect');
      _tap(g, Pt(550, 340));
      _drag(g, Pt(600, 380), Pt(700, 420)); // canto de baixo à direita
      final b = g.editLevel!.blocks.single;
      expect([b.x, b.y, b.w, b.h], [500, 300, 200, 120]);
      _drag(g, Pt(500, 300), Pt(800, 500)); // canto de cima passa do oposto: o bloco vira
      expect([b.x, b.y, b.w, b.h], [700, 420, 100, 80]);
    });

    test('as pontas de uma plataforma mudam pelas alças', () {
      final g = _editor()..setETool('plat');
      _drag(g, Pt(400, 400), Pt(600, 400));
      g.setETool('eselect');
      _tap(g, Pt(500, 400));
      _drag(g, Pt(600, 400), Pt(640, 360));
      final s = g.editLevel!.plats.single;
      expect([s.b.x, s.b.y], [640, 360]);
      g.eAdjust('level');
      expect(s.b.y, s.a.y);
    });

    test('propriedades do elevador, duplicar e apagar', () {
      final g = _editor()..setETool('lift');
      _drag(g, Pt(500, 492), Pt(500, 300));
      g.setETool('eselect');
      _tap(g, Pt(500, 400));
      expect(g.esel?.kind, 'lift');
      g
        ..eAdjust('width', 20)
        ..eAdjust('speed', 30)
        ..eAdjust('delay', .5);
      final l = g.editLevel!.lifts.single;
      expect([l.w, l.speed, l.delay], [180, kLiftSpeed + 30, .5]);
      // a velocidade vai e volta no JSON e muda o período
      final again = Level.fromJson(jsonDecode(jsonEncode(g.editLevel!.toJson()))).lifts.single;
      expect(again.speed, kLiftSpeed + 30);
      expect(again.period, lessThan(Lift(l.a, l.b, 160).period));
      g.eDuplicate();
      expect(g.editLevel!.lifts.length, 2);
      expect(g.esel, (kind: 'lift', i: 1));
      g.eDelete();
      expect(g.editLevel!.lifts.length, 1);
    });

    test('ímã troca de polo; área verde, meta e bola não se apagam', () {
      final g = _editor()..setETool('magN');
      _tap(g, Pt(600, 200));
      g.setETool('eselect');
      _tap(g, Pt(600, 200));
      g.eAdjust('pole');
      expect(g.editLevel!.magnets.single.pole, 'S');
      _tap(g, Pt(880, 420)); // meta
      expect(g.esel?.kind, 'goal');
      g.eDelete();
      expect(g.editLevel!.goal, isNotNull);
    });

    test('espelhar duas vezes volta ao original', () {
      final g = _editor();
      g.editLevel!.plats.add(Seg(Pt(400, 500), Pt(600, 420)));
      final before = jsonEncode(g.editLevel!.toJson());
      g.mirrorLevel();
      expect(jsonEncode(g.editLevel!.toJson()), isNot(before));
      expect(g.editLevel!.goal.x, lessThan(500)); // a meta foi para a esquerda
      g.mirrorLevel();
      final a = g.editLevel!.toJson(), b = jsonDecode(before) as Map;
      expect(jsonEncode(a['blocks']), jsonEncode(b['blocks']));
      expect(jsonEncode(a['goal']), jsonEncode(b['goal']));
    });

    test('morro: desenhar, selecionar pela curva, duplicar e espelhar', () {
      final g = _editor()..setETool('hill');
      _drag(g, Pt(400, 300), Pt(700, 500));
      final h = g.editLevel!.hills.single;
      expect([h.x, h.y, h.w, h.h], [400, 300, 300, 200]);
      g.setETool('eselect');
      _tap(g, Pt(550, 320)); // perto do topo
      expect(g.esel, (kind: 'hill', i: 0));
      _tap(g, Pt(420, 320)); // acima da encosta, fora do morro: não seleciona
      expect(g.esel?.kind, isNot('hill'));
      _tap(g, Pt(550, 450));
      g.eDuplicate();
      expect(g.editLevel!.hills.length, 2);
      g.mirrorLevel();
      expect(g.editLevel!.hills.first.x, 1000 - 400 - 300);
    });

    test('caixas soltas: até 50 por fase; a 51ª é recusada com aviso, e testar mantém todas', () {
      final g = _editor()..setETool('crate');
      for (var i = 0; i < 51; i++) {
        final x = 40.0 + (i % 17) * 50, y = 40.0 + (i ~/ 17) * 50;
        _drag(g, Pt(x, y), Pt(x + 40, y + 40));
      }
      expect(g.editLevel!.crates, hasLength(kSceneryMax['crate']));
      expect(kSceneryMax['crate'], 50);
      expect(g.hint, contains('no máximo 50'));
      // duplicar também respeita o limite
      g.setETool('eselect');
      _tap(g, Pt(60, 60));
      g.eDuplicate();
      expect(g.editLevel!.crates, hasLength(50));
      // ler a fase de novo (como ao testar e salvar) não corta nenhuma caixa
      expect(Level.fromJson(g.editLevel!.toJson()).crates, hasLength(50));
    });

    test('grade desligada encaixa de 5 em 5', () {
      final g = _editor()..toggleGrid();
      expect(g.gridStep, 5);
      g.setETool('block');
      _drag(g, Pt(503, 302), Pt(587, 377));
      final b = g.editLevel!.blocks.single;
      expect([b.x, b.y, b.w, b.h], [505, 300, 80, 75]);
    });

    test('fase nova começa em branco, com chão, e o chão liga e desliga', () {
      final g = _editor();
      final lv = g.editLevel!;
      expect(lv.id, isNull);
      expect(lv.ground, isTrue);
      expect([...lv.blocks, ...lv.hills, ...lv.crates, ...lv.doors], isEmpty);
      expect([...lv.plats, ...lv.seesaws, ...lv.lifts, ...lv.magnets, ...lv.buttons], isEmpty);
      expect(lv.zone.contains(lv.ball), isTrue);
      g.toggleGround();
      expect(g.editLevel!.ground, isFalse);
      g.toggleGround();
      expect(g.editLevel!.ground, isTrue);
    });

    test('só salva fase com solução: vencida no teste do jeito que está', () {
      final g = _editor();
      g.saveEdit();
      expect(g.mode, Mode.edit, reason: 'sem vencer no teste, não salva');
      expect(g.progress.custom, isEmpty);
      expect(g.hint, contains('Testar'));
    });
  });

  test('a bola pode ficar fora da área de construção: no jogo, fica fixa', () {
    final g = _editor();
    final lv = g.editLevel!, goal = lv.goal;
    // bem em cima da meta, fora da área verde: cai sozinha
    lv.ball = Pt(goal.x + goal.w / 2, goal.y - 60);
    expect(lv.zone.contains(lv.ball), isFalse);
    g.testEdit();
    expect(g.testing, isTrue, reason: 'testa mesmo com a bola fora da área');
    expect(g.ball0.x, lv.ball.x);
    g.selectAll();
    expect(g.selBall, isFalse, reason: 'quem joga não arrasta a bola de fora da área');
    g.togglePlay();
    for (var i = 0; i < 6 * 60 && !g.won; i++) {
      g.tick(1 / 60);
    }
    expect(g.won, isTrue);
    g.backToEditor();
    g.saveEdit();
    expect(g.mode, isNot(Mode.edit));
    final saved = g.progress.custom.single;
    expect(saved.zone.contains(saved.ball), isFalse);
    expect(g.ball0.x, saved.ball.x, reason: 'a bancada abre com a bola onde o autor pôs');
  });

  group('testar sem sair do editor', () {
    test('testar, vencer, verificar, sugerir metas e salvar', () {
      final g = _editor();
      final before = g.level;
      g.testEdit();
      expect(g.testing, isTrue);
      expect(g.mode, Mode.build);
      expect(g.level.id, '__teste');
      g.parts = sampleFor(g.level, g.ball0)!;
      g.togglePlay();
      for (var i = 0; i < 6 * 60 && !g.won; i++) {
        g.tick(1 / 60);
      }
      expect(g.won, isTrue);
      expect(g.editLevel!.verified, isTrue);
      expect(g.progress.triesOf('__teste'), 0); // teste não conta como tentativa
      g.backToEditor();
      expect(g.mode, Mode.edit);
      expect(identical(g.level, before), isTrue);
      expect(g.editLevel!.verified, isTrue);
      g.suggestTargets();
      final tg = g.editLevel!.targets, best = g.bestForTargets!;
      expect(tg.n, best.n);
      expect(tg.c, best.c);
      expect(tg.t, greaterThanOrEqualTo(best.t * 1.1 - 1e-9));
      // salvar leva a engenhoca do teste e a marca de verificada
      g.saveEdit();
      expect(g.level.verified, isTrue);
      expect(g.parts, isNotEmpty);
      expect(g.progress.custom.single.verified, isTrue);
    });

    test('mudar o cenário desfaz a verificação', () {
      final g = _editor()..editLevel!.verified = true;
      g.testBest = (t: 3, n: 6, c: 85);
      g.setETool('block');
      _drag(g, Pt(500, 300), Pt(600, 380));
      expect(g.editLevel!.verified, isFalse);
      expect(g.bestForTargets, isNull);
      // desfazer volta a verificação junto com o cenário
      g.editUndo();
      expect(g.editLevel!.verified, isTrue);
    });

    test('voltar do teste no meio da simulação para e guarda a engenhoca', () {
      final g = _editor()..testEdit();
      g.parts = sampleFor(g.level, g.ball0)!;
      g.togglePlay();
      g.tick(.2);
      g.backToEditor();
      expect(g.mode, Mode.edit);
      expect(g.sim, isNull);
      g.testEdit();
      expect(g.parts.length, sampleFor(g.level, g.ball0)!.length);
    });

    test('a marca de verificada vai no código mas não muda a assinatura', () {
      final lv = blankLevel()..verified = true;
      expect(lv.toJson()['verified'], isTrue);
      expect(Level.fromJson(lv.toJson()).verified, isTrue);
      expect(lv.signature, (blankLevel()..verified = false).signature);
    });

    test('vencer uma fase própria salva a verifica', () {
      final g = GameController(Store(null));
      final id = g.progress.saveLevel(blankLevel());
      g.selectLevel(id);
      g.parts = sampleFor(g.level, g.ball0)!;
      g.togglePlay();
      for (var i = 0; i < 6 * 60 && !g.won; i++) {
        g.tick(1 / 60);
      }
      expect(g.won, isTrue);
      expect(g.progress.find(id)!.verified, isTrue);
    });
  });

  test('editor: desfazer e refazer', () {
    final g = GameController(Store(null))..newLevel();
    g.setETool('block');
    _drag(g, Pt(500, 300), Pt(600, 380));
    expect(g.editLevel!.blocks, hasLength(1));
    g.editUndo();
    expect(g.editLevel!.blocks, isEmpty);
    expect(g.canEditRedo, isTrue);
    g.editRedo();
    expect(g.editLevel!.blocks, hasLength(1));
    expect(g.canEditRedo, isFalse);
  });

  test('fase pronta não se edita; fase própria, sim', () {
    final g = GameController(Store(null));
    g.chooseLevel(kBuiltin.first.id!);
    g.editCurrent();
    expect(g.mode, isNot(Mode.edit), reason: 'editar a fase pronta daria a impressão de mudá-la para passar');
    // em vez de editar, copia: abre uma cópia no editor, e a original continua igual
    final before = jsonEncode(kBuiltin.first.toJson());
    g.copyCurrent();
    expect(g.mode, Mode.edit);
    expect(g.editLevel!.id, isNull);
    expect(g.editLevel!.name, 'Cópia de ${kBuiltin.first.name}');
    expect(jsonEncode(kBuiltin.first.toJson()), before);
    g.cancelEdit();
    final id = g.progress.saveLevel(blankLevel()..name = 'Minha');
    g.chooseLevel(id);
    g.editCurrent();
    expect(g.mode, Mode.edit);
  });
}
