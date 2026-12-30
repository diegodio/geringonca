// O controlador do jogo sem tela: editor, construção, câmera, replay e avisos.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show initializeForge2D;
import 'package:geringonca/core/challenge.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/core/share.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/fx.dart';
import 'package:geringonca/game/progress.dart';
import 'package:geringonca/game/sound/sound_stub.dart' as mute;
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/telemetry.dart';
import 'package:geringonca/ui/platform/link_stub.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void drag(GameController g, Pt a, Pt b) => g
  ..pointerDown(1, a)
  ..pointerMove(1, Pt((a.x + b.x) / 2, (a.y + b.y) / 2))
  ..pointerMove(1, b)
  ..pointerUp(1);

void tapAt(GameController g, Pt p) => g
  ..pointerDown(1, p)
  ..pointerUp(1);

/// Espera a sincronização em andamento antes de largar a conta.
Future<void> leave(World w) async {
  await Future<void>.delayed(const Duration(milliseconds: 20));
  w.a.dispose();
}

/// O servidor muda a conta sem avisar pela lista de mudanças.
class _QuietWorld extends World {
  _QuietWorld() : super(signedIn: false);
  @override
  get changes => const Stream.empty();
}

/// Armazenamento do aparelho que recusa gravar.
class _FullDisk implements SharedPreferences {
  final Future<bool> Function() write;
  _FullDisk(this.write);
  @override
  String? getString(String key) => null;
  @override
  Future<bool> setString(String key, String value) => write();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => initializeForge2D());
  late GameController g;
  setUp(() => g = GameController(Store(null))..viewWidth = kW);
  tearDown(() => g.dispose());

  group('editor', () {
    late Level lv;
    setUp(() {
      g.newLevel();
      lv = g.editLevel!;
    });

    void pick(String kind, [int i = 0]) => g.esel = (kind: kind, i: i);

    test('ferramenta escolhida, dica cortada em 160 letras', () {
      g.setETool('hill');
      expect(g.etoolName, 'hill');
      g.setEditTip('a' * 200);
      expect(lv.tip, hasLength(160));
    });

    test('mudar o orçamento tira o selo de verificada e avisa a tela', () {
      lv.verified = true;
      var told = 0;
      g.addListener(() => told++);
      g.setBudget(r'$90');
      expect((lv.budget, lv.verified, told), (90, false, 1));
    });

    test('metas sugeridas: pede vitória; numa fase salva, vêm do recorde', () {
      g.suggestTargets();
      expect(g.hint, 'Vença a fase no teste para sugerir as metas.');
      g.cancelEdit();
      final own = Level.fromJson(kBuiltin.first.toJson())..id = null;
      final id = g.progress.saveLevel(own);
      g.selectLevel(id);
      g.parts = sampleFor(own, own.ball)!;
      g.togglePlay();
      for (var i = 0; i < 900 && !g.won; i++) {
        g.tick(1 / 60);
      }
      expect(g.won, isTrue);
      final t = g.winInfo!.t;
      g.stop();
      g.editCurrent();
      final best = g.bestForTargets!;
      expect(best.t, closeTo(t, .01));
      expect((best.n, best.c), (6, costOf(sampleFor(own, own.ball)!)));
    });

    test('espelhar leva ímãs e botões para o outro lado', () {
      lv.magnets.add(FixedMag(300, 200, 'N'));
      g.mirrorLevel();
      expect(lv.magnets.single.x, kW - 300);
    });

    test('as duas pontas de uma plataforma esticam; curta demais, volta ao que era', () {
      lv.plats.add(Seg(Pt(500, 200), Pt(600, 200)));
      pick('plat');
      drag(g, Pt(500, 200), Pt(440, 200));
      expect((lv.plats.single.a.x, lv.plats.single.b.x), (440, 600));
      drag(g, Pt(440, 200), Pt(600, 200));
      final back = g.editLevel!.plats.single;
      expect((back.a.x, back.b.x), (440, 600));
      expect((g.hint, g.esel), ('Arraste um pouco mais para desenhar.', (kind: 'plat', i: 0)));
    });

    test('duplicar ímã e botão', () {
      lv.magnets.add(FixedMag(300, 200, 'S'));
      lv.buttons.add(Pt(600, 500));
      pick('magnet');
      g.eDuplicate();
      expect([for (final m in lv.magnets) (m.x, m.y, m.pole)], [(300, 200, 'S'), (320, 220, 'S')]);
      pick('button');
      g.eDuplicate();
      expect([for (final b in lv.buttons) (b.x, b.y)], [(600, 500), (620, 520)]);
    });

    test('ajustes finos de cada tipo', () {
      lv
        ..blocks.add(R(500, 200, 60, 40))
        ..plats.add(Seg(Pt(500, 100), Pt(600, 140)))
        ..magnets.add(FixedMag(300, 200, 'N'))
        ..buttons.add(Pt(600, 500));
      pick('block');
      g
        ..eAdjust('x', 20)
        ..eAdjust('y', -20)
        ..eAdjust('w', 20)
        ..eAdjust('h', -100);
      final b = lv.blocks.single;
      expect((b.x, b.y, b.w, b.h), (520, 180, 80, 20), reason: 'o tamanho mínimo é 20');
      pick('plat');
      g
        ..eAdjust('x', 20)
        ..eAdjust('y', 20);
      final p = lv.plats.single;
      expect((p.a.x, p.a.y, p.b.x, p.b.y), (520, 120, 620, 160));
      pick('magnet');
      g
        ..eAdjust('x', 5)
        ..eAdjust('y', 5);
      expect((lv.magnets.single.x, lv.magnets.single.y), (305, 205));
      pick('button');
      g
        ..eAdjust('x', -5)
        ..eAdjust('y', -5);
      expect((lv.buttons.single.x, lv.buttons.single.y), (595, 495));
    });

    test('bola, área de construção e meta: um toque ou um retângulo', () {
      g.setETool('ball');
      tapAt(g, Pt(203, 398));
      expect((lv.ball.x, lv.ball.y), (200, 400));
      g.setETool('zone');
      drag(g, Pt(100, 100), Pt(300, 300));
      expect((lv.zone.x, lv.zone.y, lv.zone.w, lv.zone.h), (100, 100, 200, 200));
      g.setETool('goal');
      drag(g, Pt(700, 100), Pt(800, 200));
      expect((lv.goal.x, lv.goal.y, lv.goal.w, lv.goal.h), (700, 100, 100, 100));
      expect(g.canEditUndo, isTrue);
    });
  });

  group('construção', () {
    setUp(() => g.clear());

    test('encaixe liga e desliga, com aviso', () {
      g.toggleSnap();
      expect(g.hint, startsWith('Encaixe desligado'));
      g.toggleSnap();
      expect(g.snapOn, true);
      expect(g.hint, startsWith('Encaixe ligado'));
    });

    test('exemplo recusado: peça não permitida ou sem espaço', () {
      final lv = g.level;
      final allowed = lv.allowed;
      lv.allowed = ['wheel'];
      g.loadSample();
      expect(g.hint, 'O exemplo usa peças que esta fase não permite.');
      lv.allowed = allowed;
      g.ball0 = Pt(45, 440);
      g.loadSample();
      expect(g.hint, 'O exemplo não cabe na área de construção nesta posição da bola.');
      expect(g.parts, isEmpty);
    });

    test('ímã entra com um toque; perto da borda é recusado', () {
      g.setTool('magN');
      tapAt(g, Pt(100, 350));
      expect((g.parts.single.t, g.parts.single.k), ('mag', 'N'));
      tapAt(g, Pt(45, 300));
      expect((g.parts.length, g.hint), (1, 'A peça precisa caber inteira na área verde.'));
      // a barra encaixa no centro do ímã
      g.setTool('rod');
      drag(g, Pt(106, 345), Pt(200, 320));
      expect(g.parts.last.a!.key, Pt(100, 350).key);
    });

    test('duplicar sem espaço e girar sem poder', () {
      g.setTool('select');
      g.rotateSel(15);
      expect(g.hint, 'Selecione peças para girar.');
      final z = g.level.zone;
      final wide = Part.rod('solid', Pt(z.x, z.y + 20), Pt(z.x + z.w, z.y + 20));
      final tall = Part.rod('solid', Pt(z.x + 5, z.y), Pt(z.x + 5, z.y + z.h));
      g
        ..parts = [wide, tall]
        ..sel = {wide, tall}
        ..duplicateSel();
      expect(g.hint, startsWith('Não há espaço na área verde para a cópia.'));
      // girando, a barra cruzaria a outra
      final a = Part.rod('solid', Pt(80, 330), Pt(180, 330)), b = Part.rod('solid', Pt(130, 300), Pt(200, 300));
      g
        ..parts = [a, b]
        ..sel = {a}
        ..rotateSel(-45);
      expect(g.hint, startsWith('A barra não pode cruzar outra peça'));
      expect((a.a!.x, a.a!.y), (80, 330), reason: 'a seleção fica onde estava');
    });

    test('seleção: tocar em peça e bola soma, tocar de novo tira, arrastar move a barra', () {
      final rod = Part.rod('solid', Pt(80, 300), Pt(180, 300));
      g
        ..parts = [rod]
        ..setTool('select');
      expect(g.selText, 'Nada selecionado');
      tapAt(g, Pt(130, 300));
      tapAt(g, g.ball0);
      expect(g.sel, {rod});
      expect(g.selBall, isTrue);
      tapAt(g, g.ball0);
      expect(g.selBall, isFalse);
      drag(g, Pt(130, 300), Pt(130, 340));
      expect(rod.a!.y, 340);
      final undo = g.canUndo;
      tapAt(g, Pt(130, 340));
      expect((g.sel.isEmpty, g.canUndo), (true, undo), reason: 'só tocar não cria passo de desfazer');
    });

    test('arraste que deixa a barra cruzada volta atrás', () {
      final a = Part.rod('solid', Pt(80, 300), Pt(80, 340)), b = Part.rod('solid', Pt(130, 280), Pt(130, 380));
      g
        ..parts = [a, b]
        ..setTool('move');
      drag(g, Pt(80, 340), Pt(180, 340));
      expect((a.b!.x, a.b!.y), (80, 340));
      g.undo();
      expect(g.canUndo, isFalse, reason: 'só havia o passo de limpar a bancada');
      expect(g.hint, startsWith('A barra não pode cruzar outra peça'));
    });

    test('mudança que deixa peça fora da área verde é recusada', () {
      final z = g.level.zone;
      final w = Part.wheel('free', Pt(z.x + 60, z.y + 60), 58), rod = Part.rod('solid', Pt(z.x + 200, z.y + 20), Pt(z.x + 60, z.y + 60));
      g
        ..parts = [w, rod]
        ..sel = {w, rod}
        ..rotateSel(30);
      expect(g.hint, 'A peça precisa caber inteira na área verde.');
      expect((w.c!.x, w.c!.y), (z.x + 60, z.y + 60));
    });

    test('roda em cima de uma barra solta é recusada', () {
      g
        ..parts = [Part.rod('solid', Pt(80, 350), Pt(200, 350))]
        ..setTool('free')
        ..snapOn = false;
      tapAt(g, Pt(140, 360));
      expect(g.parts, hasLength(1));
      expect(g.hint, startsWith('A barra não pode cruzar outra peça'));
    });
  });

  test('câmera: zoom no ponto, área de construção, tudo e modo mão', () {
    final before = g.toWorld(Pt(200, 300));
    g.zoomAt(Pt(200, 300), 2);
    final after = g.toWorld(Pt(200, 300));
    expect(g.cam.z, 2);
    expect(dist(before, after), lessThan(1e-9));
    g.togglePan();
    final x = g.cam.x;
    drag(g, Pt(300, 300), Pt(200, 300));
    expect((g.cam.x, g.action), (x + 50, null));
    g.togglePan();
    g.zoomFit();
    expect((g.cam.z, g.cam.x, g.cam.y), (1, 0, 0));
    g.zoomZone();
    final z = g.level.zone, c = g.toWorld(Pt(kW / 2, kH / 2));
    expect(g.cam.z, greaterThan(1.5));
    expect(z.contains(c), isTrue);
  });

  group('rodar', () {
    test('peça fora da área ou barra cruzada não deixam rodar', () {
      g.parts = [Part.wheel('free', Pt(600, 300), 28)];
      g.togglePlay();
      expect(g.mode, Mode.build);
      expect(g.hint, startsWith('Há peças saindo da área verde'));
      g.parts = [Part.rod('solid', Pt(80, 300), Pt(180, 300)), Part.rod('solid', Pt(130, 280), Pt(130, 380))];
      g.togglePlay();
      expect(g.mode, Mode.build);
      expect(g.hint, startsWith('Há barras cruzando peças'));
    });

    test('roda com motor e centro solto avisa', () {
      g.parts = [Part.wheel('cw', Pt(80, 350), 28)];
      g.togglePlay();
      expect(g.hint, startsWith('Rodando. Uma roda com motor está com o centro solto'));
    });

    test('ver a melhor solução repete a vitória, e "de novo" também', () {
      g.replay();
      expect(g.mode, Mode.build, reason: 'ainda não há solução guardada');
      g.loadSample();
      g.togglePlay();
      for (var i = 0; i < 900 && !g.won; i++) {
        g.tick(1 / 60);
      }
      final t = g.winInfo!.t;
      g.stop();
      g.replay();
      expect(g.replaying, true);
      expect(g.hint, startsWith('Replay da melhor solução'));
      for (var i = 0; i < 900 && !g.won; i++) {
        g.tick(1 / 60);
      }
      expect(g.winInfo!.t, t);
      g.retry();
      expect((g.replaying, g.won), (true, false));
    });
  });

  group('controlador', () {
    test('ligar som e vibração dá um toque de amostra', () {
      final out = <Sfx>[];
      g.fxOut = (s, {required sound, required vibe, amount = 1, volume = .8}) => out.add(s);
      g
        ..setSound(false)
        ..setSound(true)
        ..setVibe(false)
        ..setVibe(true);
      expect(out, [Sfx.tap, Sfx.tap]);
    });

    test('código da engenhoca atual abre igual', () {
      g.loadSample();
      final o = decodeShare(g.currentCode());
      expect((o['ref'], (o['parts'] as List).length), ('l1', g.parts.length));
    });

    test('código de fase que pede conta fica guardado', () async {
      final w = World(signedIn: false);
      final far = kBuiltin[kGuestLevels + 2];
      expect(w.g.importCode(encodeShare(far, [Part.wheel('free', Pt(far.zone.x + 40, far.zone.y + 40), 20)], far.ball)), isFalse);
      expect(w.g.hint, contains('Entre na sua conta para jogar esta fase.'));
      expect(w.g.progress.savedParts(far.id!), hasLength(1));
      await leave(w);
    });

    test('desafio sem nome', () {
      expect(g.challengeText(const Challenge('l1', 3.21, '')), 'Desafio: chegue à meta em menos de 3,21 s.');
    });

    test('trocar a solução sem servidor explica o erro', () async {
      final w = World();
      w.publishAs(biaId, 'x1', 'Rampa');
      w.g.playCommunity(w.byId('x1'));
      w.g.solutionChoice = (levelId: 'nada', t: 3, parts: const [], ball: Pt(1, 1), current: (t: 2, n: 1, c: 5));
      w.offline = true;
      await w.g.useThisSolution();
      expect(w.g.hint, startsWith('Sem conexão com o servidor.'));
      expect(w.g.solutionChoice, isNotNull, reason: 'a pessoa pode tentar de novo');
      w.offline = false;
      await leave(w);
    });

    test('fechar o jogo no meio de uma tentativa solta a simulação', () {
      final other = GameController(Store(null))
        ..loadSample()
        ..togglePlay();
      expect(other.sim, isNotNull);
      other.dispose();
      expect(() => other.addListener(() {}), throwsFlutterError);
    });

    test('progresso: todas as fases, salvar por cima e importar repetida', () {
      final p = g.progress;
      final id = p.saveLevel(blankLevel()..name = 'A');
      p.saveLevel(p.find(id)!.copy()..name = 'B');
      expect(p.custom.map((l) => l.name), ['B']);
      expect(p.allLevels, hasLength(kBuiltin.length + 1));
      expect(p.importLevel(p.find(id)!.copy()), id, reason: 'fase igual não vira cópia');
      expect(p.custom, hasLength(1));
    });

    test('tutorial religa o encaixe', () {
      g
        ..toggleSnap()
        ..startTutorial();
      expect(g.snapOn, isTrue);
    });
  });

  test('conta: entrar aparece mesmo se o servidor não avisar', () async {
    final w = _QuietWorld();
    await w.a.signIn('ana@x.com', 'segredo');
    expect(w.a.user?.id, anaId);
    w.offline = true;
    final r = await w.a.remixes('abc123');
    expect(r.levels, isEmpty);
    expect(r.error, startsWith('Sem conexão'));
    w.offline = false;
    await leave(w);
  });

  test('25 eventos seguidos são enviados na hora', () async {
    final w = World();
    final t = Telemetry(w, w.g.store, version: '1', platform: 'teste', delay: const Duration(days: 1));
    for (var i = 0; i < 24; i++) {
      t.event('e$i');
    }
    await Future<void>.delayed(Duration.zero);
    final n = w.events.length;
    t.event('e24');
    await Future<void>.delayed(Duration.zero);
    expect((n, w.events.length), (0, 25));
    await leave(w);
  });

  test('vibração: cada som tem a sua; batida da bola não vibra', () async {
    final calls = <Object?>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') calls.add(c.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    for (final s in Sfx.values) {
      playFx(s, sound: true, vibe: true);
    }
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(Sfx.values.length - 1));
    expect(calls, contains(null), reason: 'a vitória usa a vibração longa');
    playFx(Sfx.win, sound: false, vibe: false);
    expect(calls, hasLength(Sfx.values.length - 1));
  });

  group('armazenamento', () {
    test('gravação recusada ou com erro avisa uma vez só', () async {
      for (final write in <Future<bool> Function()>[
        () async => false,
        () async => throw StateError('cheio'),
        () => throw StateError('bloqueado'),
      ]) {
        var told = 0;
        final s = Store(_FullDisk(write))..onWriteError = () => told++;
        await Future<void>.delayed(Duration.zero);
        s.writeFailed = false;
        told = 0;
        s
          ..set('a', 1)
          ..set('b', 2)
          ..flush();
        await Future<void>.delayed(Duration.zero);
        expect((told, s.writeFailed), (1, true));
      }
    });

    test('sem armazenamento no aparelho, abre sem salvar', () async {
      // nos testes não há o plugin: pedir o armazenamento falha
      final s = await Store.open();
      s
        ..set('a', 1)
        ..flush();
      expect(s.get('a', 0), 0);
    });

    test('progresso de um formato antigo sobe para o atual', () async {
      SharedPreferences.setMockInitialValues({'og-schema': '0', 'og-sound': 'false'});
      final s = await Store.open();
      expect(s.newerSave, isFalse);
      expect((await SharedPreferences.getInstance()).getString('og-schema'), '$kSaveVersion');
      expect(s.get('sound', true), isFalse);
    });
  });

  test('números em texto, peças e metas vão e voltam do JSON', () {
    expect(Pt.fromJson({'x': '12.5', 'y': '3'})!.x, 12.5);
    expect(Pt.fromJson({'x': 'abc', 'y': 3}), isNull);
    final m = Part.fromJson(Part.mag('S', Pt(10, 20)).toJson())!;
    expect((m.t, m.k, m.c!.x), ('mag', 'S', 10));
    final t = Targets(t: 1, n: 2, c: 3), u = t.copy()..t = 9;
    expect((t.t, u.t, u.n, u.c), (1, 9, 2, 3));
    final lv = Level.fromJson({
      ...blankLevel().toJson(),
      'magnets': [
        {'x': 10, 'y': 20, 'pole': 'S'},
        'lixo',
      ],
    });
    expect([for (final f in lv.magnets) (f.x, f.y, f.pole)], [(10, 20, 'S')]);
  });

  test('fora do navegador: links lidos uma vez e som mudo', () async {
    fakeBrowser = FakeBrowser()..page = 'https://jogo/';
    expect((takeLinkCode(), takeProfileTag(), takeLevelCode(), takeChallengeCode()), (null, null, null, null));
    expect(pageUrl(), 'https://jogo/');
    expect((await systemShare('u', 't'), await shareImage(Uint8List(0), 'n', 't')), (false, false));
    expect((canFullscreen(), isFullscreen()), (false, false));
    mute.setVolume(1);
    mute.play('tap');
  });
}
