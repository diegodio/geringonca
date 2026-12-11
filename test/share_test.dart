import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/share.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';

import 'levels_test.dart' as lt;

void main() {
  test('código OG1 vai e volta', () {
    final lv = kBuiltin[0];
    final parts = sampleFor(lv, lv.ball)!;
    final o = decodeShare(encodeShare(lv, parts, lv.ball));
    expect(o['ref'], 'l1');
    expect(normalizeParts(o['parts'], lv).length, parts.length);
  });

  test('lê código gerado pela versão HTML (btoa de UTF-8)', () {
    // mesmo formato do encodeShare do HTML: 'OG1:' + btoa(unescape(encodeURIComponent(json)))
    final json = jsonEncode({
      'v': 1,
      'ref': null,
      'level': {'name': 'Fase com acentuação', 'zone': {'x': 40, 'y': 270, 'w': 310, 'h': 220}, 'goal': {'x': 790, 'y': 360, 'w': 180, 'h': 140}, 'ball': {'x': 170, 'y': 440}},
      'parts': [
        {'t': 'rod', 'k': 'solid', 'a': {'x': 100, 'y': 400}, 'b': {'x': 200, 'y': 400}},
        {'t': 'wheel', 'k': 'cw', 'c': {'x': 100, 'y': 400}, 'r': 28},
        {'t': 'mag', 'k': 'S', 'c': {'x': 9999, 'y': 0}},
      ],
      'ball': {'x': 170, 'y': 440},
    });
    final o = decodeShare('OG1:${base64Encode(utf8.encode(json))}');
    expect(o['level']['name'], 'Fase com acentuação');
    expect(normalizeParts(o['parts'], kBuiltin[0]).length, 2); // o ímã longe da área é descartado
  });

  test('link: código curto, próprio para endereço, e vai e volta', () {
    final lv = kBuiltin[0];
    final parts = sampleFor(lv, lv.ball)!;
    final code = linkCode(lv, parts, lv.ball);
    expect(code, matches(RegExp(r'^[A-Za-z0-9_-]+$'))); // sem + / = nem espaços
    expect(code.length, lessThan(encodeShare(lv, parts, lv.ball).length)); // fase pronta vai só pela referência
    final o = decodeShare(code);
    expect(o['ref'], 'l1');
    expect(o.containsKey('level'), isFalse);
    expect(normalizeParts(o['parts'], lv).length, parts.length);
  });

  test('abrir um link completo leva à fase com a engenhoca', () {
    final from = GameController(Store(null));
    final link = from.linkFor('https://exemplo.com/geringonca/');
    expect(link, startsWith('https://exemplo.com/geringonca/#c='));
    final to = GameController(Store(null))..parts = [];
    expect(to.importCode(link), isTrue);
    expect(to.level.id, 'l1');
    expect(to.parts.length, from.parts.length);
    // fase bloqueada não abre, mas a engenhoca fica guardada
    final locked = kBuiltin[5];
    final blocked = GameController(Store(null));
    expect(blocked.importCode(encodeShare(locked, [], locked.ball)), isFalse);
    expect(blocked.importCode('lixo'), isFalse);
  });

  test('link com % quebrado no endereço avisa em vez de derrubar o jogo', () {
    final g = GameController(Store(null));
    expect(g.importCode('https://x.github.io/geringonca/#c=%E0%A4%A'), isFalse);
    expect(g.hint, contains('inválido'));
  });

  test('código sem fase (ou de uma fase pronta que não existe mais) não cria fase vazia', () {
    for (final c in ['{}', '{"level":5}', jsonEncode({'v': 1, 'ref': 'l999', 'parts': [], 'ball': null})]) {
      final g = GameController(Store(null));
      expect(g.importCode(c), isFalse, reason: c);
      expect(g.progress.custom, isEmpty, reason: c);
      expect(g.hint, contains('inválido'), reason: c);
    }
  });

  group('replay por link', () {
    setUpAll(() async => initializeForge2D());

    test('assistir a um replay de fase bloqueada não mexe no progresso nem na bancada', () {
      // quem manda: venceu a fase 6 (bloqueada para quem recebe)
      final lv = kBuiltin[5];
      final (ps, b0) = lt.solutionsWithBall()[lv.id!]!;
      final ball = b0 ?? lv.ball;
      final link = 'https://x/#c=${linkCode(lv, ps, ball, replay: true)}';
      // quem recebe: está na fase 1 com uma engenhoca montada
      final g = GameController(Store(null));
      final mine = g.parts.map((q) => q.toJson()).toList();
      expect(g.progress.isUnlocked(lv.id!), isFalse);
      expect(g.importCode(link), isTrue);
      expect(g.watching, isTrue);
      // abre parado, com a engenhoca montada; só anda ao soltar
      expect(g.mode, Mode.build);
      expect(g.watchStarted, isFalse);
      expect(g.level.id, lv.id);
      g.retry();
      expect(g.mode, Mode.run);
      expect(g.watchStarted, isTrue);
      for (var i = 0; i < 15 * 60 && !g.won; i++) {
        g.tick(1 / 60);
      }
      expect(g.won, isTrue, reason: 'a solução de referência vence no replay');
      expect(g.progress.isDone(lv.id!), isFalse, reason: 'assistir não conclui a fase');
      expect(g.progress.triesOf(lv.id!), 0);
      expect(g.progress.custom, isEmpty);
      // parado, a bancada não constrói nada
      g.stop();
      final n = g.parts.length;
      g.pointerDown(1, Pt(500, 300));
      g.pointerUp(1);
      expect(g.parts.length, n);
      g.endWatch();
      expect(g.watching, isFalse);
      expect(g.level.id, 'l1');
      expect(g.parts.map((q) => q.toJson()).toList(), mine, reason: 'a engenhoca de quem recebeu continua lá');
    });

    test('replay de fase própria não vai para "Minhas fases"', () {
      final from = GameController(Store(null));
      final id = from.progress.saveLevel(blankLevel()..name = 'Minha');
      from.chooseLevel(id);
      final link = from.replayLinkFor('https://x/', [Part.wheel('cw', from.level.ball.copy(), 60)], from.level.ball);
      final g = GameController(Store(null));
      expect(g.importCode(link), isTrue);
      expect(g.watching, isTrue);
      expect(g.level.name, 'Minha');
      expect(g.progress.custom, isEmpty);
      g.endWatch();
      expect(g.level.id, 'l1');
    });
  });
}
