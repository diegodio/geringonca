// A tela da bancada: menu ⋮, comunidade dentro do jogo, vitória, replays,
// desafios, tutorial, seleção e o painel do editor.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show initializeForge2D;
import 'package:geringonca/core/challenge.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/net/telemetry.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/how_to_play.dart';
import 'package:geringonca/ui/options.dart';
import 'package:geringonca/ui/platform/link_stub.dart';
import 'package:geringonca/ui/remix_credit.dart';
import 'package:geringonca/ui/widgets.dart';
import 'package:geringonca/ui/win_panel.dart';

import 'ajuda.dart';

void main() {
  setUpAll(() async => initializeForge2D());

  Future<void> menu(WidgetTester t, String item) async {
    await t.tap(find.byIcon(Icons.more_vert));
    await frames(t);
    await tapOn(t, find.text(item).last);
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await frames(t);
  }

  /// Fase da comunidade igual à primeira do jogo, que o exemplo vence.
  void community(World w) {
    final data = kBuiltin.first.toJson()..['name'] = 'Rampa';
    w.levelsOf.putIfAbsent(biaId, () => {})['x1'] = (id: 'x1', data: data, verified: true);
    w.public.add('x1');
    w.g.playCommunity(w.byId('x1'));
  }

  /// Monta o exemplo e roda até vencer.
  Future<void> win(WidgetTester t, GameController g) async {
    g.parts = [for (final q in sampleFor(kBuiltin.first, kBuiltin.first.ball)!) q.copy()];
    g.ball0 = kBuiltin.first.ball.copy();
    g.togglePlay();
    expect(g.mode, Mode.run, reason: g.hint);
    for (var i = 0; i < 900 && !g.won; i++) {
      g.tick(1 / 60);
    }
    expect(g.won, isTrue);
    await frames(t);
  }

  group('menu ⋮', () {
    testWidgets('fase própria: publicar pede vitória e conta; depois tira de lá', (t) async {
      screen(t);
      final w = World(signedIn: false);
      final g = w.g;
      final id = g.progress.saveLevel(blankLevel()..name = 'Minha');
      g.selectLevel(id);
      await show(t, GamePage(g: g));
      expect(find.text('Minha fase'), findsOneWidget);
      await menu(t, 'Publicar na comunidade');
      expect(g.hint, 'Entre na sua conta para publicar.');
      expect(find.byType(AccountPanel), findsOneWidget);
      await back(t);
      await w.a.signIn('ana@x.com', 'segredo');
      await frames(t);
      await menu(t, 'Publicar na comunidade');
      expect(g.hint, startsWith('Vença a sua fase uma vez'));
      g.progress.markVerified(id);
      g.selectLevel(id);
      await frames(t);
      w.refuse['public'] = 'Fora do ar.';
      await menu(t, 'Publicar na comunidade');
      expect(g.hint, 'Fora do ar.');
      w.refuse.clear();
      await menu(t, 'Publicar na comunidade');
      expect(g.hint, startsWith('Fase publicada!'));
      expect(w.public, isNotEmpty);
      await menu(t, 'Tirar da comunidade');
      expect(g.hint, 'A fase saiu da comunidade.');
      expect(w.public, isEmpty);
      await menu(t, 'Editar esta fase');
      expect(g.mode, Mode.edit);
      await menu(t, 'Chão');
      expect(g.editLevel!.ground, isFalse);
      await close(t, w);
    });

    testWidgets('fase da comunidade: joinha, soluções e remix', (t) async {
      screen(t);
      final w = World();
      community(w);
      await w.a.community(); // a lista conta os joinhas
      await show(t, GamePage(g: w.g));
      expect(find.text('Comunidade'), findsOneWidget);
      await menu(t, 'Dar joinha');
      expect(w.likesOf['x1'], {anaId});
      expect(w.g.hint, 'Joinha dado!');
      w.refuse['like'] = 'Sem servidor.';
      await menu(t, 'Tirar o joinha');
      expect(w.g.hint, 'Sem servidor.');
      w.refuse.clear();
      await menu(t, 'Tirar o joinha');
      expect(w.g.hint, 'Joinha tirado.');
      await menu(t, 'Autor e soluções');
      expect(find.text('Soluções'), findsOneWidget);
      await tapOn(t, find.byTooltip('Dar joinha'));
      await back(t);
      expect(w.g.community!.likes, 1, reason: 'a página devolve a fase atualizada');
      await menu(t, 'Remixar esta fase');
      expect((w.g.mode, w.g.editLevel!.basedOnName), (Mode.edit, 'Rampa'));
      await close(t, w);
    });

    testWidgets('as outras opções: ranking, copiar, ajuda, sons, opções, tela cheia, tutorial e criar', (t) async {
      screen(t);
      final w = World();
      final g = w.g;
      await show(t, GamePage(g: g));
      fakeBrowser.fullscreen = false;
      await menu(t, 'Ranking da fase');
      expect(find.byType(BottomSheet), findsOneWidget);
      await back(t);
      await menu(t, 'Como jogar');
      expect(find.byType(HowToPlay), findsOneWidget);
      await back(t);
      final sound = g.soundOn;
      await menu(t, 'Sons');
      expect(g.soundOn, !sound);
      await menu(t, 'Tela cheia');
      expect(fakeBrowser.fullscreen, isTrue);
      await menu(t, 'Opções…');
      expect(find.byType(OptionsPanel), findsOneWidget);
      await tapOn(t, 'Tela cheia');
      expect(fakeBrowser.fullscreen, isFalse);
      await back(t);
      await menu(t, 'Tutorial');
      expect(g.tutOn, isTrue);
      g.endTutorial(skipped: true);
      await menu(t, 'Copiar para a Oficina');
      expect(g.mode, Mode.edit);
      await tapOn(t, 'Cancelar');
      if (find.text('Sair sem salvar').evaluate().isNotEmpty) await tapOn(t, 'Sair sem salvar');
      await menu(t, 'Criar fase nova');
      expect(g.mode, Mode.edit);
      await close(t, w);
    });

    testWidgets('desafio do dia: o ranking é o do dia', (t) async {
      screen(t);
      final w = World();
      w.g.playDaily();
      await show(t, GamePage(g: w.g));
      expect(find.text('Desafio do dia'), findsOneWidget);
      await menu(t, 'Ranking da fase');
      expect(find.textContaining('Desafio do dia: '), findsOneWidget);
      await close(t, w);
    });
  });

  testWidgets('voltar do celular: do teste ao editor, do editor pergunta, da bancada ao menu', (t) async {
    screen(t);
    final w = World();
    final g = w.g;
    await opener(t, (ctx) => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GamePage(g: g))));
    g.newLevel();
    g.testEdit();
    await frames(t);
    expect((g.testing, find.text('Fase de teste').evaluate().length), (true, 1));
    await back(t);
    expect((g.testing, g.mode), (false, Mode.edit));
    await back(t);
    expect(g.mode, Mode.build, reason: 'nada mudou: sai sem perguntar');
    g.togglePlay();
    await frames(t);
    await back(t);
    expect((g.mode, find.byType(GamePage).evaluate().length), (Mode.build, 0));
    await close(t, w);
  });

  testWidgets('barra da seleção: tudo, duplicar, girar e apagar', (t) async {
    screen(t);
    final w = World();
    final g = w.g..clear();
    g.parts.add(Part.wheel('free', Pt(100, 350), 20));
    await show(t, GamePage(g: g));
    g.setTool('select');
    g.selectAll();
    await frames(t);
    await tapOn(t, find.byTooltip('Selecionar tudo'));
    expect(g.sel, hasLength(1));
    await tapOn(t, find.byTooltip('Duplicar'));
    expect(g.parts, hasLength(2));
    await tapOn(t, find.byTooltip('Girar 15° anti-horário'));
    await tapOn(t, find.byTooltip('Girar 15° horário'));
    await tapOn(t, find.byTooltip('Apagar seleção'));
    expect(g.parts, hasLength(1));
    await close(t, w);
  });

  testWidgets('tutorial: o cartão guia, as peças pulsam e dá para pular', (t) async {
    screen(t);
    final w = World();
    final g = w.g;
    g.startTutorial();
    await show(t, GamePage(g: g));
    expect(find.textContaining('TUTORIAL · PASSO 1 DE'), findsOneWidget);
    await tapOn(t, find.widgetWithText(TB, kTutorial.first.next!.toUpperCase()));
    expect(g.tutStep, 1);
    final pulses = t.widgetList<Pulse>(find.byType(Pulse)).where((p) => p.on);
    expect(pulses, hasLength(1), reason: 'só a roda pedida pulsa');
    // tela deitada: o cartão é o mais enxuto
    t.view.physicalSize = const Size(844, 390);
    await frames(t);
    expect(find.text('TUTORIAL 2/${kTutorial.length}'), findsOneWidget);
    await tapOn(t, 'Pular tutorial');
    expect(g.tutOn, isFalse);
    expect(t.widgetList<Pulse>(find.byType(Pulse)).where((p) => p.on), isEmpty);
    await close(t, w);
  });

  group('vitória na tela', () {
    testWidgets('comunidade: joinha, selo, troca de solução e soluções', (t) async {
      screen(t);
      final w = World();
      final g = w.g;
      community(w);
      w.solutionsOf['x1'] = {anaId: w.solution(anaId, t: .01, n: 1, c: 5)};
      await show(t, GamePage(g: g));
      await win(t, g);
      expect(find.textContaining('Esta vitória não entrou na lista de soluções'), findsOneWidget);
      await tapOn(t, 'Usar como minha solução');
      expect(w.solutionsOf['x1']![anaId]!.t, g.winInfo!.t);
      expect(find.text('Usar como minha solução'), findsNothing);
      await tapOn(t, 'Dar joinha');
      expect(w.likesOf['x1'], {anaId});
      expect(find.text('Joinha dado'), findsOneWidget);
      w.refuse['seal'] = 'Agora não.';
      await tapOn(t, find.widgetWithText(FilterChip, 'Difícil'));
      expect(find.text('Agora não.'), findsOneWidget);
      w.refuse.clear();
      await tapOn(t, find.widgetWithText(FilterChip, 'Difícil'));
      expect(w.sealsOf['x1']![anaId], {'dificil'});
      await t.pump(const Duration(seconds: 5)); // o aviso sai de cima dos botões
      await frames(t);
      await tapOn(t, 'Ver soluções');
      expect(find.text('Soluções'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('fase do jogo: replay, desafio e imagem vão para o sistema ou são copiados', (t) async {
      screen(t);
      final w = World();
      final g = w.g;
      final copied = await show(t, GamePage(g: g));
      await win(t, g);
      await tapOn(t, 'Compartilhar replay');
      expect(copied.last, contains('#c='));
      expect(g.hint, startsWith('Link do replay copiado.'));
      await tapOn(t, 'Bata meu tempo');
      expect(copied.last, allOf(contains('#b='), contains('Bata meu tempo em "')));
      await t.tap(find.text('Imagem da vitória'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await frames(t);
      expect(g.hint, 'Imagem da vitória baixada. Poste onde quiser.');
      fakeBrowser.canShare = true;
      final n = copied.length;
      await tapOn(t, 'Compartilhar replay');
      await tapOn(t, 'Bata meu tempo');
      expect((copied.length, fakeBrowser.shared.length), (n, 2));
      await tapOn(t, 'Ranking');
      expect(find.byType(BottomSheet), findsOneWidget);
      await close(t, w);
    });

    testWidgets('fase própria vencida oferece publicar', (t) async {
      screen(t);
      final w = World();
      final g = w.g;
      g.selectLevel(g.progress.saveLevel(Level.fromJson(kBuiltin.first.toJson())
        ..id = null
        ..name = 'Ç!'));
      await show(t, GamePage(g: g));
      await win(t, g);
      await t.tap(find.text('Imagem da vitória'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await frames(t);
      await tapOn(t, 'Publicar na comunidade');
      expect(w.public, isNotEmpty);
      await close(t, w);
    });

    testWidgets('desafio batido sem conta convida a entrar', (t) async {
      screen(t);
      final w = World(signedIn: false);
      final g = w.g;
      g.acceptChallenge(const Challenge('l1', 60, 'Bia#bbbbbb'));
      await show(t, GamePage(g: g));
      expect(find.textContaining('Desafio de Bia#bbbbbb: chegue à meta em menos de'), findsOneWidget);
      await win(t, g);
      await tapOn(t, find.descendant(of: find.byType(WinPanel), matching: find.text('Entrar na conta')));
      expect(find.byType(AccountPanel), findsOneWidget);
      await close(t, w);
    });

    testWidgets('desafio com a conta: o tempo vai para o ranking', (t) async {
      screen(t);
      final w = World();
      w.g.acceptChallenge(const Challenge('l1', 60, 'Bia#bbbbbb'));
      await show(t, GamePage(g: w.g));
      await win(t, w.g);
      expect(find.textContaining('o seu tempo vai para o ranking e Bia#bbbbbb recebe um aviso'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('fase bloqueada aberta por desafio mostra "Desafio"', (t) async {
      screen(t);
      final w = World(signedIn: false);
      w.g.acceptChallenge(const Challenge('l20', 60, ''));
      await show(t, GamePage(g: w.g));
      expect(find.text('Desafio'), findsOneWidget);
      expect(find.textContaining('Desafio: chegue à meta em menos de'), findsOneWidget);
      await close(t, w);
    });
  });

  testWidgets('replay recebido: parado, ver de novo e sair; no fim, só o que vale para replay', (t) async {
    screen(t);
    final w = World();
    final g = w.g;
    final lv = kBuiltin.first;
    await show(t, GamePage(g: g));
    g.watchReplay(lv, sampleFor(lv, lv.ball)!, lv.ball);
    await frames(t);
    await tapOn(t, find.text('½×'));
    expect(g.speed, .5);
    await tapOn(t, find.byTooltip('Parar e voltar a construir'));
    expect(find.text('Replay recebido: só para assistir.'), findsOneWidget);
    g.togglePlay();
    expect(g.mode, Mode.run);
    g.togglePlay();
    await frames(t);
    await tapOn(t, 'VER DE NOVO');
    expect(g.mode, Mode.run);
    g.setSpeed(1);
    for (var i = 0; i < 900 && !g.won; i++) {
      g.tick(1 / 60);
    }
    await frames(t);
    expect(find.text('Replay concluído'), findsOneWidget);
    expect(find.text('Melhorar'), findsNothing);
    await tapOn(t, 'Sair do replay');
    expect(g.watching, isFalse);
    await close(t, w);
  });

  group('folhas', () {
    testWidgets('lista de fases com as próprias; metas de uma fase própria com regras', (t) async {
      screen(t, const Size(900, 9000));
      final w = World();
      final g = w.g;
      final id = g.progress.saveLevel(blankLevel()
        ..name = 'Minha'
        ..looseBall = true
        ..budget = 80
        ..targets.t = 5);
      await show(t, GamePage(g: g));
      await tapOn(t, Icons.expand_more);
      await tapOn(t, find.widgetWithText(ListTile, 'Minha'));
      expect(g.level.id, id);
      await tapOn(t, find.byTooltip('Metas e desafios'));
      expect(find.textContaining('Ainda não verificada'), findsOneWidget);
      expect(find.textContaining('Bola solta: nenhuma peça'), findsOneWidget);
      expect(find.text(r'Orçamento: a engenhoca pode custar no máximo $80.'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('compartilhar: pelo sistema fecha a folha; o replay é o da melhor solução', (t) async {
      screen(t);
      final w = World();
      final g = w.g;
      final copied = await show(t, GamePage(g: g));
      await win(t, g);
      g.stop();
      await frames(t);
      await menu(t, 'Compartilhar ou abrir link');
      await tapOn(t, 'COMPARTILHAR LINK');
      expect(copied.last, contains('#c='));
      fakeBrowser.canShare = true;
      await menu(t, 'Compartilhar ou abrir link');
      await tapOn(t, 'COMPARTILHAR LINK');
      expect(fakeBrowser.shared, hasLength(1));
      expect(find.byType(BottomSheet), findsNothing);
      await menu(t, 'Compartilhar ou abrir link');
      await tapOn(t, 'Compartilhar replay');
      expect(fakeBrowser.shared, hasLength(2));
      await close(t, w);
    });
  });

  testWidgets('editor: bordas, regras, metas, crédito do remix e salvar como cópia', (t) async {
    screen(t);
    final w = World();
    final g = w.g;
    final id = g.progress.saveLevel(blankLevel()
      ..name = 'Minha'
      ..basedOnCode = 'abc123'
      ..basedOnName = 'Rampa');
    g
      ..selectLevel(id)
      ..editCurrent();
    await show(t, GamePage(g: g));
    final top = g.sideClosed('top');
    await tapOn(t, 'Em cima');
    expect(g.sideClosed('top'), !top);
    await tapOn(t, 'Tudo aberto');
    expect([for (final s in ['top', 'bottom', 'left', 'right']) g.sideClosed(s)], everyElement(isFalse));
    // elevador vertical no chão: o painel avisa do poço
    g
      ..setSides(const {'bottom': true})
      ..setETool('lift')
      ..pointerDown(1, Pt(500, 480))
      ..pointerMove(1, Pt(500, 200))
      ..pointerUp(1);
    await frames(t);
    g
      ..setETool('eselect')
      ..pointerDown(1, Pt(500, 300))
      ..pointerUp(1);
    final lift = g.selected! as Lift;
    (lift.a.y > lift.b.y ? lift.a : lift.b).y = 500 + kLiftT / 2; // encostado no chão
    g.refresh();
    await frames(t);
    expect(find.textContaining('abre um poço embaixo'), findsOneWidget);
    await tapOn(t, 'Regras');
    expect(g.editAllows('rod'), isTrue);
    await tapOn(t, find.widgetWithText(FilterChip, 'Barra'));
    expect(g.editAllows('rod'), isFalse);
    await tapOn(t, find.widgetWithText(FilterChip, 'Bola solta'));
    expect(g.editLevel!.looseBall, isTrue);
    await t.enterText(find.byType(TextField), '120');
    expect(g.editLevel!.budget, 120);
    await tapOn(t, 'Fase');
    expect(find.byType(RemixCredit), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Nome da fase'), 'Outra');
    await t.enterText(find.byType(TextField).at(2), '3,5');
    expect(g.editLevel!.targets.t, 3.5);
    await tapOn(t, 'Salvar como cópia');
    expect(g.mode, Mode.edit, reason: 'só salva fase vencida');
    g.editLevel!.verified = true;
    g.refresh();
    await frames(t);
    await tapOn(t, 'Salvar como cópia');
    expect(g.progress.custom.map((l) => l.name), ['Minha', 'Cópia de Outra']);
    await close(t, w);
  });

  testWidgets('opções: estatísticas anônimas ligam e desligam', (t) async {
    screen(t);
    final w = World();
    w.g.telemetry = Telemetry(w, w.g.store, version: '1', platform: 'teste');
    await show(t, Scaffold(body: SingleChildScrollView(child: OptionsPanel(g: w.g, c: Palette.light))));
    await tapOn(t, 'Estatísticas anônimas');
    expect(w.g.telemetry!.enabled, isFalse);
    await close(t, w);
  });

  testWidgets('botão com preço e pulso com animações desligadas', (t) async {
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Column(children: [
          TB(c: Palette.light, label: 'Barra', cost: r'$10', onTap: () {}),
          Pulse(c: Palette.light, on: true, round: true, child: const SizedBox(width: 20, height: 20)),
        ]),
      ),
    ));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text(r'$10'), findsOneWidget);
    final box = t.widget<DecoratedBox>(find.descendant(of: find.byType(Pulse), matching: find.byType(DecoratedBox)));
    expect(((box.decoration as BoxDecoration).border as Border).top.width, 3, reason: 'sem animação, o contorno fica parado');
  });
}
