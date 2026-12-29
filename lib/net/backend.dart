// Conta e nuvem do jogo. A interface [Backend] esconde o Supabase do resto do
// código (e deixa os testes usarem uma versão falsa, sem internet).
//
// O endereço e a chave pública do projeto vêm da publicação (--dart-define;
// veja docs/SUPABASE.md). Sem eles, o jogo funciona como sempre funcionou:
// tudo no aparelho, sem conta e sem limite de fases.
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

const kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
// chave pública do projeto ("publishable", sb_publishable_...; a antiga "anon" também serve)
const kSupabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
bool get kBackendConfigured => kSupabaseUrl.isNotEmpty && kSupabaseKey.isNotEmpty;

/// Quem está conectado.
class AccountUser {
  final String id, email, name;
  const AccountUser(this.id, this.email, this.name);
}

/// Uma fase guardada na nuvem.
typedef RemoteLevel = ({String id, Map<String, dynamic> data, bool verified});

/// Uma pessoa como as outras a veem: apelido e código (o código é único; o
/// apelido pode se repetir). O nome da conta Google nunca aparece para os outros.
typedef PublicProfile = ({String id, String nickname, String tag});

/// "apelido#código", como aparece para os outros.
String handleOf(PublicProfile p) => '${p.nickname.isEmpty ? '?' : p.nickname}#${p.tag}';

/// Uma fase publicada na comunidade, com quem criou e quantas soluções tem.
/// [code]: o código da fase (como o dos perfis, sem o #), mostrado na página da
/// fase e no perfil de quem criou, e usado no link da fase (#f=código).
/// [seals]: quantas pessoas marcaram cada selo ("criativa": 3, ...).
typedef CommunityLevel = ({String id, String code, String name, PublicProfile author, int likes, int solutions, Map<String, int> seals, Map<String, dynamic> data});

/// A melhor solução de uma pessoa para uma fase da comunidade.
typedef Solution = ({PublicProfile author, double t, int n, int c, Map<String, dynamic> data});

/// Um aviso da conta: [kind] "joinha" (alguém deu joinha numa fase sua) ou
/// "tempo" (alguém bateu o seu tempo numa fase); [data] traz a fase e quem.
typedef Notice = ({int id, String kind, Map<String, dynamic> data, bool read, DateTime at});

/// Uma denúncia, como quem administra vê.
/// [label]: o nome da fase ou o apelido#código; [link]: o código da fase ou do perfil (vazio se não dá mais para ver).
typedef Report = ({int id, String target, String targetId, String place, String reason, String note, String status, DateTime at, String label, String link,
    String ownerId, String ownerNick, bool hidden});

/// Cópia com outra contagem de joinhas.
CommunityLevel withLikes(CommunityLevel l, int likes) =>
    (id: l.id, code: l.code, name: l.name, author: l.author, likes: likes, solutions: l.solutions, seals: l.seals, data: l.data);

/// Cópia com outra contagem de selos.
CommunityLevel withSeals(CommunityLevel l, Map<String, int> seals) =>
    (id: l.id, code: l.code, name: l.name, author: l.author, likes: l.likes, solutions: l.solutions, seals: seals, data: l.data);

/// Lê a contagem de selos que vem do banco ({"criativa": 3, ...}), sem os zerados.
Map<String, int> sealsFrom(Object? m) => {
      if (m is Map)
        for (final e in m.entries)
          if (e.key is String && e.value is num && (e.value as num) > 0) e.key as String: (e.value as num).toInt(),
    };

/// Erro com uma mensagem já pronta para mostrar (em português; a tela traduz).
class BackendError implements Exception {
  final String message;
  const BackendError(this.message);
  @override
  String toString() => message;
}

abstract class Backend {
  AccountUser? get user;

  /// Mudanças de quem está conectado. `recovery` é verdadeiro quando a pessoa
  /// chegou pelo link de "esqueci minha senha" e precisa escolher uma nova.
  Stream<({AccountUser? user, bool recovery})> get changes;

  /// Cria a conta. Devolve verdadeiro se já entrou; falso se precisa confirmar o e-mail.
  Future<bool> signUp(String email, String password, String name);
  Future<void> signIn(String email, String password);

  /// Entra com a conta Google. Na web, a página vai para o Google e volta já
  /// conectada (o resultado chega por [changes]).
  Future<void> signInWithGoogle();
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);
  Future<void> setNewPassword(String password);

  Future<Map<String, dynamic>?> loadProgress();
  Future<void> saveProgress(Map<String, dynamic> data);
  Future<List<RemoteLevel>> loadLevels();

  /// Cria (id nulo) ou atualiza uma fase; devolve o id dela na nuvem.
  Future<String> saveLevel(String? id, String name, Map<String, dynamic> data, bool verified);
  Future<void> deleteLevel(String id);

  // ---------- perfil ----------
  /// Apelido e código de quem está conectado (apelido vazio: ainda não escolheu).
  Future<PublicProfile?> myProfile();
  Future<void> setNickname(String nickname);

  /// Perfil público pelo código, com as fases publicadas da pessoa (nulo: não existe).
  Future<({PublicProfile profile, List<CommunityLevel> levels})?> loadProfile(String tag);

  /// Resumo público do progresso de alguém: {done, medals, badges}, só das
  /// fases prontas (nulo: a pessoa ainda não tem progresso na nuvem).
  Future<Map<String, dynamic>?> loadAchievements(String profileId);

  // ---------- comunidade (aberta a todos, mesmo sem conta) ----------
  /// Publica (ou tira) uma fase da pessoa na comunidade.
  Future<void> setPublic(String id, bool on);

  /// Fases publicadas: as com mais joinhas, ou as mais recentes.
  /// [search]: só as fases com esse trecho no nome (sem diferença de maiúsculas).
  Future<List<CommunityLevel>> loadCommunity({bool recent = false, String search = ''});

  /// Fase publicada pelo código (nulo: não existe ou não está publicada).
  Future<CommunityLevel?> loadLevelByCode(String code);

  /// Soluções de uma fase da comunidade, as melhores primeiro (tempo, custo, peças).
  Future<List<Solution>> loadSolutions(String levelId);

  /// Manda a solução de quem está conectado; fica só se for melhor que a anterior dela.
  Future<bool> sendSolution(String levelId, double t, int n, int c, Map<String, dynamic> data);

  /// A solução guardada de quem está conectado nesta fase (nula se não tem).
  Future<({double t, int n, int c})?> mySolution(String levelId);

  /// Troca a solução de quem está conectado pela escolhida, mesmo que não seja melhor.
  Future<void> replaceSolution(String levelId, double t, int n, int c, Map<String, dynamic> data);

  /// Fases em que a pessoa deu joinha.
  Future<Set<String>> myLikes();
  Future<void> like(String id, bool on);

  /// Remixes publicados de uma fase (pelo código dela), os mais recentes primeiro.
  Future<List<CommunityLevel>> loadRemixes(String code);

  /// Selos que a pessoa marcou: id da fase -> selos.
  Future<Map<String, Set<String>>> mySeals();

  /// Marca (ou tira) um selo numa fase da comunidade que a pessoa venceu.
  Future<void> setSeal(String id, String seal, bool on);

  // ---------- ranking das fases prontas e do desafio do dia ----------
  /// Os melhores resultados de uma chave ("l12" ou "d2026-12-10:l42"), os melhores primeiro.
  Future<List<Solution>> loadRanking(String key);

  /// Manda o resultado de quem está conectado; fica só se for melhor que o anterior.
  Future<bool> sendRanking(String key, double t, int n, int c, Map<String, dynamic> data);

  // ---------- avisos ----------
  /// Os avisos mais recentes da pessoa conectada.
  Future<List<Notice>> loadNotices();

  /// Marca todos os avisos da pessoa como lidos.
  Future<void> markNoticesRead();

  // ---------- denúncias ----------
  /// Denuncia uma fase ("fase") ou um perfil ("perfil"): onde está o problema e o que é.
  Future<void> report(String target, String targetId, String place, String reason, String note);

  /// Denúncias (só quem administra; o banco recusa os outros).
  Future<List<Report>> loadReports();
  /// Quem administra: oculta (ou mostra de novo) uma fase da comunidade; o dono é avisado.
  Future<void> moderateLevel(String id, bool hide);

  /// Quem administra: troca o apelido de alguém; a pessoa é avisada.
  Future<void> moderateNickname(String profileId, String nickname);

  Future<void> setReportStatus(int id, String status);

  // ---------- painel de métricas (só para quem administra o jogo) ----------
  /// A pessoa conectada administra o jogo (tabela admins)?
  Future<bool> isAdmin();

  /// Resumo das métricas dos últimos [days] dias (o banco recusa quem não é admin).
  Future<Map<String, dynamic>> metrics(int days);

  /// Marca hoje como um dia em que a conta jogou.
  Future<void> markDay();

  /// Quem jogou com a conta num dia (só quem administra; o banco confere).
  Future<List<Map<String, dynamic>>> playersOfDay(String day);

  // ---------- métricas e erros (anônimos; veja telemetry.dart) ----------
  Future<void> sendEvents(List<Map<String, dynamic>> rows);
  Future<void> sendError(Map<String, dynamic> row);
}

/// Supabase de verdade.
class SupabaseBackend implements Backend {
  final String redirectTo;
  SupabaseBackend({required this.redirectTo});

  static Future<SupabaseBackend> start({required String redirectTo}) async {
    await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabaseKey);
    return SupabaseBackend(redirectTo: redirectTo);
  }

  SupabaseClient get _db => Supabase.instance.client;

  /// O nome vem do cadastro por e-mail (display_name) ou da conta Google (full_name/name).
  static AccountUser? _user(User? u) {
    if (u == null) return null;
    final m = u.userMetadata ?? const {};
    final name = [m['display_name'], m['full_name'], m['name']].whereType<String>().map((s) => s.trim()).firstWhere((s) => s.isNotEmpty, orElse: () => '');
    return AccountUser(u.id, u.email ?? '', name);
  }

  @override
  AccountUser? get user => _user(_db.auth.currentUser);

  @override
  Stream<({AccountUser? user, bool recovery})> get changes =>
      _db.auth.onAuthStateChange.map((s) => (user: _user(s.session?.user), recovery: s.event == AuthChangeEvent.passwordRecovery));

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on AuthException catch (e) {
      throw BackendError(_authMessage(e));
    } on PostgrestException catch (e) {
      // a fase ocultada pela moderação: a mensagem do banco já é para o jogador
      if (e.message.contains('ocultada pela moderação')) throw const BackendError('Esta fase foi ocultada pela moderação e não pode ser publicada.');
      // selo sem ter vencido a fase com a conta (ou na própria fase)
      if (e.message.contains('level_seals')) throw const BackendError('Só quem venceu a fase com a conta marca selos (e não na própria fase).');
      throw BackendError('Erro ao falar com o servidor: ${e.message}');
    } on BackendError {
      rethrow;
    } catch (_) {
      throw const BackendError('Sem conexão com o servidor. Confira a internet e tente de novo.');
    }
  }

  static String _authMessage(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'E-mail ou senha incorretos.';
    if (m.contains('not confirmed')) return 'Confirme o e-mail antes de entrar: abra o link que enviamos.';
    if (m.contains('already registered') || m.contains('already been registered')) return 'Já existe uma conta com esse e-mail.';
    if (m.contains('password') && (m.contains('6') || m.contains('short') || m.contains('weak'))) {
      return 'A senha precisa ter pelo menos 6 caracteres.';
    }
    if (m.contains('rate limit') || m.contains('too many') || e.statusCode == '429') return 'Muitas tentativas seguidas. Espere um pouco e tente de novo.';
    if (m.contains('invalid') && m.contains('email')) return 'Esse e-mail não parece válido.';
    return 'Não deu certo: ${e.message}';
  }

  @override
  Future<bool> signUp(String email, String password, String name) => _run(() async {
    final r = await _db.auth.signUp(email: email, password: password, data: {'display_name': name}, emailRedirectTo: redirectTo);
    return r.session != null;
  });

  @override
  Future<void> signIn(String email, String password) => _run(() => _db.auth.signInWithPassword(email: email, password: password));

  @override
  Future<void> signInWithGoogle() => _run(() async {
    final ok = await _db.auth.signInWithOAuth(OAuthProvider.google, redirectTo: redirectTo);
    if (!ok) throw const BackendError('Não deu para abrir o login do Google. Tente de novo.');
  });

  @override
  Future<void> signOut() => _run(() => _db.auth.signOut());

  @override
  Future<void> sendPasswordReset(String email) => _run(() => _db.auth.resetPasswordForEmail(email, redirectTo: redirectTo));

  @override
  Future<void> setNewPassword(String password) => _run(() => _db.auth.updateUser(UserAttributes(password: password)));

  String get _uid {
    final u = _db.auth.currentUser;
    if (u == null) throw const BackendError('Entre na sua conta primeiro.');
    return u.id;
  }

  @override
  Future<Map<String, dynamic>?> loadProgress() => _run(() async {
    final row = await _db.from('progress').select('data').eq('user_id', _uid).maybeSingle();
    final d = row?['data'];
    return d is Map ? Map<String, dynamic>.from(d) : null;
  });

  @override
  Future<void> saveProgress(Map<String, dynamic> data) => _run(() => _db.from('progress').upsert({'user_id': _uid, 'data': data}));

  @override
  Future<List<RemoteLevel>> loadLevels() => _run(() async {
    final rows = await _db.from('levels').select('id, data, verified').eq('owner', _uid).order('created_at');
    return [
      for (final r in rows)
        if (r['data'] is Map) (id: r['id'] as String, data: Map<String, dynamic>.from(r['data'] as Map), verified: r['verified'] == true),
    ];
  });

  @override
  Future<String> saveLevel(String? id, String name, Map<String, dynamic> data, bool verified) => _run(() async {
    final row = {'name': name.length > 40 ? name.substring(0, 40) : name, 'data': data, 'verified': verified};
    if (id != null) {
      final up = await _db.from('levels').update(row).eq('id', id).select('id');
      if (up.isNotEmpty) return id;
    }
    final ins = await _db.from('levels').insert({...row, 'owner': _uid}).select('id').single();
    return ins['id'] as String;
  });

  @override
  Future<void> deleteLevel(String id) => _run(() => _db.from('levels').delete().eq('id', id));

  static PublicProfile? _profile(Object? r) => r is Map
      ? (id: r['id'] as String? ?? '', nickname: (r['nickname'] as String?) ?? '', tag: (r['tag'] as String?) ?? '')
      : null;

  static const _noProfile = (id: '', nickname: '', tag: '');

  /// Colunas de uma fase publicada: o autor vem do perfil e as soluções, só contadas.
  static const _levelCols = 'id, code, name, likes, seals, data, author:profiles!levels_owner_perfil(id, nickname, tag), solutions(count)';

  static List<CommunityLevel> _levels(List<Map<String, dynamic>> rows) => [
        for (final r in rows)
          if (r['data'] is Map)
            (
              id: r['id'] as String,
              code: (r['code'] as String?) ?? '',
              name: (r['name'] as String?) ?? '',
              author: _profile(r['author']) ?? _noProfile,
              likes: (r['likes'] as num?)?.toInt() ?? 0,
              solutions: switch (r['solutions']) { [Map m, ...] => (m['count'] as num?)?.toInt() ?? 0, _ => 0 },
              seals: sealsFrom(r['seals']),
              data: Map<String, dynamic>.from(r['data'] as Map),
            ),
      ];

  @override
  Future<PublicProfile?> myProfile() => _run(() async => _profile(await _db.from('profiles').select('id, nickname, tag').eq('id', _uid).maybeSingle()));

  @override
  Future<void> setNickname(String nickname) => _run(() => _db.from('profiles').update({'nickname': nickname}).eq('id', _uid));

  @override
  Future<({PublicProfile profile, List<CommunityLevel> levels})?> loadProfile(String tag) => _run(() async {
    final p = _profile(await _db.from('profiles').select('id, nickname, tag').eq('tag', tag).maybeSingle());
    if (p == null) return null;
    final rows = await _db.from('levels').select(_levelCols).eq('owner', p.id).eq('is_public', true).order('published_at', ascending: false).limit(100);
    return (profile: p, levels: _levels(rows));
  });

  @override
  Future<Map<String, dynamic>?> loadAchievements(String profileId) => _run(() async {
    final r = await _db.rpc('conquistas_perfil', params: {'perfil': profileId});
    return r is Map ? Map<String, dynamic>.from(r) : null;
  });

  @override
  Future<void> setPublic(String id, bool on) => _run(() => _db.from('levels').update({
        'is_public': on,
        'published_at': on ? DateTime.now().toUtc().toIso8601String() : null,
      }).eq('id', id));

  @override
  Future<List<CommunityLevel>> loadCommunity({bool recent = false, String search = ''}) => _run(() async {
    var q = _db.from('levels').select(_levelCols).eq('is_public', true);
    // % e _ valem como texto comum, não como curinga
    final s = search.trim().replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
    if (s.isNotEmpty) q = q.ilike('name', '%$s%');
    return _levels(await q.order(recent ? 'published_at' : 'likes', ascending: false).limit(100));
  });

  @override
  Future<CommunityLevel?> loadLevelByCode(String code) => _run(() async {
    final rows = await _db.from('levels').select(_levelCols).eq('code', code).eq('is_public', true).limit(1);
    return _levels(rows).firstOrNull;
  });

  @override
  Future<List<Solution>> loadSolutions(String levelId) => _run(() async {
    final rows = await _db
        .from('solutions')
        .select('t, n, c, data, author:profiles!solutions_user_id_fkey(id, nickname, tag)')
        .eq('level_id', levelId)
        .order('t', ascending: true)
        .order('c', ascending: true)
        .order('n', ascending: true)
        .limit(50);
    return [
      for (final r in rows)
        if (r['data'] is Map)
          (
            author: _profile(r['author']) ?? _noProfile,
            t: (r['t'] as num).toDouble(),
            n: (r['n'] as num).toInt(),
            c: (r['c'] as num).toInt(),
            data: Map<String, dynamic>.from(r['data'] as Map),
          ),
    ];
  });

  @override
  Future<bool> sendSolution(String levelId, double t, int n, int c, Map<String, dynamic> data) => _run(() async =>
      await _db.rpc('enviar_solucao', params: {'fase': levelId, 'tempo': t, 'pecas': n, 'custo': c, 'dados': data}) == true);

  @override
  Future<({double t, int n, int c})?> mySolution(String levelId) => _run(() async {
        final r = await _db.from('solutions').select('t, n, c').eq('level_id', levelId).eq('user_id', _uid).maybeSingle();
        if (r == null) return null;
        return (t: (r['t'] as num).toDouble(), n: (r['n'] as num).toInt(), c: (r['c'] as num).toInt());
      });

  @override
  Future<void> replaceSolution(String levelId, double t, int n, int c, Map<String, dynamic> data) =>
      _run(() => _db.rpc('trocar_solucao', params: {'fase': levelId, 'tempo': t, 'pecas': n, 'custo': c, 'dados': data}));

  List<Solution> _solutions(List<Map<String, dynamic>> rows) => [
        for (final r in rows)
          if (r['data'] is Map)
            (
              author: _profile(r['author']) ?? _noProfile,
              t: (r['t'] as num).toDouble(),
              n: (r['n'] as num).toInt(),
              c: (r['c'] as num).toInt(),
              data: Map<String, dynamic>.from(r['data'] as Map),
            ),
      ];

  @override
  Future<List<Solution>> loadRanking(String key) => _run(() async => _solutions(await _db
      .from('rankings')
      .select('t, n, c, data, author:profiles!rankings_user_id_fkey(id, nickname, tag)')
      .eq('key', key)
      .order('t', ascending: true)
      .order('c', ascending: true)
      .order('n', ascending: true)
      .limit(50)));

  @override
  Future<bool> sendRanking(String key, double t, int n, int c, Map<String, dynamic> data) => _run(() async =>
      await _db.rpc('enviar_ranking', params: {'chave': key, 'tempo': t, 'pecas': n, 'custo': c, 'dados': data}) == true);

  @override
  Future<List<Notice>> loadNotices() => _run(() async {
    final rows = await _db.from('notifications').select('id, kind, data, read, created_at').eq('user_id', _uid).order('created_at', ascending: false).limit(60);
    return [
      for (final r in rows)
        (
          id: (r['id'] as num).toInt(),
          kind: r['kind'] as String,
          data: r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : <String, dynamic>{},
          read: r['read'] == true,
          at: DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now(),
        ),
    ];
  });

  @override
  Future<void> markNoticesRead() => _run(() => _db.from('notifications').update({'read': true}).eq('user_id', _uid).eq('read', false));

  @override
  Future<void> report(String target, String targetId, String place, String reason, String note) => _run(() async {
    try {
      await _db.from('reports').insert({'reporter': _uid, 'target': target, 'target_id': targetId, 'place': place, 'reason': reason, 'note': note});
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw const BackendError('Você já denunciou isto. Obrigado, vamos olhar.');
      rethrow;
    }
  });

  @override
  Future<List<Report>> loadReports() => _run(() async {
    final rows = await _db.from('reports').select('id, target, target_id, place, reason, note, status, created_at').order('created_at', ascending: false).limit(100);
    // nome e código do que foi denunciado (fase ou perfil)
    final levelIds = {for (final r in rows) if (r['target'] == 'fase') r['target_id'] as String};
    final profileIds = {for (final r in rows) if (r['target'] == 'perfil') r['target_id'] as String};
    final names = <String, (String, String)>{};
    final owners = <String, String>{}; // fase → dono
    final hidden = <String>{};
    if (levelIds.isNotEmpty) {
      for (final l in await _db.from('levels').select('id, name, code, owner, hidden').inFilter('id', levelIds.toList())) {
        names[l['id'] as String] = ((l['name'] as String?) ?? '', (l['code'] as String?) ?? '');
        owners[l['id'] as String] = l['owner'] as String;
        if (l['hidden'] == true) hidden.add(l['id'] as String);
      }
    }
    // perfis denunciados e donos das fases denunciadas (para trocar o apelido)
    final people = {...profileIds, ...owners.values};
    final nicks = <String, String>{};
    if (people.isNotEmpty) {
      for (final p in await _db.from('profiles').select('id, nickname, tag').inFilter('id', people.toList())) {
        nicks[p['id'] as String] = p['nickname'] as String? ?? '';
        if (profileIds.contains(p['id'])) names[p['id'] as String] = ('${p['nickname'] ?? '?'}#${p['tag']}', (p['tag'] as String?) ?? '');
      }
    }
    return [
      for (final r in rows)
        (
          label: names[r['target_id']]?.$1 ?? '(não encontrado)',
          link: names[r['target_id']]?.$2 ?? '',
          id: (r['id'] as num).toInt(),
          target: r['target'] as String,
          targetId: r['target_id'] as String,
          place: r['place'] as String,
          reason: r['reason'] as String,
          note: (r['note'] as String?) ?? '',
          status: r['status'] as String,
          at: DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now(),
          ownerId: r['target'] == 'fase' ? owners[r['target_id']] ?? '' : r['target_id'] as String,
          ownerNick: nicks[r['target'] == 'fase' ? owners[r['target_id']] : r['target_id']] ?? '',
          hidden: hidden.contains(r['target_id']),
        ),
    ];
  });

  @override
  Future<void> moderateLevel(String id, bool hide) => _run(() => _db.rpc('moderar_fase', params: {'fase': id, 'ocultar': hide}));

  @override
  Future<void> moderateNickname(String profileId, String nickname) =>
      _run(() => _db.rpc('moderar_apelido', params: {'perfil': profileId, 'novo': nickname}));

  @override
  Future<void> setReportStatus(int id, String status) => _run(() => _db.from('reports').update({'status': status}).eq('id', id));

  @override
  Future<Set<String>> myLikes() => _run(() async {
    final rows = await _db.from('level_likes').select('level_id').eq('user_id', _uid);
    return {for (final r in rows) r['level_id'] as String};
  });

  @override
  Future<bool> isAdmin() => _run(() async {
    final u = _db.auth.currentUser;
    if (u == null) return false;
    final rows = await _db.from('admins').select('user_id').eq('user_id', u.id);
    return rows.isNotEmpty;
  });

  @override
  Future<Map<String, dynamic>> metrics(int days) => _run(() async {
    final r = await _db.rpc('metricas', params: {'dias': days});
    final out = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    // onde mais desistem (fases do jogo) e o desafio do dia, por dia
    out['desistencia'] = await _db.rpc('metricas_desistencia', params: {'dias': days});
    out['desafio'] = await _db.rpc('metricas_desafio', params: {'dias': days});
    // contas que jogaram em cada dia (a lista de quem abre ao tocar no dia)
    out['contas_por_dia'] = await _db.rpc('contas_por_dia', params: {'dias': days});
    return out;
  });

  @override
  Future<void> markDay() => _run(() => _db.rpc('marcar_dia'));

  @override
  Future<List<Map<String, dynamic>>> playersOfDay(String day) => _run(() async {
    final r = await _db.rpc('jogadores_do_dia', params: {'dia': day});
    return [if (r is List) for (final e in r) if (e is Map) Map<String, dynamic>.from(e)];
  });

  @override
  Future<void> sendEvents(List<Map<String, dynamic>> rows) => _db.from('events').insert(rows);

  @override
  Future<void> sendError(Map<String, dynamic> row) => _db.from('errors').insert(row);

  @override
  Future<void> like(String id, bool on) => _run(() async {
    if (on) {
      await _db.from('level_likes').insert({'level_id': id});
    } else {
      await _db.from('level_likes').delete().eq('level_id', id).eq('user_id', _uid);
    }
  });

  @override
  Future<List<CommunityLevel>> loadRemixes(String code) => _run(() async => _levels(
      await _db.from('levels').select(_levelCols).eq('is_public', true).eq('data->basedOn->>code', code).order('published_at', ascending: false).limit(50)));

  @override
  Future<Map<String, Set<String>>> mySeals() => _run(() async {
    final out = <String, Set<String>>{};
    for (final r in await _db.from('level_seals').select('level_id, seal').eq('user_id', _uid)) {
      out.putIfAbsent(r['level_id'] as String, () => {}).add(r['seal'] as String);
    }
    return out;
  });

  @override
  Future<void> setSeal(String id, String seal, bool on) => _run(() async {
    if (on) {
      await _db.from('level_seals').insert({'level_id': id, 'seal': seal});
    } else {
      await _db.from('level_seals').delete().eq('level_id', id).eq('user_id', _uid).eq('seal', seal);
    }
  });
}
