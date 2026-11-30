// Conta e nuvem sem internet: um servidor falso, em memória, no lugar do Supabase.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/progress.dart';
import 'package:geringonca/game/progress_sync.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:geringonca/ui/metrics_page.dart';

class FakeBackend implements Backend {
  final _ctl = StreamController<({AccountUser? user, bool recovery})>.broadcast();
  final Map<String, ({String password, String name})> accounts = {};
  final Map<String, Map<String, dynamic>> progressOf = {};
  final Map<String, Map<String, RemoteLevel>> levelsOf = {};
  bool confirmEmail = false, offline = false;
  int _ids = 0;

  @override
  AccountUser? user;

  @override
  Stream<({AccountUser? user, bool recovery})> get changes => _ctl.stream;

  void _check() {
    if (offline) throw const BackendError('Sem conexão com o servidor. Confira a internet e tente de novo.');
  }

  @override
  Future<bool> signUp(String email, String password, String name) async {
    _check();
    if (accounts.containsKey(email)) throw const BackendError('Já existe uma conta com esse e-mail.');
    accounts[email] = (password: password, name: name);
    if (confirmEmail) return false;
    user = AccountUser('u-$email', email, name);
    _ctl.add((user: user, recovery: false));
    return true;
  }

  @override
  Future<void> signIn(String email, String password) async {
    _check();
    final a = accounts[email];
    if (a == null || a.password != password) throw const BackendError('E-mail ou senha incorretos.');
    user = AccountUser('u-$email', email, a.name);
    _ctl.add((user: user, recovery: false));
  }

  /// Conta Google que o "Google" deste teste devolve.
  ({String email, String name})? google;

  @override
  Future<void> signInWithGoogle() async {
    _check();
    final g = google;
    if (g == null) throw const BackendError('Login com o Google cancelado.');
    user = AccountUser('u-${g.email}', g.email, g.name);
    _ctl.add((user: user, recovery: false));
  }

  @override
  Future<void> signOut() async {
    user = null;
    _ctl.add((user: null, recovery: false));
  }

  @override
  Future<void> sendPasswordReset(String email) async => _check();
  @override
  Future<void> setNewPassword(String password) async => _check();

  @override
  Future<Map<String, dynamic>?> loadProgress() async {
    _check();
    return progressOf[user!.id];
  }

  @override
  Future<void> saveProgress(Map<String, dynamic> data) async {
    _check();
    progressOf[user!.id] = Map.of(data);
  }

  @override
  Future<List<RemoteLevel>> loadLevels() async {
    _check();
    return (levelsOf[user!.id] ?? {}).values.toList();
  }

  @override
  Future<String> saveLevel(String? id, String name, Map<String, dynamic> data, bool verified) async {
    _check();
    final mine = levelsOf.putIfAbsent(user!.id, () => {});
    final rid = id != null && mine.containsKey(id) ? id : 'lv${++_ids}';
    mine[rid] = (id: rid, data: data, verified: verified);
    return rid;
  }

  @override
  Future<void> deleteLevel(String id) async {
    _check();
    levelsOf[user!.id]?.remove(id);
  }

  final Set<String> admins = {};
  @override
  Future<bool> isAdmin() async {
    _check();
    return user != null && admins.contains(user!.id);
  }

  @override
  Future<Map<String, dynamic>> metrics(int days) async {
    _check();
    if (!admins.contains(user?.id)) throw const BackendError('sem permissão');
    return {
      'aparelhos': 42,
      'aberturas': 97,
      'vitorias': 310,
      'contas': 5,
      'publicadas': 2,
      'joinhas': 7,
      'por_dia': [
        for (var i = 1; i <= 14; i++) {'dia': '2026-11-${i.toString().padLeft(2, '0')}', 'aparelhos': i * 3 % 17 + 1, 'aberturas': i * 5, 'vitorias': i * 9},
      ],
      'fases': [
        {'fase': 'l1', 'rodaram': 40, 'venceram': 38, 'tentativas': 1.6, 'tempo': 3.2},
        {'fase': 'l8', 'rodaram': 30, 'venceram': 12, 'tentativas': 4.1, 'tempo': 5.07},
        {'fase': 'pabc', 'rodaram': 3, 'venceram': 1, 'tentativas': null, 'tempo': null},
      ],
      'tutorial': [for (var p = 0; p < 8; p++) {'passo': p, 'aparelhos': 40 - p * 4}],
      'tutorial_fim': 9,
      'tutorial_pulado': 6,
      'eventos': {'abrir': 97, 'rodar': 800, 'vitoria': 310},
      'erros': [
        {'msg': 'Null check operator used on a null value', 'vezes': 3, 'aparelhos': 2, 'ultimo': '2026-11-29T21:10:03.123+00:00', 'versao': '0.31.00'},
      ],
    };
  }

  final List<Map<String, dynamic>> events = [], errors = [];
  @override
  Future<void> sendEvents(List<Map<String, dynamic>> rows) async {
    _check();
    events.addAll(rows);
  }

  @override
  Future<void> sendError(Map<String, dynamic> row) async {
    _check();
    errors.add(row);
  }

  // comunidade: fases públicas (id -> autor) e joinhas (id -> quem deu)
  final Map<String, String> public = {};
  final Map<String, Set<String>> likesOf = {};

  RemoteLevel? _find(String id) {
    for (final m in levelsOf.values) {
      if (m.containsKey(id)) return m[id];
    }
    return null;
  }

  @override
  Future<void> setPublic(String id, bool on, String author) async {
    _check();
    if (!(levelsOf[user!.id]?.containsKey(id) ?? false)) throw const BackendError('fase de outra pessoa');
    on ? public[id] = author : public.remove(id);
  }

  @override
  Future<List<CommunityLevel>> loadCommunity({bool recent = false}) async {
    _check();
    final out = [
      for (final MapEntry(key: id, value: author) in public.entries)
        (id: id, name: (_find(id)!.data['name'] ?? '') as String, author: author, likes: likesOf[id]?.length ?? 0, data: _find(id)!.data),
    ];
    if (!recent) out.sort((a, b) => b.likes.compareTo(a.likes));
    return out;
  }

  @override
  Future<Set<String>> myLikes() async {
    _check();
    return {for (final e in likesOf.entries) if (e.value.contains(user!.id)) e.key};
  }

  @override
  Future<void> like(String id, bool on) async {
    _check();
    if (!public.containsKey(id)) throw const BackendError('fase não publicada');
    final s = likesOf.putIfAbsent(id, () => {});
    on ? s.add(user!.id) : s.remove(user!.id);
  }
}

/// Espera as tarefas pendentes (sincronizações) terminarem.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  group('juntar o progresso de dois aparelhos', () {
    test('fica o melhor de cada lado', () {
      final a = {
        'done': ['l1', 'l8'],
        'medals': {
          'l1': {'t': true, 'n': false},
        },
        'recs': {
          'l1': {'t': 2.5, 'n': 3, 'c': 50},
        },
        'bests': {
          'l1': {'time': 2.5},
        },
        'badges': {
          'l1': ['first'],
        },
        'tries': {'l1': 4},
      };
      final b = {
        'done': ['l1', 'l14'],
        'medals': {
          'l1': {'n': true},
          'l14': {'c': true},
        },
        'recs': {
          'l1': {'t': 3.0, 'n': 1},
        },
        'bests': {
          'l1': {'time': 1.9},
        },
        'badges': {
          'l1': ['norod'],
        },
        'tries': {'l1': 2, 'l14': 7},
      };
      final m = mergeProgress(a, b);
      expect(m['done'], ['l1', 'l14', 'l8']);
      expect(m['medals']['l1'], {'t': true, 'n': true});
      expect(m['medals']['l14'], {'c': true});
      expect(m['recs']['l1'], {'t': 2.5, 'n': 1, 'c': 50});
      expect(m['bests']['l1']['time'], 1.9);
      expect((m['badges']['l1'] as List).toSet(), {'first', 'norod'});
      expect(m['tries'], {'l1': 4, 'l14': 7});
    });
  });

  group('conta', () {
    test('sem servidor: sem conta e sem limite de fases', () {
      final g = GameController(Store(null));
      final a = Account(null, g.progress);
      expect(a.enabled, isFalse);
      expect(g.progress.needsAccount(kBuiltin.last.id!), isFalse);
    });

    test('sem conta, só as 7 primeiras fases; ao entrar, todas', () async {
      final g = GameController(Store(null));
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      final a = Account(fb, g.progress, pushDelay: Duration.zero)..addListener(g.refresh);
      expect(g.progress.needsAccount(kBuiltin[kGuestLevels - 1].id!), isFalse);
      expect(g.progress.needsAccount(kBuiltin[kGuestLevels].id!), isTrue);
      expect(g.progress.isUnlocked(kBuiltin[kGuestLevels].id!), isFalse);
      g.chooseLevel(kBuiltin[kGuestLevels].id!);
      expect(g.level.id, isNot(kBuiltin[kGuestLevels].id));
      expect(g.hint, contains('conta'));

      expect(await a.signIn('ana@x.com', 'errada'), contains('incorretos'));
      expect(a.signedIn, isFalse);
      expect(await a.signIn('ana@x.com', 'segredo'), isNull);
      await settle();
      expect(a.signedIn, isTrue);
      expect(g.progress.needsAccount(kBuiltin[kGuestLevels].id!), isFalse);

      await a.signOut();
      expect(g.progress.needsAccount(kBuiltin[kGuestLevels].id!), isTrue);
    });

    test('entrar com o Google libera as fases e junta o progresso com a nuvem', () async {
      final fb = FakeBackend()..google = (email: 'ana@gmail.com', name: 'Ana Souza');
      fb.progressOf['u-ana@gmail.com'] = {
        'done': ['l8'],
      };
      final g = GameController(Store(null));
      g.progress.recordWin(kBuiltin.first, 2, sampleFor(kBuiltin.first, kBuiltin.first.ball)!, kBuiltin.first.ball);
      final a = Account(fb, g.progress, pushDelay: Duration.zero)..addListener(g.refresh);
      expect(g.progress.needsAccount(kBuiltin[kGuestLevels].id!), isTrue);
      expect(await a.signInWithGoogle(), isNull);
      await settle();
      expect(a.signedIn, isTrue);
      expect(a.user!.name, 'Ana Souza');
      expect(g.progress.needsAccount(kBuiltin[kGuestLevels].id!), isFalse);
      expect(g.progress.isDone('l8'), isTrue, reason: 'veio da nuvem');
      expect((fb.progressOf['u-ana@gmail.com']!['done'] as List).toSet(), {'l1', 'l8'}, reason: 'foi para a nuvem');
    });

    test('login com o Google cancelado ou sem internet avisa e continua sem conta', () async {
      final g = GameController(Store(null));
      final fb = FakeBackend();
      final a = Account(fb, g.progress);
      expect(await a.signInWithGoogle(), contains('cancelado'));
      fb
        ..google = (email: 'ana@gmail.com', name: 'Ana')
        ..offline = true;
      expect(await a.signInWithGoogle(), contains('internet'));
      expect(a.signedIn, isFalse);
    });

    test('criar conta com confirmação por e-mail não entra ainda', () async {
      final g = GameController(Store(null));
      final fb = FakeBackend()..confirmEmail = true;
      final a = Account(fb, g.progress);
      final r = await a.signUp('bia@x.com', 'segredo', 'Bia');
      expect(r.error, isNull);
      expect(r.needsConfirm, isTrue);
      expect(a.signedIn, isFalse);
    });

    test('ao entrar, o progresso deste aparelho e o da nuvem se juntam', () async {
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      fb.progressOf['u-ana@x.com'] = {
        'done': ['l8'],
      };
      final g = GameController(Store(null));
      g.progress.recordWin(kBuiltin.first, 2, sampleFor(kBuiltin.first, kBuiltin.first.ball)!, kBuiltin.first.ball);
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      expect(g.progress.isDone('l1'), isTrue);
      expect(g.progress.isDone('l8'), isTrue, reason: 'veio da nuvem');
      expect((fb.progressOf['u-ana@x.com']!['done'] as List).toSet(), {'l1', 'l8'}, reason: 'foi para a nuvem');
      expect(a.syncError, isNull);
    });

    test('fases próprias vão para a nuvem, voltam em outro aparelho e somem juntas', () async {
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      // aparelho 1: cria uma fase e entra
      final g1 = GameController(Store(null));
      final id = g1.progress.saveLevel(blankLevel()..name = 'Minha');
      final a1 = Account(fb, g1.progress, pushDelay: Duration.zero);
      await a1.signIn('ana@x.com', 'segredo');
      await settle();
      expect(fb.levelsOf['u-ana@x.com'], hasLength(1));
      // aparelho 2: entra e recebe a fase
      fb.user = null;
      final g2 = GameController(Store(null));
      final a2 = Account(fb, g2.progress, pushDelay: Duration.zero);
      await a2.signIn('ana@x.com', 'segredo');
      await settle();
      expect(g2.progress.custom.map((l) => l.name), ['Minha']);
      // aparelho 1 apaga: some da nuvem
      g1.progress.deleteLevel(id);
      await settle();
      await a1.push();
      expect(fb.levelsOf['u-ana@x.com'], isEmpty);
    });

    test('sem internet, o jogo segue e avisa', () async {
      final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana');
      final g = GameController(Store(null));
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      fb.offline = true;
      await a.push();
      expect(a.syncError, isNotNull);
      g.progress.addTry('l1'); // continua gravando no aparelho
      expect(g.progress.triesOf('l1'), 1);
    });
  });

  testWidgets('tela da conta: botão do Google entra e mostra a conta', (t) async {
    final g = GameController(Store(null));
    final fb = FakeBackend()..google = (email: 'ana@gmail.com', name: 'Ana Souza');
    final a = Account(fb, g.progress, pushDelay: Duration.zero);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AccountPanel(account: a, c: Palette.light)))));
    expect(find.text('Esqueci minha senha'), findsNothing, reason: 'por enquanto, só o Google');
    await t.tap(find.text('CONTINUAR COM O GOOGLE'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(a.signedIn, isTrue);
    expect(find.text('CONTINUAR COM O GOOGLE'), findsNothing);
    expect(find.textContaining('Ana Souza'), findsWidgets);
  });

  group('comunidade', () {
    test('publicar, outra pessoa jogar e dar joinha', () async {
      final fb = FakeBackend()
        ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
        ..accounts['bia@x.com'] = (password: 'segredo', name: 'Bia');
      // Ana cria, vence e publica
      final g1 = GameController(Store(null));
      final a1 = Account(fb, g1.progress, pushDelay: Duration.zero);
      await a1.signIn('ana@x.com', 'segredo');
      await settle();
      final id = g1.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g1.progress.markVerified(id);
      expect(await a1.publish(id, true), isNull);
      expect(g1.progress.isPublished(id), isTrue);
      // Bia, sem conta, não vê a comunidade
      fb.user = null;
      final g2 = GameController(Store(null));
      final a2 = Account(fb, g2.progress, pushDelay: Duration.zero);
      expect((await a2.community()).error, contains('Entre'));
      // ao entrar, vê a fase da Ana, joga e dá joinha
      await a2.signIn('bia@x.com', 'segredo');
      await settle();
      final list = (await a2.community()).levels;
      expect(list.map((l) => (l.name, l.author)), [('Rampa da Ana', 'Ana')]);
      final lid = g2.playCommunity(list.first);
      expect(g2.level.id, lid);
      expect(g2.progress.isCommunity(lid), isTrue);
      expect(g2.progress.custom, isEmpty, reason: 'fase de outra pessoa não vira "Minhas fases"');
      expect(await a2.like(list.first.id, true), isNull);
      expect((await a2.community()).levels.first.likes, 1);
      expect(a2.liked, contains(list.first.id));
      // tirar o joinha
      expect(await a2.like(list.first.id, false), isNull);
      expect((await a2.community()).levels.first.likes, 0);
      // Ana tira da comunidade
      fb.user = AccountUser('u-ana@x.com', 'ana@x.com', 'Ana');
      expect(await a1.publish(id, false), isNull);
      fb.user = AccountUser('u-bia@x.com', 'bia@x.com', 'Bia');
      expect((await a2.community()).levels, isEmpty);
    });
  });

  testWidgets('página da comunidade: lista, joinha e abrir a fase', (t) async {
    final fb = FakeBackend()
      ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
      ..accounts['bia@x.com'] = (password: 'segredo', name: 'Bia');
    final g1 = GameController(Store(null));
    final a1 = Account(fb, g1.progress, pushDelay: Duration.zero);
    await t.runAsync(() async {
      await a1.signIn('ana@x.com', 'segredo');
      await settle();
      final id = g1.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g1.progress.markVerified(id);
      await a1.publish(id, true);
      fb.user = null;
    });
    final g = GameController(Store(null));
    final a = Account(fb, g.progress, pushDelay: Duration.zero)..addListener(g.refresh);
    g.account = a;
    await t.runAsync(() async {
      await a.signIn('bia@x.com', 'segredo');
      await settle();
    });
    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g)));
    await t.runAsync(() => settle());
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Rampa da Ana'), findsOneWidget);
    expect(find.text('por Ana'), findsOneWidget);
    await t.tap(find.byIcon(Icons.thumb_up_outlined));
    await t.runAsync(() => settle());
    await t.pump();
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await t.tap(find.text('Rampa da Ana'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(g.progress.isCommunity(g.level.id), isTrue);
    expect(g.level.name, 'Rampa da Ana');
  });

  group('métricas para quem administra', () {
    test('só a conta admin vê; as outras não, nem chamando direto', () async {
      final fb = FakeBackend()
        ..accounts['dono@x.com'] = (password: 'segredo', name: 'Dono')
        ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
        ..admins.add('u-dono@x.com');
      final g = GameController(Store(null));
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      await a.signIn('ana@x.com', 'segredo');
      await settle();
      expect(a.admin, isFalse);
      expect((await a.metrics(14)).error, isNotNull);
      await a.signOut();
      await a.signIn('dono@x.com', 'segredo');
      await settle();
      expect(a.admin, isTrue);
      expect((await a.metrics(14)).data, isNotNull);
      await a.signOut();
      expect(a.admin, isFalse);
    });
  });

  testWidgets('painel de métricas mostra os totais, as fases e os erros', (t) async {
    final fb = FakeBackend()
      ..accounts['dono@x.com'] = (password: 'segredo', name: 'Dono')
      ..admins.add('u-dono@x.com');
    final g = GameController(Store(null));
    final a = Account(fb, g.progress, pushDelay: Duration.zero);
    g.account = a;
    await t.runAsync(() async {
      await a.signIn('dono@x.com', 'segredo');
      await settle();
    });
    t.view
      ..physicalSize = const Size(412, 2400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: MetricsPage(g: g)));
    await t.runAsync(() => settle());
    await t.pump();
    expect(find.text('Métricas'), findsOneWidget);
    expect(find.text('JOGADORES'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('01 Primeiros passos'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget, reason: '12 de 30 venceram a fase 8');
    expect(find.textContaining('Null check'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('o ícone das métricas só aparece para a conta admin', (t) async {
    final fb = FakeBackend()
      ..accounts['dono@x.com'] = (password: 'segredo', name: 'Dono')
      ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
      ..admins.add('u-dono@x.com');
    final g = GameController(Store(null));
    final a = Account(fb, g.progress, pushDelay: Duration.zero)..addListener(g.refresh);
    g.account = a;
    await t.pumpWidget(MaterialApp(home: MenuPage(g: g)));
    await t.pump();
    expect(find.byTooltip('Métricas'), findsNothing, reason: 'sem conta');
    await t.runAsync(() async {
      await a.signIn('ana@x.com', 'segredo');
      await settle();
    });
    await t.pump();
    expect(find.byTooltip('Métricas'), findsNothing, reason: 'outra conta');
    await t.runAsync(() async {
      await a.signOut();
      await a.signIn('dono@x.com', 'segredo');
      await settle();
    });
    await t.pump();
    expect(find.byTooltip('Métricas'), findsOneWidget, reason: 'a conta admin');
  });
}
