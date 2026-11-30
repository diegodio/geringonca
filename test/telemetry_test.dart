// Métricas de uso e registro de erros: anônimos, em lotes, e desligáveis.
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/telemetry.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeBackend;

void main() {
  setUpAll(() async => initializeForge2D());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Telemetry make(FakeBackend fb, Store st) => Telemetry(fb, st, version: '0.0.0', platform: 'teste', delay: Duration.zero);

  test('eventos vão juntos, com o código aleatório do aparelho e sem dados pessoais', () async {
    final fb = FakeBackend();
    final st = Store(await SharedPreferences.getInstance());
    final t = make(fb, st)
      ..event('abrir')
      ..event('rodar', level: 'l1', props: {'n': 3});
    await t.flush();
    expect(fb.events.map((e) => e['name']), ['abrir', 'rodar']);
    expect(fb.events.last['level'], 'l1');
    expect(fb.events.last['props'], {'n': 3});
    final device = fb.events.first['device'] as String;
    expect(device, matches(RegExp(r'^[0-9a-f]{16}$')));
    expect(fb.events.every((e) => !e.containsKey('email') && !e.containsKey('user')), isTrue);
    // o mesmo aparelho guarda o mesmo código
    st.flush();
    expect(make(fb, Store(await SharedPreferences.getInstance())).device, device);
  });

  test('desligado nas Opções, nada sai; sem internet, o lote se perde sem quebrar nada', () async {
    final fb = FakeBackend();
    final t = make(fb, Store(null))..setEnabled(false);
    t.event('abrir');
    await t.flush();
    expect(fb.events, isEmpty);
    t.setEnabled(true);
    fb.offline = true;
    t.event('abrir');
    await t.flush(); // não lança
    expect(fb.events, isEmpty);
  });

  test('erros: cada mensagem uma vez só, e no máximo 20 por vez que o jogo abre', () async {
    final fb = FakeBackend();
    final t = make(fb, Store(null));
    for (var i = 0; i < 5; i++) {
      t.error(StateError('igual'), StackTrace.current, context: 'teste');
    }
    for (var i = 0; i < 40; i++) {
      t.error(StateError('erro $i'), null);
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(fb.errors.where((e) => (e['message'] as String).contains('igual')), hasLength(1));
    expect(fb.errors, hasLength(20));
    expect(fb.errors.first['context'], 'teste');
  });

  test('o jogo anota rodar e vencer, com tempo, peças, custo e tentativas', () async {
    final fb = FakeBackend();
    final g = GameController(Store(null));
    final t = make(fb, Store(null));
    g.trackOut = t.event;
    g.parts = [Part.wheel('cw', g.ball0.copy(), 60)];
    g.togglePlay();
    for (var i = 0; i < 600 && !g.won; i++) {
      g.tick(1 / 60);
    }
    await t.flush();
    final names = fb.events.map((e) => e['name']).toList();
    expect(names, containsAllInOrder(['rodar', 'vitoria']));
    final win = fb.events.firstWhere((e) => e['name'] == 'vitoria');
    expect(win['level'], 'l1');
    expect((win['props'] as Map).keys, containsAll(['t', 'n', 'c', 'tent']));
  });
}
