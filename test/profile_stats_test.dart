import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/profile_stats.dart';
import 'package:geringonca/ui/menu_page.dart' show foldText, nameMatches;

void main() {
  test('conquistas: conta só fases prontas vencidas e as medalhas que a fase dá', () {
    final ch1 = kBuiltin.take(kChapters.first.$3).toList();
    final all = {for (final l in ch1) l.id!: {'t': true, 'n': true, 'c': true}};
    final s = ProfileStats.from({
      'done': [...ch1.map((l) => l.id!), 'p123', 'c9'], // fase da comunidade e própria não contam
      'medals': {...all, 'l50': {'t': true}}, // medalha de fase não vencida não conta
      'badges': {
        ch1[0].id!: ['norod', 'first', 'first'],
        ch1[1].id!: ['nomotor', 'inventado'],
      },
    });
    expect(s.done, ch1.length);
    expect(s.levels, kBuiltin.length);
    expect(s.medalsTotalMax, kBuiltin.fold(0, (a, l) => a + [l.targets.t, l.targets.n, l.targets.c].where((v) => v != null).length));
    expect(s.medalsTotal, ch1.fold(0, (a, l) => a + [l.targets.t, l.targets.n, l.targets.c].where((v) => v != null).length));
    expect(s.badges, {'norod': 1, 'nomotor': 1, 'first': 1});
    expect(s.chapters, [0]);
    expect(s.chaptersGold, [0]);
  });

  test('conquistas: capítulo vencido sem todas as medalhas não ganha estrela; dados quebrados não travam', () {
    final ch1 = kBuiltin.take(kChapters.first.$3).map((l) => l.id!).toList();
    final s = ProfileStats.from({'done': ch1, 'medals': 'quebrado', 'badges': null});
    expect(s.chapters, [0]);
    expect(s.chaptersGold, isEmpty);
    expect(s.medalsTotal, 0);
    final empty = ProfileStats.from({});
    expect(empty.done, 0);
    expect(empty.chapters, isEmpty);
  });

  test('busca pelo nome: sem acento, sem diferença de maiúsculas, no nome traduzido ou no original', () {
    expect(foldText('Ímãs e Braços'), 'imas e bracos');
    expect(nameMatches('imas', ['Ímãs e braços']), isTrue);
    expect(nameMatches('MAGNET', ['Magnets', 'Ímãs']), isTrue);
    expect(nameMatches('  ', ['qualquer']), isTrue);
    expect(nameMatches('ponte', ['Rampa', 'Ramp']), isFalse);
  });
}
