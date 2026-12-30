// Menu, lista de fases e Oficina: cada botão leva ao lugar certo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show initializeForge2D;
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/how_to_play.dart';
import 'package:geringonca/ui/level_thumb.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:geringonca/ui/metrics_page.dart';

import 'ajuda.dart';

void main() {
  setUpAll(() async => initializeForge2D());

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await frames(t);
  }

  testWidgets('início com a conta que administra: cada cartão e ícone abre a sua tela', (t) async {
    screen(t);
    final w = World(admin: true);
    final g = w.g;
    await show(t, MenuPage(g: g));
    await tapOn(t, find.byTooltip('Avisos'));
    expect(find.text('Nenhum aviso por enquanto.'), findsOneWidget);
    await back(t);
    await tapOn(t, find.byTooltip('Sua conta'));
    expect(find.byType(AccountPanel), findsOneWidget);
    await back(t);
    await tapOn(t, find.byTooltip('Métricas'));
    expect(find.byType(MetricsPage), findsOneWidget);
    await back(t);
    await tapOn(t, find.byTooltip('Opções'));
    expect(find.text('Volume'), findsOneWidget);
    await back(t);
    await tapOn(t, 'Comunidade');
    expect(find.byType(CommunityPage), findsOneWidget);
    await back(t);
    await tapOn(t, 'Como jogar');
    expect(find.byType(HowToPlay), findsOneWidget);
    await tapOn(t, 'Fechar');
    expect(find.byType(HowToPlay), findsNothing);
    await tapOn(t, find.textContaining(RegExp(r'^v\d+\.')).first);
    expect(find.byType(Dialog), findsOneWidget);
    await back(t);
    await tapOn(t, 'Fases');
    expect(find.byType(LevelsPage), findsOneWidget);
    await back(t);
    await tapOn(t, 'Criar fase');
    expect((g.mode, g.editFromMenu), (Mode.edit, true));
    await back(t);
    await tapOn(t, 'Oficina');
    expect(find.byType(OficinaPage), findsOneWidget);
    await t.tap(find.byTooltip('Voltar'));
    await frames(t);
    expect(find.byType(OficinaPage), findsNothing);
    await tapOn(t, 'Tutorial');
    expect((find.byType(GamePage).evaluate().length, g.tutOn), (1, true));
    await back(t);
    g.endTutorial(skipped: true);
    await tapOn(t, 'Ranking do dia');
    expect(find.textContaining('Desafio do dia: '), findsOneWidget);
    await back(t);
    await tapOn(t, 'JOGAR');
    expect(g.isDaily, isTrue);
    await back(t);
    await tapOn(t, find.text('DESAFIO DO DIA · ${g.today.substring(8, 10)}/${g.today.substring(5, 7)}'));
    expect(find.byType(GamePage), findsOneWidget);
    await close(t, w);
  });

  testWidgets('primeira visita: Começar abre o tutorial; depois, Continuar abre a fase', (t) async {
    screen(t);
    final w = World(signedIn: false);
    await show(t, MenuPage(g: w.g));
    await tapOn(t, '▶ COMEÇAR');
    expect(w.g.tutOn, isTrue);
    await back(t);
    w.g
      ..endTutorial(skipped: true)
      ..chooseLevel('l1');
    w.g.progress.recordWin(kBuiltin.first, 2, [], Pt(100, 300));
    w.g.refresh();
    await frames(t);
    await tapOn(t, find.textContaining('CONTINUAR'));
    expect((find.byType(GamePage).evaluate().length, w.g.tutOn), (1, false));
    await back(t);
    await tapOn(t, 'ENTRAR');
    expect(find.byType(AccountPanel), findsOneWidget);
    await close(t, w);
  });

  testWidgets('desafio do dia vencido mostra o tempo', (t) async {
    screen(t);
    final w = World();
    final id = w.g.playDaily();
    w.g.progress.recordWin(w.g.level, 3.25, [], Pt(100, 300));
    expect(w.g.level.id, id);
    await show(t, MenuPage(g: w.g));
    expect(find.text('Vencido hoje: 3,25 s.'), findsOneWidget);
    await tapOn(t, 'Jogar de novo');
    expect(find.byType(GamePage), findsOneWidget);
    await close(t, w);
  });

  testWidgets('fases: busca, filtros, fase bloqueada e fase só com conta', (t) async {
    screen(t);
    final w = World(signedIn: false);
    final pr = w.g.progress;
    pr.recordWin(kBuiltin.first, 900, [for (var i = 0; i < 60; i++) Part.wheel('cw', Pt(150, 300), 28)], Pt(100, 300));
    await show(t, LevelsPage(g: w.g));
    expect(find.text('Só com conta'), findsWidgets);
    expect(find.text('Conclua a 02'), findsWidgets);
    await tapOn(t, find.text(kBuiltin[3].name));
    expect(find.textContaining('Conclua "${kBuiltin[1].name}" para liberar'), findsOneWidget);
    await t.drag(find.byType(LevelsPage), const Offset(0, 3000)); // volta ao topo
    await frames(t);
    await tapOn(t, 'Vencidas');
    expect((find.text(kBuiltin[0].name).evaluate().length, find.text(kBuiltin[1].name).evaluate().length), (1, 0));
    await tapOn(t, 'A vencer');
    expect((find.text(kBuiltin[0].name).evaluate().length, find.text(kBuiltin[1].name).evaluate().length), (0, 1));
    await tapOn(t, 'Faltam medalhas');
    expect(find.text(kBuiltin[0].name), findsOneWidget);
    await tapOn(t, 'Todas');
    await t.enterText(find.byType(TextField), 'nao existe');
    await frames(t);
    expect(find.text('Nenhuma fase encontrada.'), findsOneWidget);
    await t.tap(find.byTooltip('Limpar busca'));
    await frames(t);
    await tapOn(t, find.text(kBuiltin[1].name));
    expect(w.g.level.id, kBuiltin[1].id);
    await back(t);
    await tapOn(t, find.text(kBuiltin[8].name));
    expect(find.byType(AccountPanel), findsOneWidget);
    await close(t, w);
  });

  testWidgets('com a conta, as fases novas têm etiqueta até serem abertas', (t) async {
    screen(t);
    final w = World();
    final fresh = kBuiltin.firstWhere((l) => w.g.progress.isNew(l.id!));
    await show(t, LevelsPage(g: w.g));
    await t.enterText(find.byType(TextField), fresh.name);
    await frames(t);
    expect(find.text('NOVA'), findsWidgets);
    await close(t, w);
  });

  group('oficina', () {
    testWidgets('criar abre o editor; a miniatura joga; sem conta, publicar pede para entrar', (t) async {
      screen(t);
      final w = World(signedIn: false);
      final id = w.g.progress.saveLevel(blankLevel()..name = 'Minha');
      await show(t, OficinaPage(g: w.g));
      await tapOn(t, find.byType(LevelThumb));
      expect((w.g.level.id, find.byType(GamePage).evaluate().length), (id, 1));
      await back(t);
      await tapOn(t, 'Publicar');
      expect(find.text('Entre na sua conta para publicar.'), findsOneWidget);
      expect(find.byType(AccountPanel), findsOneWidget);
      await back(t);
      await tapOn(t, find.byIcon(Icons.add_box_outlined));
      expect((w.g.mode, w.g.editFromMenu), (Mode.edit, true));
      await close(t, w);
    });

    testWidgets('publicar recusado pelo servidor avisa', (t) async {
      screen(t);
      final w = World()..refuse['public'] = 'Fase oculta pela moderação.';
      w.g.progress.saveLevel(blankLevel()
        ..name = 'Minha'
        ..verified = true);
      await show(t, OficinaPage(g: w.g));
      await tapOn(t, 'Publicar');
      expect(find.text('Fase oculta pela moderação.'), findsOneWidget);
      await close(t, w);
    });
  });
}
