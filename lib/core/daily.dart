// Desafio do dia: uma fase pronta por dia, a mesma para todo mundo. O dia
// vira à meia-noite de Brasília (GMT-3). A escolha depende só da data e da
// lista de fases, então todos os aparelhos com a mesma versão concordam; a
// chave do ranking leva a fase junto ("d2026-12-10:l42"), para versões com
// listas diferentes não misturarem resultados.
import 'levels.dart';
import 'model.dart';

/// O dia (aaaa-mm-dd) em Brasília para um instante.
String dayOf(DateTime t) {
  final d = t.toUtc().subtract(const Duration(hours: 3));
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// A fase pronta do dia. O primeiro capítulo (as fases de aprender) fica de fora.
Level dailyBase(String day, [List<Level>? builtin]) {
  final all = builtin ?? kBuiltin;
  final pool = all.length > kChapters.first.$3 * 2 ? all.skip(kChapters.first.$3).toList() : all;
  final days = DateTime.utc(int.parse(day.substring(0, 4)), int.parse(day.substring(5, 7)), int.parse(day.substring(8, 10))).millisecondsSinceEpoch ~/ 86400000;
  return pool[(days * 37 + 11) % pool.length];
}

/// Chave do ranking do desafio do dia.
String dailyKey(String day, [List<Level>? builtin]) => 'd$day:${dailyBase(day, builtin).id}';

/// Id local da fase do dia (fica entre as fases visitadas, como as da comunidade).
String dailyLocalId(String day) => 'd$day';

bool isDailyId(String? id) => id != null && RegExp(r'^d\d{4}-\d{2}-\d{2}$').hasMatch(id);
