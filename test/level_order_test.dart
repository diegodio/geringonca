// Ordem das fases desde a 0.40.00: a fase 7 (última sem conta) é o Salto,
// a Descida abre o capítulo Gravidade logo depois da Ladeira, e a Dupla entra
// antes de Túnel e fosso sem travar quem já tinha passado dali.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/progress.dart';
import 'package:geringonca/game/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> get _ids => kBuiltin.map((l) => l.id!).toList();

Future<Progress> _withDone(List<String> done) async {
  SharedPreferences.setMockInitialValues({'og-done': jsonEncode(done)});
  return Progress(Store(await SharedPreferences.getInstance()));
}

void main() {
  test('a parte sem conta termina no Salto, e a Dupla vem antes de Túnel e fosso', () {
    expect(_ids[kGuestLevels - 1], 'l62');
    expect(kBuiltin.take(kChapters.first.$3).map((l) => l.id), isNot(contains('l2')));
    final i = _ids.indexOf('l104');
    expect(_ids[i - 1], 'l24');
    expect(_ids[i + 1], 'l11');
    final gravity = kChapters.take(3).fold(0, (a, c) => a + c.$3);
    expect(_ids.sublist(gravity, gravity + 2), ['l13', 'l2']);
  });

  test('quem já venceu Túnel e fosso não fica travado pela Dupla', () async {
    // venceu tudo até a Escada, menos a Dupla (que não existia) e pulou o Vale
    final upTo = _ids.indexOf('l25');
    final done = _ids.take(upTo + 1).where((id) => id != 'l104' && id != 'l3').toList();
    final pr = await _withDone(done);
    final next = _ids[upTo + 1];
    expect(pr.isUnlocked(next), isTrue);
    expect(pr.isUnlocked('l104'), isTrue); // e a fase nova está aberta para jogar
  });

  test('para quem ainda não passou dali, a Dupla conta como fase por fazer', () async {
    final done = _ids.take(_ids.indexOf('l24') + 1).where((id) => id != 'l3').toList();
    final pr = await _withDone(done);
    expect(pr.isUnlocked('l104'), isTrue);
    expect(pr.isUnlocked('l11'), isFalse); // pulou o Vale; a Dupla seria o segundo pulo
    expect(pr.blocker('l11')!.id, 'l3');
  });
}
