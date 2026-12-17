// Remixes desta fase e selos das fases da comunidade (0.42.00).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:geringonca/ui/seals.dart';

import 'account_test.dart' show FakeBackend, settle;

void main() {
  final ana = AccountUser('u-ana@x.com', 'ana@x.com', 'Ana'), bia = AccountUser('u-bia@x.com', 'bia@x.com', 'Bia');

  /// Ana publica uma fase; Bia entra. Devolve as duas contas e a fase como Bia vê.
  Future<(FakeBackend, Account, Account, GameController, CommunityLevel)> setup() async {
    final fb = FakeBackend()
      ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
      ..accounts['bia@x.com'] = (password: 'segredo', name: 'Bia');
    final g1 = GameController(Store(null));
    final a1 = Account(fb, g1.progress, pushDelay: Duration.zero)..sealRetry = Duration.zero;
    await a1.signIn('ana@x.com', 'segredo');
    await settle();
    await a1.setNickname('Ana');
    final id = g1.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
    g1.progress.markVerified(id);
    expect(await a1.publish(id, true), isNull);
    final g2 = GameController(Store(null));
    final a2 = Account(fb, g2.progress, pushDelay: Duration.zero)..sealRetry = Duration.zero;
    await a2.signIn('bia@x.com', 'segredo');
    await settle();
    await a2.setNickname('Bia');
    final lv = (await a2.community()).levels.single;
    return (fb, a1, a2, g2, lv);
  }

  test('selos: só quem venceu marca, cada selo uma vez, e a contagem acompanha', () async {
    final (fb, a1, a2, _, lv) = await setup();
    // ainda não venceu: o servidor recusa
    expect(await a2.seal(lv.id, 'criativa', true), contains('Só quem venceu'));
    expect(a2.sealsOf(lv), isEmpty);
    // venceu com a conta: marca
    expect(await a2.sendSolution(lv.id, 3.2, [Part.wheel('cw', Pt(120, 300), 40)], Pt(120, 240)), isTrue);
    expect(await a2.seal(lv.id, 'criativa', true), isNull);
    expect(await a2.seal(lv.id, 'dificil', true), isNull);
    expect(await a2.seal(lv.id, 'criativa', true), isNull, reason: 'marcar de novo não conta duas vezes');
    expect(a2.sealsOf(lv), {'criativa': 1, 'dificil': 1});
    expect(a2.sealed[lv.id], {'criativa', 'dificil'});
    // a lista lida de novo traz a mesma contagem, e o selo mais marcado
    final again = (await a2.community()).levels.single;
    expect(again.seals, {'criativa': 1, 'dificil': 1});
    expect(topSeal(again.seals), 'criativa');
    // tirar
    expect(await a2.seal(lv.id, 'dificil', false), isNull);
    expect(a2.sealsOf(lv), {'criativa': 1});
    // quem criou não marca a própria fase
    fb.user = ana;
    expect(await a1.seal(lv.id, 'caprichada', true), contains('Só quem venceu'));
    fb.user = bia;
  });

  test('remixes desta fase: lista os remixes publicados a partir dela', () async {
    final (fb, _, a2, g2, lv) = await setup();
    expect((await a2.remixes(lv.code)).levels, isEmpty);
    // Bia remixa e publica
    g2.remixCommunity(lv);
    final remix = g2.editLevel!..name = 'Rampa da Bia';
    final rid = g2.progress.saveLevel(remix);
    g2.progress.markVerified(rid);
    expect(g2.progress.find(rid)!.basedOnCode, lv.code);
    expect(await a2.publish(rid, true), isNull);
    final list = (await a2.remixes(lv.code)).levels;
    expect(list.map((l) => (l.name, handleOf(l.author))), [('Rampa da Bia', 'Bia#${list.single.author.tag}')]);
    // a fase original não aparece entre os próprios remixes
    expect((await a2.remixes(list.single.code)).levels, isEmpty);
    fb.user = null;
  });

  testWidgets('página da fase mostra os selos e os remixes; a Comunidade filtra por selo', (t) async {
    late FakeBackend fb;
    late Account a2;
    late GameController g2;
    late CommunityLevel lv;
    await t.runAsync(() async {
      final r = await setup();
      (fb, _, a2, g2, lv) = r;
      // Bia vence, marca "Criativa" e publica um remix
      await a2.sendSolution(lv.id, 3.2, [Part.wheel('cw', Pt(120, 300), 40)], Pt(120, 240));
      await a2.seal(lv.id, 'criativa', true);
      g2.remixCommunity(lv);
      final rid = g2.progress.saveLevel(g2.editLevel!..name = 'Rampa da Bia');
      g2.progress.markVerified(rid);
      await a2.publish(rid, true);
      g2.cancelEdit();
    });
    g2.account = a2;
    a2.addListener(g2.refresh);
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g2)));
    await frames();
    expect(find.text('Rampa da Ana'), findsOneWidget);
    expect(find.text('Rampa da Bia'), findsOneWidget);
    // filtro "Criativa": só a fase da Ana tem o selo
    await t.tap(find.widgetWithText(FilterChip, 'Criativa'));
    await frames();
    expect(find.text('Rampa da Ana'), findsOneWidget);
    expect(find.text('Rampa da Bia'), findsNothing);
    // a página da fase: os selos com a contagem e o remix da Bia
    await t.tap(find.text('Rampa da Ana'));
    await frames();
    expect(find.text('Selos'), findsWidgets);
    expect(find.text('Criativa · 1'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Remixes desta fase'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Rampa da Bia'), findsOneWidget);
    fb.user = null;
  });
}
