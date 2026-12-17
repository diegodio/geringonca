// Desafio do dia, ranking das fases, avisos, denúncias e remix (0.37.00).
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/daily.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/backend.dart';

import 'account_test.dart' show FakeBackend, settle;

void main() {
  setUpAll(() async => initializeForge2D());

  group('desafio do dia', () {
    test('o dia vira à meia-noite de Brasília', () {
      expect(dayOf(DateTime.utc(2026, 12, 11, 2, 59)), '2026-12-10');
      expect(dayOf(DateTime.utc(2026, 12, 11, 3, 0)), '2026-12-11');
    });

    test('a fase do dia é sempre a mesma para a data, fora do primeiro capítulo, e varia entre os dias', () {
      final first = kBuiltin.take(kChapters.first.$3).map((l) => l.id).toSet();
      final seen = <String>{};
      var d = DateTime.utc(2026, 1, 1);
      for (var i = 0; i < 60; i++, d = d.add(const Duration(days: 1))) {
        final day = dayOf(d.add(const Duration(hours: 12)));
        final lv = dailyBase(day);
        expect(dailyBase(day).id, lv.id);
        expect(first.contains(lv.id), isFalse);
        expect(dailyKey(day), 'd$day:${lv.id}');
        seen.add(lv.id!);
      }
      expect(seen.length, greaterThan(30));
      expect(isDailyId('d2026-12-10'), isTrue);
      expect(isDailyId('l12'), isFalse);
    });

    test('abre para todos (mesmo bloqueada) sem liberar a fase pronta, e tem a chave do ranking do dia', () {
      final g = GameController(Store(null))..now = () => DateTime.utc(2026, 12, 10, 15);
      final base = g.dailyLevel;
      expect(g.progress.isUnlocked(base.id!), isFalse);
      final id = g.playDaily();
      expect(g.isDaily, isTrue);
      expect(g.level.id, id);
      expect(g.level.name, base.name);
      expect(g.rankingKey, 'd2026-12-10:${base.id}');
      expect(g.progress.isUnlocked(base.id!), isFalse);
      g.selectLevel('l1');
      expect(g.rankingKey, 'l1');
    });
  });

  group('ranking', () {
    test('com a conta, guarda só o melhor de cada pessoa; sem conta, não envia', () async {
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      final g = GameController(Store(null));
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      final parts = [Part.wheel('cw', Pt(120, 300), 40)];
      expect(await a.sendRanking('l5', 3, parts, Pt(1, 2)), isFalse);
      expect(fb.rankingOf['l5'], isNull);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      expect(await a.sendRanking('l5', 3, parts, Pt(1, 2)), isTrue);
      expect(await a.sendRanking('l5', 4, parts, Pt(1, 2)), isFalse);
      expect(await a.sendRanking('l5', 2.5, parts, Pt(1, 2)), isTrue);
      final r = await a.ranking('l5');
      expect(r.error, isNull);
      expect(r.list, hasLength(1));
      expect(r.list.first.t, 2.5);
    });
  });

  group('avisos', () {
    test('conta os não lidos e marca como lidos', () async {
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      final g = GameController(Store(null));
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      fb.noticesOf.addAll([
        (id: 1, kind: 'joinha', data: {'level': 'x', 'name': 'Rampa', 'code': 'abc123'}, read: false, at: DateTime.now()),
        (id: 2, kind: 'tempo', data: {'key': 'l5', 'by': 'Bia#zz11zz', 'tag': 'zz11zz', 't': 2.0, 'mine': 3.0}, read: false, at: DateTime.now()),
      ]);
      await a.loadNotices();
      expect(a.unread, 2);
      await a.readNotices();
      expect(a.unread, 0);
      await a.signOut();
      expect(a.notices, isEmpty);
    });
  });

  group('denúncias', () {
    test('pede a conta, envia uma vez e avisa na repetida', () async {
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      final g = GameController(Store(null));
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      expect(await a.report('fase', 'x', 'nome', 'ofensivo', ''), isNotNull);
      expect(fb.reports, isEmpty);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      expect(await a.report('fase', 'x', 'montagem', 'ofensivo', 'as barras formam um palavrão'), isNull);
      expect(fb.reports, hasLength(1));
      expect(fb.reports.first.place, 'montagem');
      expect(await a.report('fase', 'x', 'nome', 'spam', ''), contains('já denunciou'));
      expect(fb.reports, hasLength(1));
    });
  });

  group('ordem das soluções', () {
    test('o melhor primeiro: menor tempo, depois menor custo, depois menos peças', () {
      Solution s(double t, int c, int n) => (author: (id: '$t$c$n', nickname: 'x', tag: 'aaaaaa'), t: t, n: n, c: c, data: const {});
      final sorted = sortSolutions([s(1.4, 320, 29), s(.2, 55, 6), s(.43, 95, 7), s(.2, 55, 5), s(.2, 40, 9), s(.22, 1800, 66)]);
      expect([for (final x in sorted) (x.t, x.c, x.n)], [(.2, 40, 9), (.2, 55, 5), (.2, 55, 6), (.22, 1800, 66), (.43, 95, 7), (1.4, 320, 29)]);
    });
  });

  group('remix', () {
    test('abre uma cópia no editor, sem verificação, com a fase de origem', () {
      final g = GameController(Store(null));
      final src = kBuiltin[20].toJson(withId: false);
      final CommunityLevel c = (id: 'r1', code: 'hy8fr5', name: 'Rampa da Ana', author: (id: 'u1', nickname: 'Ana', tag: 'k0xxxx'), likes: 0, solutions: 0, seals: const {}, data: {...src, 'verified': true});
      g.remixCommunity(c);
      final lv = g.editLevel!;
      expect(lv.id, isNull);
      expect(lv.verified, isFalse);
      expect(lv.name, 'Remix de Rampa da Ana');
      expect(lv.basedOnCode, 'hy8fr5');
      expect(lv.basedOnName, 'Rampa da Ana');
      // a origem vai junto ao salvar e volta ao ler; um código sem letras e números válidos é descartado
      final back = Level.fromJson(lv.toJson());
      expect(back.basedOnCode, 'hy8fr5');
      expect(back.basedOnName, 'Rampa da Ana');
      // e quem criou a original, para o crédito «Remixada de ... por Ana#k0xxxx»
      expect(lv.basedOnAuthor, 'Ana#k0xxxx');
      expect(back.basedOnAuthor, 'Ana#k0xxxx');
      expect(back.basedOnTag, 'k0xxxx');
      // remixes antigos, sem autor guardado, continuam lendo só a fase de origem
      final old = Level.fromJson({...lv.toJson(), 'basedOn': {'code': 'hy8fr5', 'name': 'Rampa da Ana'}});
      expect(old.basedOnCode, 'hy8fr5');
      expect(old.basedOnAuthor, isNull);
      expect(old.basedOnTag, isNull);
      expect(Level.fromJson({...lv.toJson(), 'basedOn': {'code': '<B>!', 'name': 'x'}}).basedOnCode, isNull);
    });

    test('as fases prontas continuam sem o campo basedOn', () {
      for (final l in kBuiltin) {
        expect(l.toJson().containsKey('basedOn'), isFalse);
      }
    });
  });
}
