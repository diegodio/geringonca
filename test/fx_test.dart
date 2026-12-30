// Sons e efeitos curtos: batidas da bola, peça posta e confete da vitória.
// São só leitura da física: a mesma engenhoca vence igual com ou sem efeitos.
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/fx.dart';
import 'package:geringonca/game/oficina_game.dart';
import 'package:geringonca/game/storage.dart';

void _frames(GameController g, double seconds) {
  for (var i = 0; i < (seconds * 60).round(); i++) {
    g.tick(1 / 60);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => initializeForge2D());

  test('vitória: som, confete na bola e mesmo tempo de sempre', () {
    final sounds = <(Sfx, double, double)>[];
    final g = GameController(Store(null))
      ..fxOut = ((
        s, {
        required sound,
        required vibe,
        amount = 1,
        volume = .8,
      }) => sounds.add((s, amount, volume)));
    final quiet = GameController(Store(null));
    g.togglePlay();
    quiet.togglePlay();
    _frames(g, 4);
    _frames(quiet, 4);
    expect(g.won, isTrue);
    expect(g.sim!.t, quiet.sim!.t); // efeitos não mudam a física
    expect(
      sounds.map((e) => e.$1),
      anyOf(contains(Sfx.win), contains(Sfx.medal)),
    );
    expect(g.marks.where((m) => m.kind == FxKind.win), hasLength(1));
    expect(sounds.every((e) => e.$3 == g.volume), isTrue);
  });

  test('batida forte da bola vira som com força entre 0,15 e 1', () {
    final sounds = <(Sfx, double)>[];
    // fase Vale: a roda com a bola no eixo desce e sobe, e bate no caminho
    final g = GameController(Store(null))
      ..fxOut = ((
        s, {
        required sound,
        required vibe,
        amount = 1,
        volume = .8,
      }) => sounds.add((s, amount)))
      ..selectLevel('l3')
      ..parts = [Part.wheel('cw', Pt(190, 440), 60)];
    g.togglePlay();
    _frames(g, 6);
    final bumps = sounds.where((e) => e.$1 == Sfx.bump).toList();
    expect(bumps, isNotEmpty);
    expect(bumps.every((e) => e.$2 >= .15 && e.$2 <= 1), isTrue);
  });

  test('as marcas somem sozinhas e ficam no máximo 32', () {
    final g = GameController(Store(null));
    for (var i = 0; i < 40; i++) {
      g.mark(FxKind.place, Pt(100, 100), 20);
    }
    expect(g.marks, hasLength(32));
    expect(g.marks.first.life, lessThan(1));
    expect(reduceMotion, isFalse);
  });

  test('volume fica salvo entre 0 e 1', () {
    final g = GameController(Store(null))..setVolume(1.7);
    expect(g.volume, 1);
    g.setVolume(.3);
    expect(g.volume, .3);
  });
}
