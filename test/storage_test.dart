import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/progress.dart';
import 'package:geringonca/game/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('várias mudanças viram uma gravação só, meio segundo depois', () async {
    final p = await SharedPreferences.getInstance();
    final s = Store(p);
    final builds = <String, Object?>{'l1': 1};
    s.set('builds', builds);
    builds['l2'] = 2; // muda o mesmo objeto antes de gravar
    s.set('builds', builds);
    expect(p.getString('og-builds'), isNull); // ainda não gravou
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(p.getString('og-builds'), '{"l1":1,"l2":2}');
  });

  test('ler um valor pendente grava antes e devolve o novo', () async {
    final p = await SharedPreferences.getInstance();
    final s = Store(p)..set('snap', false);
    expect(s.get<bool>('snap', true), isFalse);
    expect(p.getString('og-snap'), 'false');
  });

  test('flush grava na hora (app indo para o fundo)', () async {
    final p = await SharedPreferences.getInstance();
    final s = Store(p)..set('cur', 'l7');
    s.flush();
    expect(p.getString('og-cur'), '"l7"');
  });

  test('progresso ganha o número da versão do formato', () async {
    final p = await SharedPreferences.getInstance();
    Store(p);
    expect(p.getString('og-schema'), '$kSaveVersion');
  });

  test(
    'gravar uma chave valiosa guarda a versão anterior como cópia',
    () async {
      final p = await SharedPreferences.getInstance();
      final s = Store(p)..set('done', ['l1']);
      s.flush();
      s
        ..set('done', ['l1', 'l2'])
        ..flush();
      expect(p.getString('og-done'), '["l1","l2"]');
      expect(p.getString('og-done.bak'), '["l1"]');
    },
  );

  test(
    'chave danificada: usa a cópia e guarda o original sem apagar',
    () async {
      SharedPreferences.setMockInitialValues({
        'og-done': '["l1","l2',
        'og-done.bak': '["l1"]',
      });
      final p = await SharedPreferences.getInstance();
      final s = Store(p);
      expect(s.get<List>('done', []), ['l1']);
      expect(s.recovered, {'done'});
      expect(p.getString('og-done.corrupt'), '["l1","l2');
      // a próxima gravação não troca a cópia boa pelo texto danificado
      s
        ..set('done', ['l1', 'l3'])
        ..flush();
      expect(p.getString('og-done.bak'), '["l1"]');
    },
  );

  test('progresso danificado ao abrir: o jogo avisa e segue', () async {
    SharedPreferences.setMockInitialValues({'og-levels': '{quebrado'});
    final p = await SharedPreferences.getInstance();
    final g = GameController(Store(p));
    expect(g.progress.custom, isEmpty);
    expect(g.hint, contains('cópia de segurança'));
    expect(p.getString('og-levels.corrupt'), '{quebrado');
  });

  test('formato de uma versão mais nova do jogo não é rebaixado', () async {
    SharedPreferences.setMockInitialValues({
      'og-schema': '${kSaveVersion + 1}',
    });
    final p = await SharedPreferences.getInstance();
    final s = Store(p);
    expect(s.newerSave, isTrue);
    expect(p.getString('og-schema'), '${kSaveVersion + 1}');
  });

  test('sem armazenamento, nada quebra', () {
    final s = Store(null)..set('x', 1);
    s.flush();
    expect(s.get<int>('x', 5), 5);
  });

  test(
    'duas fases próprias criadas no mesmo instante não dividem o mesmo id',
    () {
      final pr = Progress(Store(null));
      final a = pr.saveLevel(blankLevel()..name = 'A');
      final b = pr.importLevel(blankLevel()..name = 'B');
      final c = pr.saveLevel(blankLevel()..name = 'C');
      expect({a, b, c}, hasLength(3));
      pr.deleteLevel(a);
      expect(pr.custom.map((l) => l.name), ['B', 'C']);
    },
  );

  test('lupa: ligada no canto automático; a escolha fica guardada', () async {
    final p = await SharedPreferences.getInstance();
    final g = GameController(Store(p));
    expect(g.lensOn, isTrue);
    expect(g.lensPos, LensPos.auto);
    g
      ..setLens(false)
      ..setLensPos(LensPos.right);
    g.store.flush();
    final g2 = GameController(Store(p));
    expect(g2.lensOn, isFalse);
    expect(g2.lensPos, LensPos.right);
  });
}
