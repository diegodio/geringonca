// Conquistas de um jogador, para o perfil público: fases prontas vencidas,
// medalhas (tempo, peças e custo), desafios extras e capítulos completos.
// Vem do resumo público do progresso (veja 0008_conquistas_no_perfil.sql) ou,
// no próprio perfil, do progresso deste aparelho (mais atual que a nuvem).

import '../core/levels.dart';
import '../core/model.dart';
import 'progress.dart';

class ProfileStats {
  /// Fases prontas vencidas e o total delas.
  final int done, levels;

  /// Medalhas ganhas por tipo ('t' tempo, 'n' peças, 'c' custo) e o máximo de cada tipo.
  final Map<String, int> medals, medalsMax;

  /// Desafios extras ganhos (id de [kChallenges] -> em quantas fases).
  final Map<String, int> badges;

  /// Capítulos com todas as fases vencidas, e com todas as medalhas também
  /// (índices de [kChapters]).
  final List<int> chapters, chaptersGold;

  const ProfileStats._(this.done, this.levels, this.medals, this.medalsMax, this.badges, this.chapters, this.chaptersGold);

  int get medalsTotal => medals.values.fold(0, (a, b) => a + b);
  int get medalsTotalMax => medalsMax.values.fold(0, (a, b) => a + b);

  /// Monta a partir de {done: [ids], medals: {id: {t, n, c}}, badges: {id: [ids]}}.
  /// Só contam as fases prontas do jogo, e só as medalhas que a fase dá.
  factory ProfileStats.from(Map<String, dynamic> data, [List<Level>? builtin]) {
    final all = builtin ?? kBuiltin;
    final doneIds = {...(data['done'] is List ? data['done'] as List : const []).whereType<String>()};
    final medalsOf = data['medals'] is Map ? Map<String, dynamic>.from(data['medals'] as Map) : <String, dynamic>{};
    final badgesOf = data['badges'] is Map ? Map<String, dynamic>.from(data['badges'] as Map) : <String, dynamic>{};
    final medals = {'t': 0, 'n': 0, 'c': 0}, medalsMax = {'t': 0, 'n': 0, 'c': 0};
    final badges = {for (final c in kChallenges) c.$1: 0};
    var done = 0;
    final full = <String, bool>{}, gold = <String, bool>{};
    for (final lv in all) {
      final id = lv.id!, tg = lv.targets;
      final m = medalsOf[id] is Map ? Map<String, dynamic>.from(medalsOf[id] as Map) : const <String, dynamic>{};
      final isDone = doneIds.contains(id);
      if (isDone) done++;
      var allMedals = isDone;
      for (final (k, on) in [('t', tg.t != null), ('n', tg.n != null), ('c', tg.c != null)]) {
        if (!on) continue;
        medalsMax[k] = medalsMax[k]! + 1;
        if (isDone && m[k] == true) {
          medals[k] = medals[k]! + 1;
        } else {
          allMedals = false;
        }
      }
      if (isDone && badgesOf[id] is List) {
        for (final b in (badgesOf[id] as List).whereType<String>().toSet()) {
          if (badges.containsKey(b)) badges[b] = badges[b]! + 1;
        }
      }
      full[id] = isDone;
      gold[id] = allMedals;
    }
    final chapters = <int>[], chaptersGold = <int>[];
    var first = 0;
    for (final (i, ch) in kChapters.indexed) {
      final ids = all.skip(first).take(ch.$3).map((l) => l.id!).toList();
      first += ch.$3;
      if (ids.isEmpty) continue;
      if (ids.every((id) => full[id] == true)) chapters.add(i);
      if (ids.every((id) => gold[id] == true)) chaptersGold.add(i);
    }
    return ProfileStats._(done, all.length, medals, medalsMax, badges, chapters, chaptersGold);
  }
}
