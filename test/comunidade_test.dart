// Comunidade: lista, página da fase, perfil, ranking, avisos e denúncia.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:geringonca/ui/platform/link_stub.dart';
import 'package:geringonca/ui/remix_credit.dart';

import 'ajuda.dart';

void main() {
  testWidgets('links do perfil e da fase saem da pasta do jogo', (t) async {
    addTearDown(() => fakeBrowser = FakeBrowser());
    for (final page in ['https://x.io/jogo/', 'https://x.io/jogo', 'https://x.io/jogo/index.html']) {
      fakeBrowser.page = page;
      expect(profileLink('abc'), 'https://x.io/jogo/u/abc/');
      expect(levelLink('def'), 'https://x.io/jogo/f/def/');
    }
  });

  group('lista', () {
    testWidgets('busca, filtros, ordem e lista vazia', (t) async {
      screen(t);
      final w = World();
      w
        ..publishAs(biaId, 'x1', 'Rampa')
        ..publishAs(biaId, 'x2', 'Torre')
        ..solutionsOf['x2'] = {biaId: w.solution(biaId)}
        ..won('px2');
      await show(t, CommunityPage(g: w.g));
      expect(find.text('Rampa'), findsOneWidget);
      await tapOn(t, 'A vencer');
      expect((find.text('Rampa').evaluate().length, find.text('Torre').evaluate().length), (1, 0));
      await tapOn(t, 'Vencidas');
      expect((find.text('Rampa').evaluate().length, find.text('Torre').evaluate().length), (0, 1));
      await tapOn(t, 'Sem soluções ainda');
      expect((find.text('Rampa').evaluate().length, find.text('Torre').evaluate().length), (1, 0));
      await tapOn(t, 'Todas');
      await tapOn(t, 'Recentes');
      expect(find.text('Torre'), findsOneWidget);
      // a busca espera a pessoa parar de digitar
      await t.enterText(find.byType(TextField), 'tor');
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Rampa'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
      await frames(t);
      expect(find.text('Rampa'), findsNothing);
      await t.enterText(find.byType(TextField), 'nada disso');
      await t.pump(const Duration(milliseconds: 500));
      await frames(t);
      expect(find.text('Nenhuma fase encontrada.'), findsOneWidget);
      await t.tap(find.byTooltip('Limpar busca'));
      await t.pump(const Duration(milliseconds: 500));
      await frames(t);
      expect(find.text('Rampa'), findsOneWidget);
      w.public.clear();
      await tapOn(t, find.byTooltip('Atualizar'));
      expect(find.textContaining('Seja a primeira pessoa a publicar'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('joinha: sem conta pede para entrar; recusado, avisa', (t) async {
      screen(t);
      final w = World(signedIn: false)..publishAs(biaId, 'x1', 'Rampa');
      await show(t, CommunityPage(g: w.g));
      await t.tap(find.byIcon(Icons.thumb_up_outlined).last);
      await frames(t);
      expect(find.byType(AccountPanel), findsOneWidget);
      await close(t, w);

      final w2 = World()
        ..publishAs(biaId, 'x1', 'Rampa')
        ..refuse['like'] = 'Tente mais tarde.';
      await show(t, CommunityPage(g: w2.g));
      await t.tap(find.byIcon(Icons.thumb_up_outlined).last);
      await frames(t);
      expect(find.text('Tente mais tarde.'), findsOneWidget);
      w2.refuse.clear();
      await t.tap(find.byIcon(Icons.thumb_up_outlined).last);
      await frames(t);
      expect(w2.likesOf['x1'], {anaId});
      await close(t, w2);
    });
  });

  group('página da fase', () {
    testWidgets('joinha, selo e fechar devolvem a fase atualizada à lista', (t) async {
      screen(t);
      final w = World();
      w
        ..publishAs(biaId, 'x1', 'Rampa')
        ..solutionsOf['x1'] = {anaId: w.solution(anaId)}
        ..won('px1');
      await show(t, CommunityPage(g: w.g));
      await tapOn(t, 'Rampa');
      await tapOn(t, find.byTooltip('Dar joinha'));
      expect(w.likesOf['x1'], {anaId});
      w.refuse['seal'] = 'Selo recusado.';
      await tapOn(t, find.widgetWithText(FilterChip, 'Criativa').last);
      expect(find.text('Selo recusado.'), findsOneWidget);
      w.refuse.clear();
      await tapOn(t, find.widgetWithText(FilterChip, 'Criativa').last);
      expect(w.sealsOf['x1']![anaId], {'criativa'});
      expect(find.text('Criativa · 1'), findsOneWidget);
      await t.binding.handlePopRoute();
      await frames(t);
      expect(find.text('Soluções'), findsNothing);
      expect(find.text('1'), findsOneWidget, reason: 'o cartão mostra o joinha novo');
      await close(t, w);
    });

    testWidgets('compartilhar: pelo sistema, ou copia o link', (t) async {
      screen(t);
      final w = World();
      final lv = w.publishAs(biaId, 'x1', '');
      final copied = await opener(t, (ctx) => showCommunityLevel(ctx, w.g, lv));
      expect(find.textContaining('Sem nome'), findsWidgets);
      await tapOn(t, Icons.ios_share);
      expect(copied, [levelLink(lv.code)]);
      expect(find.text('Link da fase copiado.'), findsOneWidget);
      fakeBrowser.canShare = true;
      await tapOn(t, find.byIcon(Icons.ios_share));
      expect(fakeBrowser.shared, [levelLink(lv.code)]);
      expect(copied, hasLength(1));
      await close(t, w);
    });

    testWidgets('remix: leva à original, ao autor, aos remixes e ao editor', (t) async {
      screen(t);
      final w = World();
      final orig = w.publishAs(biaId, 'x1', 'Rampa');
      final remix = w.publishAs(anaId, 'x2', 'Rampa 2', change: (l) => l
        ..basedOnCode = orig.code
        ..basedOnName = 'Rampa'
        ..basedOnAuthor = 'Bia#bbbbbb'
        ..basedOnTag = 'bbbbbb');
      await opener(t, (ctx) => showCommunityLevel(ctx, w.g, remix));
      final credit = t.widget<RemixCredit>(find.byType(RemixCredit));
      credit.onOriginal!();
      await frames(t);
      expect(find.textContaining('#${orig.code}', findRichText: true), findsOneWidget);
      // da original, o remix aparece na lista e abre
      await tapOn(t, find.widgetWithText(ListTile, 'Rampa 2'));
      t.widget<RemixCredit>(find.byType(RemixCredit)).onAuthor!();
      await frames(t);
      expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'bbbbbb');
      await t.tap(find.byTooltip('Voltar'));
      await frames(t);
      await t.tap(find.text('abrir'));
      await frames(t);
      await tapOn(t, find.widgetWithText(TextButton, 'por Ana#aaaaaa'));
      expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'aaaaaa');
      await t.tap(find.byTooltip('Voltar'));
      await frames(t);
      await t.tap(find.text('abrir'));
      await frames(t);
      await tapOn(t, find.byTooltip('Abrir uma cópia no editor para criar a sua versão'));
      expect(find.byType(GamePage), findsOneWidget);
      expect((w.g.mode, w.g.editLevel!.basedOnCode, w.g.editFromMenu), (Mode.edit, remix.code, true));
      await close(t, w);
    });

    testWidgets('assistir abre o replay e, ao sair, volta à página da fase', (t) async {
      screen(t);
      final w = World();
      final lv = w.publishAs(biaId, 'x1', 'Rampa');
      w
        ..won('px1')
        ..solutionsOf['x1'] = {for (var i = 0; i < 4; i++) 'u$i': w.solution(i == 0 ? biaId : 'u$i', t: 2.0 + i, ball: i != 0)};
      await opener(t, (ctx) => showCommunityLevel(ctx, w.g, lv));
      expect(find.text('🥇'), findsOneWidget);
      expect(find.text('4'), findsOneWidget, reason: 'do quarto em diante, o número');
      await tapOn(t, find.byIcon(Icons.play_circle_outline));
      expect(w.g.watching, isTrue);
      expect(find.byType(GamePage), findsOneWidget);
      await t.tap(find.byTooltip('Menu'));
      await frames(t);
      expect(find.byType(GamePage), findsNothing);
      expect(find.text('Soluções'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('tirar da comunidade recusado: a fase fica e o jogo avisa', (t) async {
      screen(t);
      final w = World();
      final lv = w.publishAs(anaId, 'x1', 'Minha');
      w.refuse['public'] = 'Não deu agora.';
      await opener(t, (ctx) => showCommunityLevel(ctx, w.g, lv));
      await tapOn(t, find.byIcon(Icons.public_off_outlined));
      final yes = find.descendant(of: find.byType(AlertDialog), matching: find.text('Tirar da comunidade'));
      await t.tap(yes);
      await frames(t);
      expect(find.text('Não deu agora.'), findsOneWidget);
      expect(w.public, {'x1'});
      // aceito: a página fecha e a fase sai
      w.refuse.clear();
      await tapOn(t, find.byIcon(Icons.public_off_outlined));
      await t.tap(yes);
      await frames(t);
      expect(w.public, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byIcon(Icons.public_off_outlined), findsNothing);
      await close(t, w);
    });

    testWidgets('jogar abre a fase; o autor no cartão leva ao perfil', (t) async {
      screen(t);
      final w = World()..publishAs(biaId, 'x1', 'Rampa');
      await show(t, CommunityPage(g: w.g));
      await tapOn(t, find.textContaining('Bia'));
      expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'bbbbbb');
      await t.tap(find.byTooltip('Voltar').last);
      await frames(t);
      await tapOn(t, 'Rampa');
      await tapOn(t, 'JOGAR');
      expect(find.byType(GamePage), findsOneWidget);
      expect(w.g.communityId, 'x1');
      await close(t, w);
    });

    testWidgets('filtro por selo: só as fases com ele, as mais marcadas primeiro', (t) async {
      screen(t);
      final w = World()
        ..publishAs(biaId, 'x1', 'Rampa')
        ..publishAs(biaId, 'x2', 'Torre')
        ..publishAs(biaId, 'x3', 'Ponte');
      w.sealsOf['x1'] = {'a': {'criativa'}};
      w.sealsOf['x2'] = {'a': {'criativa'}, 'b': {'criativa'}};
      await show(t, CommunityPage(g: w.g));
      await tapOn(t, find.widgetWithText(FilterChip, 'Criativa'));
      expect(find.text('Ponte'), findsNothing);
      final a = t.getTopLeft(find.text('Torre')), b = t.getTopLeft(find.text('Rampa'));
      expect(a.dy < b.dy || (a.dy == b.dy && a.dx < b.dx), isTrue);
      await tapOn(t, find.widgetWithText(FilterChip, 'Criativa'));
      expect(find.text('Ponte'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('pelo código: fase que saiu da comunidade avisa', (t) async {
      final w = World();
      await opener(t, (ctx) => openLevelByCode(ctx, w.g, 'sumiu'));
      expect(find.textContaining('Fase não encontrada'), findsOneWidget);
      await close(t, w);
      final g = GameController(w.g.store);
      await opener(t, (ctx) {
        openLevelByCode(ctx, g, 'x');
        showReport(ctx, g, target: 'fase', targetId: 'x');
        showNotices(ctx, g);
      });
      expect(find.byType(BottomSheet), findsNothing, reason: 'sem conta no jogo, nada abre');
      await t.pump(const Duration(seconds: 5));
    });
  });

  group('perfil', () {
    testWidgets('o próprio: mudar apelido, joinha e capítulos completos', (t) async {
      screen(t);
      final w = World();
      w.publishAs(anaId, 'x1', 'Minha');
      final first = [for (final (i, lv) in kBuiltin.indexed) if (i < 40) lv];
      for (final lv in first) {
        w.g.progress.recordWin(lv, 99, [], lv.ball);
      }
      final copied = await show(t, ProfilePage(g: w.g, tag: 'aaaaaa'));
      expect(find.text('1. ${kChapters[0].$1}'), findsOneWidget);
      await tapOn(t, Icons.thumb_up_outlined);
      expect(w.likesOf['x1'], {anaId});
      await tapOn(t, find.byTooltip('Compartilhar perfil'));
      expect(copied, [profileLink('aaaaaa')]);
      fakeBrowser.canShare = true;
      await tapOn(t, find.byTooltip('Compartilhar perfil'));
      expect(fakeBrowser.shared, [profileLink('aaaaaa')]);
      await tapOn(t, Icons.edit_outlined);
      await t.enterText(find.byType(TextField), 'Aninha');
      await tapOn(t, 'Salvar');
      expect(find.textContaining('Aninha', findRichText: true), findsWidgets);
      await close(t, w);
    });

    testWidgets('de outra pessoa sem fases, com todas as medalhas de um capítulo; sem conta no jogo', (t) async {
      screen(t);
      final w = World();
      w.progressOf[biaId] = {
        'done': [for (final l in kBuiltin) l.id],
        'medals': {for (final l in kBuiltin) l.id: {'t': true, 'n': true, 'c': true}},
      };
      await show(t, ProfilePage(g: w.g, tag: 'bbbbbb'));
      expect(find.text('Nenhuma fase publicada ainda.'), findsOneWidget);
      expect(find.byTooltip('Todas as fases e todas as medalhas'), findsNWidgets(kChapters.length));
      await tapOn(t, find.byTooltip('Denunciar perfil'));
      expect(find.text('Denunciar perfil'), findsOneWidget);
      await close(t, w);
      await show(t, ProfilePage(g: GameController(w.g.store), tag: 'x'));
      expect(find.text('Perfil'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('ranking', () {
    final base = kBuiltin.first;
    void openIt(BuildContext ctx, World w, {bool inGame = false}) =>
        showRanking(ctx, w.g, rankKey: 'l1', base: base, localId: 'l1', title: 'Fase 1', inGame: inGame);

    testWidgets('vazio, com erro e sem ter vencido', (t) async {
      final w = World();
      await opener(t, (ctx) => openIt(ctx, w));
      expect(find.textContaining('Ninguém entrou no ranking ainda'), findsOneWidget);
      expect(find.text('Os replays abrem depois que você vencer a fase.'), findsOneWidget);
      await close(t, w);
      final w2 = World(signedIn: false)..offline = true;
      await opener(t, (ctx) => openIt(ctx, w2));
      expect(find.textContaining('Sem conexão'), findsOneWidget);
      expect(find.textContaining('Entre na sua conta'), findsOneWidget);
      await close(t, w2);
    });

    testWidgets('assistir (e voltar ao ranking) e abrir o perfil', (t) async {
      screen(t);
      final w = World()..won('l1');
      w.rankingOf['l1'] = {biaId: w.solution(biaId)};
      await opener(t, (ctx) => openIt(ctx, w));
      await tapOn(t, find.byIcon(Icons.play_circle_outline));
      expect((w.g.watching, w.g.level.name), (true, base.name));
      await t.tap(find.byTooltip('Menu'));
      await frames(t);
      expect(find.text('Ranking'), findsOneWidget);
      await tapOn(t, 'Bia#bbbbbb');
      expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'bbbbbb');
      await close(t, w);
      // aberto da bancada: o replay toca nela mesma
      final w2 = World()..won('l1');
      w2.rankingOf['l1'] = {biaId: w2.solution(biaId, ball: false)};
      await opener(t, (ctx) => openIt(ctx, w2, inGame: true));
      await tapOn(t, find.byIcon(Icons.play_circle_outline));
      expect(w2.g.watching, isTrue);
      expect(find.byType(GamePage), findsNothing);
      await close(t, w2);
    });
  });

  group('avisos', () {
    var id = 0;
    Notice n(String kind, Map<String, dynamic> d, {Duration ago = Duration.zero, bool read = false}) =>
        (id: id++, kind: kind, data: d, read: read, at: DateTime.now().subtract(ago));

    testWidgets('cada tipo tem o seu texto e há quanto tempo foi', (t) async {
      screen(t, const Size(900, 2600));
      final w = World();
      w.noticesOf.addAll([
        n('joinha', {'level': 'x1', 'name': 'Rampa', 'code': 'c1'}),
        n('joinha', {'level': 'x1', 'name': 'Rampa', 'code': 'c1'}, read: true),
        n('joinha', {'level': 'x2', 'name': ''}, ago: const Duration(minutes: 5)),
        n('tempo', {'by': 'Bia', 'tag': 'bbbbbb', 'key': 'l1', 't': 1.5, 'mine': 2}, ago: const Duration(hours: 3)),
        n('tempo', {'key': 'd2026-12-05:l1', 't': 1.5, 'mine': 2}, ago: const Duration(days: 2)),
        n('tempo', {'key': 'l999'}, ago: const Duration(days: 1, hours: 1)),
        n('remix', {'by': 'Bia', 'name': 'Rampa', 'remix_name': ''}),
        n('moderacao', {'acao': 'fase_oculta', 'name': 'Rampa'}),
        n('moderacao', {'acao': 'fase_liberada', 'name': 'Rampa'}),
        n('moderacao', {'acao': 'apelido', 'novo': 'Jogador'}),
        n('moderacao', {'acao': 'do futuro'}),
      ]);
      await opener(t, (ctx) => showNotices(ctx, w.g));
      for (final s in [
        'Sua fase "Rampa" ganhou 2 joinhas.',
        'Sua fase "Sem nome" ganhou 1 joinha.',
        'Bia bateu o seu tempo em "${kBuiltin.first.name}": 1,50 s (o seu: 2,00 s).',
        '? bateu o seu tempo em "Desafio do dia de 05/12": 1,50 s (o seu: 2,00 s).',
        '? bateu o seu tempo em "l999": 0,00 s (o seu: 0,00 s).',
        'Bia remixou sua fase "Rampa": "Sem nome".',
        '5 min', '3 h', '2 dias', '1 dia',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(find.textContaining('tirada da comunidade pela moderação'), findsOneWidget);
      expect(find.textContaining('liberada pela moderação'), findsOneWidget);
      expect(find.textContaining('para "Jogador"'), findsOneWidget);
      expect(find.byIcon(Icons.gavel), findsNWidgets(3), reason: 'aviso desconhecido não aparece');
      expect(w.noticesOf.every((x) => x.read), isTrue);
      await close(t, w);
    });

    testWidgets('sem avisos', (t) async {
      final w = World();
      await opener(t, (ctx) => showNotices(ctx, w.g));
      expect(find.text('Nenhum aviso por enquanto.'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('tocar leva à fase, ao ranking, ao perfil ou à revanche', (t) async {
      screen(t);
      final w = World();
      final lv = w.publishAs(biaId, 'x1', 'Rampa');
      w.noticesOf.add(n('joinha', {'level': 'x1', 'name': 'Rampa', 'code': lv.code}));
      await opener(t, (ctx) => showNotices(ctx, w.g));
      Future<void> again(Notice x, Finder tap) async {
        w.noticesOf
          ..clear()
          ..add(x);
        await t.tap(find.text('abrir'));
        await frames(t);
        await tapOn(t, tap);
      }

      Future<void> back() async {
        await t.binding.handlePopRoute();
        await frames(t);
      }

      await tapOn(t, find.byIcon(Icons.thumb_up).last);
      expect(find.text('Soluções'), findsOneWidget);
      await back();
      await again(n('remix', {'by': 'Bia', 'name': 'A', 'remix_name': 'B', 'remix': lv.code}), find.byIcon(Icons.call_split));
      expect(find.text('Soluções'), findsOneWidget);
      await back();
      await again(n('tempo', {'by': 'Bia', 'code': lv.code, 'name': 'Rampa', 't': 1.5}), find.byIcon(Icons.timer_outlined));
      expect(find.text('Soluções'), findsOneWidget);
      await back();
      await again(n('tempo', {'by': 'Bia', 'key': 'l1', 't': 1.5}), find.byIcon(Icons.timer_outlined));
      expect(find.text('Ranking'), findsOneWidget);
      await back();
      await again(n('tempo', {'by': 'Bia', 'tag': 'bbbbbb', 'key': 'l1', 't': 1.5}), find.byTooltip('Ver perfil'));
      expect(find.byType(ProfilePage), findsOneWidget);
      await back();
      await again(n('tempo', {'by': 'Bia', 'code': lv.code, 't': 1.5}), find.byIcon(Icons.sports_score));
      expect(w.g.challenge!.level, 'f:${lv.code}');
      expect(find.text('Soluções'), findsOneWidget);
      await back();
      await again(n('tempo', {'by': 'Bia', 'key': 'l1', 't': 1.5}), find.byIcon(Icons.sports_score));
      expect(find.byType(GamePage), findsOneWidget);
      expect((w.g.level.id, w.g.activeChallenge!.t), ('l1', 1.5));
      await close(t, w);
    });
  });

  group('denunciar', () {
    testWidgets('responde as perguntas e envia; de novo, o servidor recusa; dá para cancelar', (t) async {
      screen(t);
      final w = World();
      await opener(t, (ctx) => showReport(ctx, w.g, target: 'fase', targetId: 'x1'));
      final send = find.widgetWithText(FilledButton, 'Enviar denúncia');
      expect(t.widget<FilledButton>(send).onPressed, isNull, reason: 'faltam as respostas');
      await tapOn(t, 'No nome da fase');
      await tapOn(t, 'Propaganda ou spam');
      await t.enterText(find.byType(TextField), 'link de loja');
      await tapOn(t, send);
      expect(w.reports.single, (by: anaId, target: 'fase', targetId: 'x1', place: 'nome', reason: 'spam', note: 'link de loja'));
      expect(find.textContaining('Denúncia enviada'), findsOneWidget);
      await t.tap(find.text('abrir'));
      await frames(t);
      await tapOn(t, 'No nome da fase');
      await tapOn(t, 'Conteúdo sexual');
      await tapOn(t, send);
      expect(find.textContaining('já denunciou'), findsOneWidget);
      await tapOn(t, 'Cancelar');
      expect(find.byType(AlertDialog), findsNothing);
      await close(t, w);
    });

    testWidgets('sem conta, pede para entrar', (t) async {
      final w = World(signedIn: false);
      await opener(t, (ctx) => showReport(ctx, w.g, target: 'perfil', targetId: biaId));
      expect(find.byType(AccountPanel), findsOneWidget);
      await close(t, w);
    });
  });
}
