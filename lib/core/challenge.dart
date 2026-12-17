// "Bata meu tempo": um link com a fase, o tempo a bater e quem desafiou.
// Vai no endereço como #b=<código>, em base64 próprio para endereços.
import 'dart:convert';
import 'dart:math' as math;

import 'levels.dart';

class Challenge {
  /// Fase pronta ("l12") ou da comunidade ("f:hy8fr5").
  final String level;

  /// O tempo a bater, em segundos.
  final double t;

  /// Quem desafiou ("apelido#código"), ou vazio (sem conta).
  final String by;
  const Challenge(this.level, this.t, this.by);

  bool get community => level.startsWith('f:');

  /// Código da fase da comunidade (nulo numa fase pronta).
  String? get code => community ? level.substring(2) : null;
}

String encodeChallenge(Challenge ch) => base64Url
    .encode(utf8.encode(jsonEncode({'l': ch.level, 't': (ch.t * 1000).round() / 1000, if (ch.by.isNotEmpty) 'by': ch.by})))
    .replaceAll('=', '');

final _codeRe = RegExp(r'^f:[a-z0-9]{4,12}$');

/// Lê o código de um link de desafio; nulo se vier quebrado ou com uma fase que não existe.
Challenge? decodeChallenge(String s) {
  try {
    var b = s.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    b = b.padRight((b.length + 3) ~/ 4 * 4, '=');
    final o = jsonDecode(utf8.decode(base64Url.decode(b)));
    if (o is! Map) return null;
    final l = o['l'], t = o['t'], by = o['by'];
    if (l is! String || !(isBuiltin(l) || _codeRe.hasMatch(l))) return null;
    if (t is! num || t <= 0 || t >= 600) return null;
    final who = by is String ? by.trim() : '';
    return Challenge(l, t.toDouble(), who.substring(0, math.min(who.length, 40)));
  } catch (_) {
    return null;
  }
}
