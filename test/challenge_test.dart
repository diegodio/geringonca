// "Bata meu tempo" e imagem da vitória (0.41.00).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/challenge.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/win_image.dart';
import 'package:geringonca/ui/win_panel.dart';

/// Vence a fase aberta com a solução de exemplo dela.
void winWithSample(GameController g) {
  g.parts = sampleFor(g.level, g.ball0)!;
  g.togglePlay();
  for (var i = 0; i < 900 && !g.won; i++) {
    g.tick(1 / 60);
  }
  expect(g.won, isTrue);
}

void main() {
  setUpAll(() async => initializeForge2D());

  group('link do desafio', () {
    test('vai e volta com a fase, o tempo e quem desafiou', () {
      final ch = decodeChallenge(encodeChallenge(const Challenge('l40', 3.2149, 'Zé Ação#ab12cd')))!;
      expect(ch.level, 'l40');
      expect(ch.t, closeTo(3.215, 1e-9));
      expect(ch.by, 'Zé Ação#ab12cd');
      expect(ch.community, isFalse);
      final f = decodeChallenge(encodeChallenge(const Challenge('f:hy8fr5', 7.5, '')))!;
      expect(f.community, isTrue);
      expect(f.code, 'hy8fr5');
      expect(f.by, '');
    });

    test('recusa link quebrado, fase que não existe e tempo fora do limite', () {
      expect(decodeChallenge('???'), isNull);
      expect(decodeChallenge(''), isNull);
      expect(decodeChallenge(encodeChallenge(const Challenge('l9999', 3, ''))), isNull);
      expect(decodeChallenge(encodeChallenge(const Challenge('f:X!', 3, ''))), isNull);
      expect(decodeChallenge(encodeChallenge(const Challenge('l2', 0, ''))), isNull);
      expect(decodeChallenge(encodeChallenge(const Challenge('l2', 900, ''))), isNull);
    });
  });

  group('aceitar o desafio', () {
    test('fase bloqueada abre como visita, sem liberar a fase, e o resultado vale para o ranking dela', () {
      final g = GameController(Store(null));
      final id = kBuiltin[40].id!;
      expect(g.progress.isUnlocked(id), isFalse);
      g.acceptChallenge(Challenge(id, 4.5, 'Ana#aaaaaa'));
      expect(g.level.id, 'b$id');
      expect(g.level.name, kBuiltin[40].name);
      expect(g.rankingKey, id);
      expect(g.activeChallenge, isNotNull);
      expect(g.challengeText(g.activeChallenge!), contains('Ana#aaaaaa'));
      expect(g.progress.isUnlocked(id), isFalse);
      // outra fase: o desafio não vale mais
      g.selectLevel('l1');
      expect(g.activeChallenge, isNull);
    });

    test('fase já liberada abre a fase de verdade', () {
      final g = GameController(Store(null));
      g.acceptChallenge(const Challenge('l1', 9, ''));
      expect(g.level.id, 'l1');
      expect(g.activeChallenge?.t, 9);
    });

    test('depois de vencer, o desafio da pessoa leva o melhor tempo dela na fase', () {
      final g = GameController(Store(null))..selectLevel('l1');
      winWithSample(g);
      final t = g.winInfo!.t;
      expect(g.myChallenge(t)!.level, 'l1');
      expect(g.myChallenge(t)!.t, t);
      expect(g.myChallenge(t + 5)!.t, t); // o recorde vale mais que uma vitória pior
      expect(g.myChallenge(t)!.by, ''); // sem conta
    });
  });

  group('tela de vitória', () {
    Future<void> pumpWin(WidgetTester t, GameController g) => t.pumpWidget(MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: WinPanel(g: g, c: Palette.light, onMenu: () {}, onChallenge: () {}, onWinImage: () {}))),
        ));

    testWidgets('mostra que bateu o tempo de quem desafiou', (t) async {
      final g = GameController(Store(null));
      g.acceptChallenge(const Challenge('l1', 60, 'Ana#aaaaaa'));
      winWithSample(g);
      await pumpWin(t, g);
      expect(find.textContaining('Você bateu o tempo de Ana#aaaaaa'), findsOneWidget);
      expect(find.text('Bata meu tempo'), findsOneWidget);
      expect(find.text('Imagem da vitória'), findsOneWidget);
    });

    testWidgets('mostra quanto faltou', (t) async {
      final g = GameController(Store(null));
      g.acceptChallenge(const Challenge('l1', .01, 'Ana#aaaaaa'));
      winWithSample(g);
      await pumpWin(t, g);
      expect(find.textContaining('para bater o tempo de Ana#aaaaaa'), findsOneWidget);
    });

    testWidgets('a imagem da vitória sai em PNG no tamanho certo', (t) async {
      final g = GameController(Store(null))..selectLevel('l1');
      winWithSample(g);
      final png = (await t.runAsync(() => winImagePng(g, Palette.light, g.winInfo!, by: 'Ana#aaaaaa')))!;
      expect(png.sublist(0, 4), [0x89, 0x50, 0x4e, 0x47]);
      // largura e altura no cabeçalho IHDR
      int be(int o) => (png[o] << 24) | (png[o + 1] << 16) | (png[o + 2] << 8) | png[o + 3];
      expect(be(16), kWinImageW.toInt());
      expect(be(20), kWinImageH.toInt());
    });
  });
}
