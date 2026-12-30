// Conta e nuvem sem internet: um servidor falso, em memória, no lugar do Supabase.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/progress.dart';
import 'package:geringonca/game/progress_sync.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:geringonca/ui/metrics_page.dart';

import 'levels_test.dart' show solutionsWithBall;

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
      'contas_por_dia': [
        {'dia': '2026-11-14', 'contas': 2},
        {'dia': '2026-11-13', 'contas': 1},
      ],
    };
  }

  // dias em que cada conta jogou
  final Map<String, Set<String>> daysOf = {};
  String today = '2026-11-14';

  @override
  Future<void> markDay() async {
    _check();
    if (user != null) daysOf.putIfAbsent(user!.id, () => {}).add(today);
  }

  @override
  Future<List<Map<String, dynamic>>> playersOfDay(String day) async {
    _check();
    if (!admins.contains(user?.id)) throw const BackendError('sem permissão');
    return [
      for (final e in daysOf.entries)
        if (e.value.contains(day))
          {
            'apelido': profiles[e.key]?.nickname ?? '',
            'codigo': profiles[e.key]?.tag ?? '',
            'email': e.key.replaceFirst('u-', ''),
            'nome': 'Nome de ${e.key}',
            'entrada': 'google',
            'criada': '2026-11-01T10:00:00+00:00',
            'ultimo_acesso': '2026-11-14T12:30:00+00:00',
            'vencidas': 7,
          },
    ];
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

  // comunidade: fases públicas, joinhas (id -> quem deu) e soluções (id -> quem -> solução)
  final Set<String> public = {};
  final Map<String, Set<String>> likesOf = {};
  final Map<String, Map<String, Solution>> solutionsOf = {};

  // perfis: apelido e código de cada conta (o código nasce com o perfil)
  final Map<String, ({String nickname, String tag})> profiles = {};
  PublicProfile _profileOf(String uid) {
    final p = profiles.putIfAbsent(uid, () => (nickname: '', tag: 'k${profiles.length}'.padRight(6, 'x')));
    return (id: uid, nickname: p.nickname, tag: p.tag);
  }

  RemoteLevel? _find(String id) {
    for (final m in levelsOf.values) {
      if (m.containsKey(id)) return m[id];
    }
    return null;
  }

  String _ownerOf(String id) => levelsOf.entries.firstWhere((e) => e.value.containsKey(id)).key;

  CommunityLevel communityOf(String id) => _community(id);
  CommunityLevel _community(String id) => (
        id: id,
        code: 'f${id.hashCode.abs().toRadixString(36).padLeft(5, '0').substring(0, 5)}',
        name: (_find(id)!.data['name'] ?? '') as String,
        author: _profileOf(_ownerOf(id)),
        likes: likesOf[id]?.length ?? 0,
        solutions: solutionsOf[id]?.length ?? 0,
        seals: {
          for (final s in const ['criativa', 'dificil', 'engracada', 'caprichada'])
            if ((sealsOf[id] ?? const {}).values.where((v) => v.contains(s)).length case final n when n > 0) s: n,
        },
        data: _find(id)!.data,
      );

  @override
  Future<PublicProfile?> myProfile() async {
    _check();
    return _profileOf(user!.id);
  }

  @override
  Future<void> setNickname(String nickname) async {
    _check();
    if (nickname.isEmpty || nickname.runes.length > 15) throw const BackendError('apelido inválido');
    profiles[user!.id] = (nickname: nickname, tag: _profileOf(user!.id).tag);
  }

  @override
  Future<({PublicProfile profile, List<CommunityLevel> levels})?> loadProfile(String tag) async {
    _check();
    final uid = profiles.entries.where((e) => e.value.tag == tag).firstOrNull?.key;
    if (uid == null) return null;
    return (profile: _profileOf(uid), levels: [for (final id in public) if (_ownerOf(id) == uid) _community(id)]);
  }

  @override
  Future<void> setPublic(String id, bool on) async {
    _check();
    if (!(levelsOf[user!.id]?.containsKey(id) ?? false)) throw const BackendError('fase de outra pessoa');
    on ? public.add(id) : public.remove(id);
  }

  @override
  Future<List<CommunityLevel>> loadCommunity({bool recent = false, String search = ''}) async {
    _check();
    final out = [for (final id in public) if (_community(id).name.toLowerCase().contains(search.trim().toLowerCase())) _community(id)];
    if (!recent) out.sort((a, b) => b.likes.compareTo(a.likes));
    return out;
  }

  @override
  Future<Map<String, dynamic>?> loadAchievements(String profileId) async {
    _check();
    return progressOf[profileId];
  }

  // ranking, avisos e denúncias
  final Map<String, Map<String, Solution>> rankingOf = {};
  final List<Notice> noticesOf = [];
  final List<({String by, String target, String targetId, String place, String reason, String note})> reports = [];

  @override
  Future<List<Solution>> loadRanking(String key) async {
    _check();
    int cmp(Solution a, Solution b) => a.t != b.t ? a.t.compareTo(b.t) : a.c != b.c ? a.c.compareTo(b.c) : a.n.compareTo(b.n);
    return [...?rankingOf[key]?.values]..sort(cmp);
  }

  @override
  Future<bool> sendRanking(String key, double t, int n, int c, Map<String, dynamic> data) async {
    _check();
    final m = rankingOf.putIfAbsent(key, () => {});
    final old = m[user!.id];
    if (old != null && (old.t, old.c, old.n) == (t, c, n)) return false;
    if (old != null && !(t < old.t || (t == old.t && (c < old.c || (c == old.c && n < old.n))))) return false;
    m[user!.id] = (author: _profileOf(user!.id), t: t, n: n, c: c, data: data);
    return true;
  }

  @override
  Future<List<Notice>> loadNotices() async {
    _check();
    return [...noticesOf];
  }

  @override
  Future<void> markNoticesRead() async {
    _check();
    for (var i = 0; i < noticesOf.length; i++) {
      final n = noticesOf[i];
      noticesOf[i] = (id: n.id, kind: n.kind, data: n.data, read: true, at: n.at);
    }
  }

  @override
  Future<void> report(String target, String targetId, String place, String reason, String note) async {
    _check();
    if (reports.any((r) => r.by == user!.id && r.target == target && r.targetId == targetId)) {
      throw const BackendError('Você já denunciou isto. Obrigado, vamos olhar.');
    }
    reports.add((by: user!.id, target: target, targetId: targetId, place: place, reason: reason, note: note));
  }

  @override
  Future<List<Report>> loadReports() async => [];


  @override
  Future<void> setReportStatus(int id, String status) async {}

  @override
  Future<void> moderateLevel(String id, bool hide) async {}

  @override
  Future<void> moderateNickname(String profileId, String nickname) async {}

  @override
  Future<CommunityLevel?> loadLevelByCode(String code) async {
    _check();
    return [for (final id in public) _community(id)].where((l) => l.code == code).firstOrNull;
  }

  @override
  Future<List<Solution>> loadSolutions(String levelId) async {
    _check();
    final out = [...?solutionsOf[levelId]?.values];
    int cmp(Solution a, Solution b) => a.t != b.t ? a.t.compareTo(b.t) : a.c != b.c ? a.c.compareTo(b.c) : a.n.compareTo(b.n);
    return out..sort(cmp);
  }

  @override
  Future<bool> sendSolution(String levelId, double t, int n, int c, Map<String, dynamic> data) async {
    _check();
    if (user == null || !public.contains(levelId)) throw const BackendError('fase não publicada');
    final m = solutionsOf.putIfAbsent(levelId, () => {});
    final old = m[user!.id];
    final better = old == null || t < old.t || (t == old.t && (c < old.c || (c == old.c && n < old.n)));
    if (better) m[user!.id] = (author: _profileOf(user!.id), t: t, n: n, c: c, data: data);
    return better;
  }

  @override
  Future<({double t, int n, int c})?> mySolution(String levelId) async {
    _check();
    final s = solutionsOf[levelId]?[user!.id];
    return s == null ? null : (t: s.t, n: s.n, c: s.c);
  }

  @override
  Future<void> replaceSolution(String levelId, double t, int n, int c, Map<String, dynamic> data) async {
    _check();
    if (user == null || !public.contains(levelId)) throw const BackendError('fase não publicada');
    solutionsOf.putIfAbsent(levelId, () => {})[user!.id] = (author: _profileOf(user!.id), t: t, n: n, c: c, data: data);
  }

  @override
  Future<Set<String>> myLikes() async {
    _check();
    return {for (final e in likesOf.entries) if (e.value.contains(user!.id)) e.key};
  }

  @override
  Future<void> like(String id, bool on) async {
    _check();
    if (!public.contains(id)) throw const BackendError('fase não publicada');
    final s = likesOf.putIfAbsent(id, () => {});
    on ? s.add(user!.id) : s.remove(user!.id);
  }

  // selos: fase -> quem -> selos (como o banco: só quem venceu, e não na própria fase)
  final Map<String, Map<String, Set<String>>> sealsOf = {};

  @override
  Future<List<CommunityLevel>> loadRemixes(String code) async {
    _check();
    return [
      for (final id in public)
        if (Level.fromJson(_find(id)!.data).basedOnCode == code) _community(id),
    ];
  }

  @override
  Future<Map<String, Set<String>>> mySeals() async {
    _check();
    return {
      for (final e in sealsOf.entries)
        if (e.value[user!.id] case final s? when s.isNotEmpty) e.key: Set.of(s),
    };
  }

  @override
  Future<void> setSeal(String id, String seal, bool on) async {
    _check();
    if (!public.contains(id) || _ownerOf(id) == user!.id || !(solutionsOf[id]?.containsKey(user!.id) ?? false)) {
      throw const BackendError('Só quem venceu a fase com a conta marca selos (e não na própria fase).');
    }
    final s = sealsOf.putIfAbsent(id, () => {}).putIfAbsent(user!.id, () => {});
    on ? s.add(seal) : s.remove(seal);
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
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AccountPanel(account: a, c: Palette.light, g: GameController(Store(null)))))));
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
      expect(await a1.setNickname('Ana'), isNull);
      final id = g1.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g1.progress.markVerified(id);
      expect(await a1.publish(id, true), isNull);
      expect(g1.progress.isPublished(id), isTrue);
      // Bia, sem conta, já vê a comunidade, com o autor pelo apelido#código (nunca o nome da conta)
      fb.user = null;
      final g2 = GameController(Store(null));
      final a2 = Account(fb, g2.progress, pushDelay: Duration.zero);
      final open = await a2.community();
      expect(open.error, isNull);
      expect(open.levels.map((l) => (l.name, handleOf(l.author))), [('Rampa da Ana', 'Ana#k0xxxx')]);
      // sem conta, o joinha pede para entrar
      expect(await a2.like(open.levels.first.id, true), contains('Entre'));
      // ao entrar, joga e dá joinha
      await a2.signIn('bia@x.com', 'segredo');
      await settle();
      final list = (await a2.community()).levels;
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
      // joinha na tela de vitória com a lista já carregada: a lista mostra 1
      // (e não o 0 antigo), e tirar volta a 0, nunca -1
      final stale = (await a2.community()).levels.first;
      expect(await a2.like(stale.id, true), isNull);
      expect(a2.likesOf(stale), 1);
      expect(await a2.like(stale.id, true), isNull, reason: 'dar de novo não conta duas vezes');
      expect(a2.likesOf(stale), 1);
      expect(await a2.like(stale.id, false), isNull);
      expect(a2.likesOf(stale), 0);
      expect(await a2.like(stale.id, false), isNull);
      expect(a2.likesOf(stale), 0);
      // cada fase tem um código; o link #f=código abre a fase (com # ou maiúsculas também)
      expect(stale.code, isNotEmpty);
      final byCode = await a2.levelByCode('#${stale.code.toUpperCase()}');
      expect((byCode.level?.id, byCode.error), (stale.id, null));
      expect((await a2.levelByCode('zzzzzz')).error, contains('não encontrada'));
      // busca pelo nome na comunidade
      expect((await a2.community(search: 'rampa')).levels.map((l) => l.name), ['Rampa da Ana']);
      expect((await a2.community(search: 'ponte')).levels, isEmpty);
      // conquistas de outra pessoa vêm do resumo da nuvem; as próprias, do aparelho
      fb.progressOf[stale.author.id] = {'done': ['l1'], 'medals': {'l1': {'t': true}}, 'badges': {}};
      final other = await a2.achievements(stale.author.id);
      expect((other?.done, other?.medalsTotal), (1, 1));
      expect(await a2.achievements('ninguem'), isNull);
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
      await a1.setNickname('Ana');
      final id = g1.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g1.progress.markVerified(id);
      await a1.publish(id, true);
      final rid = g1.progress.remoteIdOf(id)!;
      fb.solutionsOf[rid] = {
        'u-x': (author: (id: 'u-x', nickname: 'Rápido', tag: 'zz11zz'), t: 2.5, n: 3, c: 60, data: {'parts': <Object>[], 'ball': {'x': 100, 'y': 300}}),
      };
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
    expect(find.text('por Ana#k0xxxx'), findsOneWidget);
    expect(find.text('1 solução'), findsOneWidget);
    await t.tap(find.byIcon(Icons.thumb_up_outlined));
    await t.runAsync(() => settle());
    await t.pump();
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    // a folha da fase: autor, soluções (as melhores primeiro) e jogar
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.tap(find.text('Rampa da Ana'));
    await frames();
    expect(find.text('Rápido#zz11zz'), findsOneWidget);
    expect(find.text('Assistir'), findsOneWidget);
    await t.tap(find.text('JOGAR'));
    await frames();
    expect(g.progress.isCommunity(g.level.id), isTrue);
    expect(g.level.name, 'Rampa da Ana');
  });

  testWidgets('assistir uma solução e ver o perfil de quem criou, sem conta', (t) async {
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana Souza');
    late String rid;
    final g1 = GameController(Store(null));
    final a1 = Account(fb, g1.progress, pushDelay: Duration.zero);
    await t.runAsync(() async {
      await a1.signIn('ana@x.com', 'segredo');
      await settle();
      await a1.setNickname('Ana');
      final id = g1.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g1.progress.markVerified(id);
      await a1.publish(id, true);
      rid = g1.progress.remoteIdOf(id)!;
      fb.solutionsOf[rid] = {
        'u-x': (author: (id: 'u-x', nickname: 'Rápido', tag: 'zz11zz'), t: 2.5, n: 1, c: 60, data: {
          'parts': [Part.wheel('cw', Pt(120, 300), 40).toJson()],
          'ball': {'x': 120, 'y': 300},
        }),
      };
      fb.user = null;
    });
    final g = GameController(Store(null));
    g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    // os replays só abrem para quem já venceu a fase (aqui, neste aparelho e sem conta)
    g.progress.recordWin(blankLevel()..id = 'p$rid', 3, const [], Pt(0, 0));
    t.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g)));
    await frames();
    // o perfil público de quem criou: só apelido e código, nada do nome da conta
    await t.tap(find.text('por Ana#k0xxxx'));
    await frames();
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text('1 fase publicada'), findsOneWidget);
    expect(find.textContaining('Souza'), findsNothing);
    // pela folha da fase (aberta do perfil), assiste à solução de outra pessoa
    await t.tap(find.text('Rampa da Ana').last);
    await frames();
    await t.tap(find.text('Assistir'));
    await t.pump();
    expect(g.watching, isTrue);
    expect(g.parts, hasLength(1));
    // o replay abre pausado, com o play embaixo; tocando, ele anda
    expect(g.mode, Mode.run);
    expect(g.paused, isTrue);
    await frames();
    expect(g.paused, isTrue);
    await t.tap(find.byTooltip('Continuar'));
    await t.pump();
    expect(g.paused, isFalse);
    g.endWatch();
  });

  testWidgets('remix: a página da fase mostra «Remixada de "original" por autor», com links', (t) async {
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana Souza');
    final g = GameController(Store(null));
    g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    await t.runAsync(() async {
      await g.account!.signIn('ana@x.com', 'segredo');
      await settle();
      await g.account!.setNickname('Ana');
      final id = g.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g.progress.markVerified(id);
      await g.account!.publish(id, true);
      final orig = (await g.account!.community()).levels.single;
      g.remixCommunity(orig);
      final rid = g.progress.saveLevel(g.editLevel!..name = 'Meu remix');
      g.progress.markVerified(rid);
      await g.account!.publish(rid, true);
    });
    t.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g)));
    await frames();
    // o cartão do remix tem a etiqueta; o da original, não
    expect(find.text('Remix'), findsOneWidget);
    await t.tap(find.text('Meu remix'));
    await frames();
    expect(find.text('Remixada de'), findsOneWidget);
    expect(find.text('"Rampa da Ana"'), findsOneWidget);
    expect(find.text('Ana#k0xxxx'), findsOneWidget);
    // o autor leva ao perfil
    await t.tap(find.text('Ana#k0xxxx'));
    await frames();
    expect(find.byType(ProfilePage), findsOneWidget);
  });

  testWidgets('oficina: as fases próprias, publicar e tirar da comunidade', (t) async {
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana Souza');
    final g = GameController(Store(null));
    g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    late String id;
    await t.runAsync(() async {
      await g.account!.signIn('ana@x.com', 'segredo');
      await settle();
      await g.account!.setNickname('Ana');
      id = g.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g.progress.markVerified(id);
    });
    t.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.pumpWidget(MaterialApp(home: OficinaPage(g: g)));
    await frames();
    expect(find.text('Rampa da Ana'), findsOneWidget);
    expect(find.text('Só sua'), findsOneWidget);
    // publicar pela Oficina
    await t.tap(find.text('Publicar'));
    await frames();
    expect(g.progress.isPublished(id), isTrue);
    expect(find.text('Na comunidade'), findsOneWidget);
    // tirar da comunidade: pede confirmação
    await t.tap(find.text('Tirar da comunidade'));
    await frames();
    expect(find.text('Tirar da comunidade?'), findsOneWidget);
    await t.tap(find.text('Tirar da comunidade').last);
    await frames();
    expect(g.progress.isPublished(id), isFalse);
    expect(find.text('Só sua'), findsOneWidget);
    await t.runAsync(() async => expect((await g.account!.community()).levels, isEmpty));
  });

  testWidgets('excluir uma fase aberta pela Oficina volta para a Oficina e tira da comunidade', (t) async {
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana Souza');
    final g = GameController(Store(null));
    g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    late String id;
    await t.runAsync(() async {
      await g.account!.signIn('ana@x.com', 'segredo');
      await settle();
      await g.account!.setNickname('Ana');
      id = g.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g.progress.markVerified(id);
      await g.account!.publish(id, true);
    });
    final saved = FlutterError.onError;
    FlutterError.onError = (d) => d.toString().contains('overflowed') ? null : saved?.call(d);
    addTearDown(() => FlutterError.onError = saved);
    t.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.pumpWidget(MaterialApp(home: OficinaPage(g: g)));
    await frames();
    await t.tap(find.text('Editar'));
    await frames();
    expect(g.mode, Mode.edit);
    await t.tap(find.text('Fase').first);
    await frames();
    await t.ensureVisible(find.text('Excluir fase'));
    await t.tap(find.text('Excluir fase'));
    await frames();
    expect(find.text('Toque de novo: sai também da comunidade'), findsOneWidget);
    await t.tap(find.text('Toque de novo: sai também da comunidade'));
    await frames();
    expect(find.byType(OficinaPage), findsOneWidget);
    expect(find.text('Nenhuma fase ainda. Crie a primeira no editor.'), findsOneWidget);
    expect(g.progress.isPublished(id), isFalse);
    await t.runAsync(() async {
      await g.account!.push();
      expect((await g.account!.community()).levels, isEmpty);
    });
    await t.pump(const Duration(seconds: 4)); // o "toque de novo" desarma sozinho
  });

  testWidgets('quem criou tira a fase da comunidade pela página da fase', (t) async {
    final fb = FakeBackend()..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana Souza');
    final g = GameController(Store(null));
    g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    late String id;
    await t.runAsync(() async {
      await g.account!.signIn('ana@x.com', 'segredo');
      await settle();
      await g.account!.setNickname('Ana');
      id = g.progress.saveLevel(blankLevel()..name = 'Rampa da Ana');
      g.progress.markVerified(id);
      await g.account!.publish(id, true);
    });
    t.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> frames() async {
      await t.runAsync(() => settle());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await t.pumpWidget(MaterialApp(home: CommunityPage(g: g)));
    await frames();
    await t.tap(find.text('Rampa da Ana'));
    await frames();
    await t.tap(find.text('Tirar da comunidade'));
    await frames();
    await t.tap(find.text('Tirar da comunidade').last);
    await frames();
    expect(g.progress.isPublished(id), isFalse);
    // some da lista na hora, sem recarregar
    expect(find.text('Rampa da Ana'), findsNothing);
  });

  group('apelido e soluções', () {
    test('primeira vez com o Google: pede o apelido (até 15 letras); o código é do perfil', () async {
      final fb = FakeBackend()..google = (email: 'ana@gmail.com', name: 'Ana Souza');
      final g = GameController(Store(null));
      final a = Account(fb, g.progress, pushDelay: Duration.zero);
      expect(a.needsNickname, isFalse);
      await a.signInWithGoogle();
      await settle();
      expect(a.needsNickname, isTrue);
      expect(a.me!.tag, hasLength(6));
      expect(await a.setNickname('   '), isNotNull);
      expect(await a.setNickname('um apelido grande demais'), contains('15'));
      expect(await a.setNickname('  Ana   Bê  '), isNull);
      expect(a.me!.nickname, 'Ana Bê');
      expect(a.needsNickname, isFalse);
      // apelidos podem se repetir: o código é que identifica
      expect(await a.setNickname('Engenheira ⚙️'), isNull);
      await a.signOut();
      expect(a.needsNickname, isFalse);
    });

    test('vencer uma fase da comunidade manda a solução; fica a melhor de cada pessoa', () async {
      final fb = FakeBackend()
        ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
        ..accounts['bia@x.com'] = (password: 'segredo', name: 'Bia');
      final g1 = GameController(Store(null));
      final a1 = Account(fb, g1.progress, pushDelay: Duration.zero);
      await a1.signIn('ana@x.com', 'segredo');
      await settle();
      // a cópia da primeira fase, publicada pela Ana
      final id = g1.progress.saveLevel(Level.fromJson(kBuiltin.first.toJson(withId: false))..name = 'Cópia');
      g1.progress.markVerified(id);
      expect(await a1.publish(id, true), isNull);
      final rid = g1.progress.remoteIdOf(id)!;
      // Bia joga e vence de verdade: a solução vai sozinha
      fb.user = null;
      final g2 = GameController(Store(null));
      final a2 = Account(fb, g2.progress, pushDelay: Duration.zero);
      g2.account = a2;
      await a2.signIn('bia@x.com', 'segredo');
      await settle();
      g2.playCommunity((await a2.community()).levels.single);
      g2.parts = sampleFor(kBuiltin.first, kBuiltin.first.ball)!;
      g2.togglePlay();
      for (var i = 0; i < 900 && !g2.won; i++) {
        g2.tick(1 / 60);
      }
      expect(g2.won, isTrue);
      await settle();
      final first = (await a2.solutions(rid)).list;
      expect(first.map((s) => s.author.id), ['u-bia@x.com']);
      // uma pior não substitui; uma melhor, sim
      final t0 = first.single.t;
      await a2.sendSolution(rid, t0 + 1, g2.parts, g2.ball0);
      expect((await a2.solutions(rid)).list.single.t, t0);
      await a2.sendSolution(rid, t0 - .5, g2.parts, g2.ball0);
      expect((await a2.solutions(rid)).list.single.t, t0 - .5);
      // vence de novo, mais devagar que a guardada: o painel oferece trocar mesmo assim
      g2.retry();
      for (var i = 0; i < 900 && !g2.won; i++) {
        g2.tick(1 / 60);
      }
      expect(g2.won, isTrue);
      await settle();
      await settle();
      final ch = g2.solutionChoice!;
      expect(ch.current.t, t0 - .5);
      expect(ch.t, g2.winInfo!.t);
      await g2.useThisSolution();
      expect((await a2.solutions(rid)).list.single.t, ch.t);
      expect(g2.solutionChoice, isNull);
      // outra pessoa mais rápida fica na frente
      fb.user = AccountUser('u-ana@x.com', 'ana@x.com', 'Ana');
      await a1.sendSolution(rid, .5, g2.parts, g2.ball0);
      expect((await a2.solutions(rid)).list.map((s) => s.author.id), ['u-ana@x.com', 'u-bia@x.com']);
      // sem conta, nada sai (e nada quebra)
      fb.user = null;
      await a2.signOut();
      await a2.sendSolution(rid, .1, g2.parts, g2.ball0);
      expect(fb.solutionsOf[rid], hasLength(2));
    });
  });

  testWidgets('sem conta, vencer a fase 7 pede para entrar e, entrando, segue para a fase 8', (t) async {
    t.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // a fonte dos testes tem letras bem mais largas que as do jogo: botões
    // compridos "transbordam" só aqui (o painel de vitória já tem teste próprio)
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);
    final fb = FakeBackend()..google = (email: 'ana@gmail.com', name: 'Ana');
    final g = GameController(Store(null));
    g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    expect(g.progress.needsAccount(kBuiltin[kGuestLevels].id!), isTrue);
    for (final lv in kBuiltin.take(kGuestLevels - 1)) {
      g.progress.recordWin(lv, 3, const [], Pt(0, 0));
    }
    final last = kBuiltin[kGuestLevels - 1];
    g.selectLevel(last.id!);
    await t.pumpWidget(MaterialApp(home: GamePage(g: g)));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    // a solução de referência da fase (a mesma dos testes das fases)
    final (parts, ball) = solutionsWithBall()[last.id]!;
    g.parts = [for (final q in parts) q.copy()];
    if (ball != null) g.ball0 = ball.copy();
    g.togglePlay();
    for (var i = 0; i < 12 * 60 && !g.won; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(g.won, isTrue);
    await t.pump(const Duration(milliseconds: 16));
    // o painel de vitória convida a entrar (sem "Próxima fase")...
    expect(find.text('ENTRAR NA CONTA'), findsOneWidget);
    expect(find.text('Próxima fase'), findsNothing);
    // ...e a conta abre sozinha
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('CONTINUAR COM O GOOGLE'), findsOneWidget);
    await t.runAsync(() async {
      await g.account!.signInWithGoogle();
      await settle();
    });
    Navigator.of(t.element(find.text('CONTINUAR COM O GOOGLE'))).pop();
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(g.level.id, kBuiltin[kGuestLevels].id);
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

  test('quem jogou num dia: só a conta admin vê, com apelido e e-mail', () async {
    final fb = FakeBackend()
      ..accounts['dono@x.com'] = (password: 'segredo', name: 'Dono')
      ..accounts['ana@x.com'] = (password: 'segredo', name: 'Ana')
      ..admins.add('u-dono@x.com');
    final g = GameController(Store(null));
    final a = Account(fb, g.progress, pushDelay: Duration.zero);
    await a.signIn('ana@x.com', 'segredo');
    await settle();
    await a.setNickname('Ana');
    expect(fb.daysOf['u-ana@x.com'], {'2026-11-14'}, reason: 'entrar marca o dia');
    expect((await a.playersOfDay('2026-11-14')).error, isNotNull, reason: 'Ana não administra');
    await a.signOut();
    await a.signIn('dono@x.com', 'segredo');
    await settle();
    final r = await a.playersOfDay('2026-11-14');
    expect(r.error, isNull);
    expect([for (final p in r.list) p['email']], containsAll(['ana@x.com', 'dono@x.com']));
    expect(r.list.firstWhere((p) => p['email'] == 'ana@x.com')['apelido'], 'Ana');
    expect((await a.playersOfDay('2026-11-13')).list, isEmpty);
  });

  testWidgets('métricas: tocar num dia mostra quem jogou com a conta', (t) async {
    final fb = FakeBackend()
      ..accounts['dono@x.com'] = (password: 'segredo', name: 'Dono')
      ..admins.add('u-dono@x.com')
      ..profiles['u-ana@x.com'] = (nickname: 'Ana', tag: 'aaaaaa')
      ..daysOf['u-ana@x.com'] = {'2026-11-14'};
    final g = GameController(Store(null));
    final a = Account(fb, g.progress, pushDelay: Duration.zero);
    g.account = a;
    await t.runAsync(() async {
      await a.signIn('dono@x.com', 'segredo');
      await settle();
    });
    t.view
      ..physicalSize = const Size(412, 6000)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: MetricsPage(g: g)));
    await t.runAsync(() => settle());
    await t.pump();
    final day = find.text('14/11 · 9 aparelhos · 2 com conta');
    expect(day, findsOneWidget);
    await t.ensureVisible(day);
    await t.pump();
    await t.tap(day);
    await t.pump();
    await t.runAsync(() => settle());
    await t.pumpAndSettle();
    expect(find.text('Quem jogou com a conta em 14/11'), findsOneWidget);
    expect(find.text('ana@x.com'), findsOneWidget);
    expect(find.textContaining('Ana#'), findsOneWidget);
    expect(find.text('Copiar os 2 e-mails'), findsOneWidget);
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
