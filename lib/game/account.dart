// Conta do jogador: entrar, criar conta, sair, trocar a senha e manter o
// progresso e as fases próprias iguais em todos os aparelhos.
//
// Sincronização: ao entrar, o progresso da nuvem e o deste aparelho se juntam
// (fica o melhor de cada um) e as fases próprias vão e vêm. Depois, cada
// mudança é mandada alguns segundos depois (várias mudanças viram um envio só).
// Sem internet, tudo continua funcionando no aparelho e vai na próxima vez.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/model.dart';
import '../net/backend.dart';
import 'profile_stats.dart';
import 'progress.dart';

class Account extends ChangeNotifier {
  /// Nulo: o jogo não tem servidor configurado (sem conta e sem limite de fases).
  final Backend? backend;
  final Progress progress;
  final Duration pushDelay;

  AccountUser? user;

  /// Chegou pelo link de "esqueci minha senha": falta escolher a senha nova.
  bool recovering = false;

  /// Sincronizando agora.
  bool syncing = false;

  /// Última sincronização certa, ou o erro da última tentativa (texto pronto).
  DateTime? syncedAt;
  String? syncError;

  StreamSubscription<({AccountUser? user, bool recovery})>? _sub;
  Timer? _push;

  Account(this.backend, this.progress, {this.pushDelay = const Duration(seconds: 4)}) {
    final b = backend;
    if (b == null) return;
    user = b.user;
    _applyLimit();
    progress.onChanged = _schedulePush;
    _sub = b.changes.listen(_onAuth);
    if (user != null) unawaited(sync());
  }

  /// A pessoa administra o jogo (vê o painel de métricas)? Conferido no servidor ao entrar.
  bool admin = false;

  /// Apelido e código de quem entrou (carregado ao sincronizar).
  PublicProfile? me;

  /// Entrou e ainda não escolheu o apelido: o jogo pede antes de seguir.
  bool get needsNickname => signedIn && me != null && me!.nickname.isEmpty;

  /// Tamanho máximo do apelido (letras, contando acentos e emojis como uma).
  static const nicknameMax = 15;

  bool get enabled => backend != null;
  bool get signedIn => user != null;

  void _applyLimit() => progress.guestLimit = enabled && user == null ? kGuestLevels : null;

  void _onAuth(({AccountUser? user, bool recovery}) e) {
    final before = user?.id;
    user = e.user;
    if (e.recovery) recovering = true;
    _applyLimit();
    notifyListeners();
    if (user != null && user!.id != before) unawaited(sync());
  }

  // ---------- entrar, criar conta, sair ----------
  /// Cada ação devolve nulo se deu certo, ou a mensagem do que deu errado.
  Future<String?> _do(Future<void> Function() f) async {
    try {
      await f();
      return null;
    } on BackendError catch (e) {
      return e.message;
    } catch (_) {
      return 'Não deu certo. Tente de novo.';
    }
  }

  /// Cria a conta. Mensagem nula + [needsConfirm] verdadeiro: falta abrir o link do e-mail.
  Future<({String? error, bool needsConfirm})> signUp(String email, String password, String name) async {
    var entered = false;
    final err = await _do(() async => entered = await backend!.signUp(email.trim(), password, name.trim()));
    if (err == null && entered) _refreshUser();
    return (error: err, needsConfirm: err == null && !entered);
  }

  Future<String?> signIn(String email, String password) async {
    final err = await _do(() => backend!.signIn(email.trim(), password));
    if (err == null) _refreshUser();
    return err;
  }

  /// Entra com o Google. Antes de sair da página (na web o login acontece no
  /// site do Google), grava o que estava esperando para gravar.
  Future<String?> signInWithGoogle() async {
    progress.store.flush();
    final err = await _do(() => backend!.signInWithGoogle());
    if (err == null) _refreshUser();
    return err;
  }

  Future<String?> signOut() async {
    await _flushPush();
    final err = await _do(() => backend!.signOut());
    if (err == null) {
      user = null;
      admin = false;
      me = null;
      notices = [];
      liked.clear();
      sealed.clear();
      _applyLimit();
      notifyListeners();
    }
    return err;
  }

  Future<String?> sendPasswordReset(String email) => _do(() => backend!.sendPasswordReset(email.trim()));

  Future<String?> setNewPassword(String password) async {
    final err = await _do(() => backend!.setNewPassword(password));
    if (err == null) {
      recovering = false;
      notifyListeners();
    }
    return err;
  }

  /// Escolhe (ou troca) o apelido. Nulo se deu certo, ou o erro.
  Future<String?> setNickname(String nickname) async {
    final b = backend, nick = nickname.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (b == null || !signedIn) return 'Entre na sua conta primeiro.';
    if (nick.isEmpty) return 'Escolha um apelido.';
    if (nick.runes.length > nicknameMax) return 'O apelido pode ter até 15 letras.';
    final err = await _do(() => b.setNickname(nick));
    if (err == null) {
      final m = me;
      me = (id: m?.id ?? user!.id, nickname: nick, tag: m?.tag ?? '');
      notifyListeners();
    }
    return err;
  }

  /// O Supabase avisa pelo [Backend.changes]; aqui só garante que a tela já veja a conta.
  void _refreshUser() {
    final u = backend!.user;
    if (u == null || u.id == user?.id) return;
    _onAuth((user: u, recovery: false));
  }

  // ---------- sincronização ----------
  void _schedulePush() {
    if (!signedIn) return;
    _push?.cancel();
    _push = Timer(pushDelay, () => unawaited(push()));
  }

  Future<void> _flushPush() async {
    if (_push?.isActive ?? false) {
      _push!.cancel();
      await push();
    }
  }

  /// Junta o progresso e as fases deste aparelho com os da nuvem, nos dois sentidos.
  Future<void> sync() async {
    final b = backend;
    if (b == null || !signedIn || syncing) return;
    syncing = true;
    notifyListeners();
    try {
      // o dia em que a conta jogou (para quem administra ver quem jogou); falhar não atrapalha
      unawaited(b.markDay().catchError((_) {}));
      admin = await b.isAdmin();
      me = await b.myProfile();
      notifyListeners(); // sem apelido: o pedido aparece já, sem esperar o resto
      final remote = await b.loadProgress();
      final merged = progress.mergeFrom(remote ?? {});
      // fases da nuvem que este aparelho ainda não tem (ou que mudaram em outro)
      for (final r in await b.loadLevels()) {
        final lv = Level.fromJson(r.data)..verified = r.verified;
        progress.putRemoteLevel(r.id, lv);
        _sent[r.id] = _sig(lv);
      }
      await b.saveProgress(merged);
      await _pushLevels();
      syncedAt = DateTime.now();
      syncError = null;
    } on BackendError catch (e) {
      syncError = e.message;
    } catch (_) {
      syncError = 'Não deu para sincronizar agora.';
    } finally {
      syncing = false;
      notifyListeners();
    }
    unawaited(loadNotices());
  }

  /// Manda as mudanças deste aparelho (chamado alguns segundos depois de cada mudança).
  Future<void> push() async {
    final b = backend;
    if (b == null || !signedIn) return;
    try {
      await b.saveProgress(progress.syncData());
      await _pushLevels();
      syncedAt = DateTime.now();
      syncError = null;
    } on BackendError catch (e) {
      syncError = e.message;
    } catch (_) {
      syncError = 'Não deu para sincronizar agora.';
    }
    notifyListeners();
  }

  /// Assinatura de cada fase já enviada (id na nuvem -> conteúdo), para mandar só o que mudou.
  final Map<String, String> _sent = {};
  static String _sig(Level lv) => jsonEncode(lv.toJson(withId: false));

  /// Um envio de cada vez: dois ao mesmo tempo (o automático e o de publicar)
  /// criariam a mesma fase nova duas vezes na nuvem.
  Future<void> _pushLevels() async {
    while (_pushingLevels != null) {
      await _pushingLevels!.future;
    }
    final turn = _pushingLevels = Completer<void>();
    try {
      await _pushLevelsNow();
    } finally {
      _pushingLevels = null;
      turn.complete();
    }
  }

  Completer<void>? _pushingLevels;

  Future<void> _pushLevelsNow() async {
    final b = backend!;
    // novas ou alteradas
    for (final lv in List.of(progress.custom)) {
      final rid = progress.remoteIdOf(lv.id!);
      final sig = _sig(lv);
      if (rid != null && _sent[rid] == sig) continue;
      final id = await b.saveLevel(rid, lv.name, lv.toJson(withId: false), lv.verified);
      progress.setRemoteId(lv.id!, id);
      _sent[id] = sig;
    }
    // apagadas aqui: apaga na nuvem também
    final alive = {for (final c in progress.custom) c.id};
    for (final MapEntry(key: local, value: rid) in progress.remoteIds.entries) {
      if (alive.contains(local)) continue;
      await b.deleteLevel(rid);
      progress.setRemoteId(local, null);
      _sent.remove(rid);
    }
  }

  // ---------- comunidade ----------
  /// Fases em que a pessoa deu joinha (carregado com a lista da comunidade).
  final Set<String> liked = {};

  /// Contagem de joinhas de cada fase, a mesma em todas as telas: vem da
  /// última lista lida do servidor e acompanha os joinhas dados aqui (na
  /// vitória, no menu da fase ou na comunidade).
  final Map<String, int> _likes = {};

  /// Joinhas de uma fase da comunidade, já contando os dados nesta sessão.
  int likesOf(CommunityLevel lv) => _likes[lv.id] ?? lv.likes;

  void _keepLikes(Iterable<CommunityLevel> list) {
    for (final lv in list) {
      _likes[lv.id] = lv.likes;
      _seals[lv.id] = Map.of(lv.seals);
    }
  }

  Future<void> _loadLiked(Backend b) async {
    if (!signedIn) return;
    final mine = await b.myLikes();
    liked
      ..clear()
      ..addAll(mine);
    final seals = await b.mySeals();
    sealed
      ..clear()
      ..addAll(seals);
  }

  /// Selos que a pessoa marcou: id da fase -> selos.
  final Map<String, Set<String>> sealed = {};

  /// Espera antes de tentar marcar um selo de novo (nos testes, zero).
  Duration sealRetry = const Duration(milliseconds: 1500);

  /// Contagem de selos de cada fase, como a de joinhas: a última lida do
  /// servidor, acompanhando os selos marcados aqui.
  final Map<String, Map<String, int>> _seals = {};

  /// Selos de uma fase da comunidade, já contando os marcados nesta sessão.
  Map<String, int> sealsOf(CommunityLevel lv) => _seals[lv.id] ?? lv.seals;

  /// Marca (ou tira) um selo numa fase da comunidade vencida. Nulo se deu certo, ou o erro.
  Future<String?> seal(String remoteId, String seal, bool on) async {
    final b = backend;
    if (b == null || !signedIn) return 'Entre na sua conta para marcar selos.';
    final mine = sealed[remoteId] ?? const <String>{};
    if (on == mine.contains(seal)) return null;
    var err = await _do(() => b.setSeal(remoteId, seal, on));
    // logo depois de vencer, a solução pode ainda estar a caminho do servidor: tenta de novo uma vez
    if (err != null && on) {
      await Future<void>.delayed(sealRetry);
      err = await _do(() => b.setSeal(remoteId, seal, on));
    }
    if (err == null) {
      final s = sealed.putIfAbsent(remoteId, () => {});
      on ? s.add(seal) : s.remove(seal);
      final counts = _seals.putIfAbsent(remoteId, () => {});
      final n = (counts[seal] ?? 0) + (on ? 1 : -1);
      if (n > 0) {
        counts[seal] = n;
      } else {
        counts.remove(seal);
      }
    }
    notifyListeners();
    return err;
  }

  /// Remixes publicados de uma fase (pelo código). Aberto a todos.
  Future<({List<CommunityLevel> levels, String? error})> remixes(String code) async {
    final r = await _get((b) async {
      final list = await b.loadRemixes(code);
      _keepLikes(list);
      return list;
    });
    return (levels: r.data ?? <CommunityLevel>[], error: r.error);
  }

  /// Publica (ou tira) uma fase própria na comunidade. Nulo se deu certo, ou o erro.
  Future<String?> publish(String localId, bool on) async {
    final b = backend;
    if (b == null || !signedIn) return 'Entre na sua conta para publicar.';
    final err = await _do(() async {
      await _pushLevels(); // a fase precisa estar na nuvem antes
      final rid = progress.remoteIdOf(localId);
      if (rid == null) throw const BackendError('Não deu para enviar a fase. Tente de novo.');
      await b.setPublic(rid, on);
      // a solução de quem criou (a do teste ou a melhor depois) já entra na lista
      final best = progress.bestOf(localId);
      if (on && best != null) await _sendBest(rid, best);
    });
    if (err == null) {
      progress.setPublished(localId, on);
      final rid = progress.remoteIdOf(localId);
      if (rid != null) on ? removedFromCommunity.remove(rid) : removedFromCommunity.add(rid);
    }
    notifyListeners();
    return err;
  }

  /// Fases que a pessoa tirou da comunidade nesta sessão (ids na nuvem): as listas
  /// já carregadas deixam de mostrá-las sem precisar recarregar.
  final Set<String> removedFromCommunity = {};

  /// Tira da comunidade uma fase própria pelo id na nuvem (pela página da fase,
  /// mesmo que ela tenha sido criada em outro aparelho).
  Future<String?> unpublishRemote(String remoteId) async {
    final b = backend;
    if (b == null || !signedIn) return 'Entre na sua conta para publicar.';
    final err = await _do(() => b.setPublic(remoteId, false));
    if (err == null) {
      removedFromCommunity.add(remoteId);
      for (final e in progress.remoteIds.entries) {
        if (e.value == remoteId) progress.setPublished(e.key, false);
      }
    }
    notifyListeners();
    return err;
  }

  /// Roda uma leitura e devolve o resultado ou a mensagem do erro.
  Future<({T? data, String? error})> _get<T>(Future<T> Function(Backend b) f) async {
    final b = backend;
    if (b == null) return (data: null, error: 'O jogo está sem servidor agora.');
    try {
      return (data: await f(b), error: null);
    } on BackendError catch (e) {
      return (data: null, error: e.message);
    } catch (_) {
      return (data: null, error: 'Não deu certo. Tente de novo.');
    }
  }

  /// Fases da comunidade (e quais já ganharam o joinha da pessoa). Aberto a todos.
  Future<({List<CommunityLevel> levels, String? error})> community({bool recent = false, String search = ''}) async {
    final r = await _get((b) async {
      final list = await b.loadCommunity(recent: recent, search: search);
      await _loadLiked(b);
      _keepLikes(list);
      return list;
    });
    return (levels: r.data ?? <CommunityLevel>[], error: r.error);
  }

  /// Conquistas de alguém para o perfil público. No próprio perfil, vêm do
  /// progresso deste aparelho (a nuvem pode estar alguns segundos atrás).
  /// Nulo quando não deu para ler (sem internet) ou a pessoa ainda não jogou.
  Future<ProfileStats?> achievements(String profileId) async {
    if (profileId == me?.id) return ProfileStats.from(progress.syncData());
    final r = await _get((b) => b.loadAchievements(profileId));
    final d = r.data;
    return d == null ? null : ProfileStats.from(d);
  }

  /// Fase publicada pelo código (link #f=código). Aberto a todos.
  Future<({CommunityLevel? level, String? error})> levelByCode(String code) async {
    final r = await _get((b) async {
      final lv = await b.loadLevelByCode(code.replaceAll('#', '').trim().toLowerCase());
      if (lv != null) {
        await _loadLiked(b);
        _keepLikes([lv]);
      }
      return lv;
    });
    if (r.error == null && r.data == null) return (level: null, error: 'Fase não encontrada. Ela pode ter saído da comunidade.');
    return (level: r.data, error: r.error);
  }

  /// Perfil público pelo código (#bs76bd), com as fases publicadas.
  Future<({({PublicProfile profile, List<CommunityLevel> levels})? data, String? error})> profile(String tag) async {
    final r = await _get((b) async {
      final p = await b.loadProfile(tag.replaceAll('#', '').trim().toLowerCase());
      if (p != null) {
        await _loadLiked(b);
        _keepLikes(p.levels);
      }
      return p;
    });
    if (r.error == null && r.data == null) return (data: null, error: 'Perfil não encontrado.');
    return (data: r.data, error: r.error);
  }

  /// Soluções de uma fase da comunidade, as melhores primeiro.
  Future<({List<Solution> list, String? error})> solutions(String remoteId) async {
    final r = await _get((b) => b.loadSolutions(remoteId));
    return (list: sortSolutions(r.data ?? <Solution>[]), error: r.error);
  }

  /// Venceu uma fase da comunidade: manda a engenhoca (fica a melhor da pessoa).
  /// Sem conta ou sem internet, não manda e não atrapalha o jogo. Devolve se
  /// ficou (verdadeiro), se a guardada era melhor (falso) ou nulo (não mandou).
  Future<bool?> sendSolution(String remoteId, double t, List<Part> parts, Pt ball) async {
    final b = backend;
    if (b == null || !signedIn || parts.isEmpty) return null;
    try {
      return await b.sendSolution(remoteId, t, parts.length, costOf(parts), _solutionData(parts, ball));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _solutionData(List<Part> parts, Pt ball) => {'parts': parts.map((q) => q.toJson()).toList(), 'ball': ball.toJson()};

  /// Os números da solução guardada da pessoa nesta fase (nulo sem conta, sem
  /// internet ou sem solução).
  Future<({double t, int n, int c})?> mySolution(String remoteId) async {
    final b = backend;
    if (b == null || !signedIn) return null;
    try {
      return await b.mySolution(remoteId);
    } catch (_) {
      return null;
    }
  }

  /// "Usar como minha solução": troca a solução guardada por esta, mesmo que
  /// não seja melhor. Devolve o erro, ou nulo quando deu certo.
  Future<String?> replaceSolution(String remoteId, double t, List<Part> parts, Pt ball) async {
    final b = backend;
    if (b == null) return 'O jogo está sem servidor agora.';
    if (!signedIn) return 'Entre na sua conta para guardar a solução.';
    return _do(() => b.replaceSolution(remoteId, t, parts.length, costOf(parts), _solutionData(parts, ball)));
  }

  /// Ranking de uma fase pronta ("l12") ou do desafio do dia ("d2026-12-10:l42"). Aberto a todos.
  Future<({List<Solution> list, String? error})> ranking(String key) async {
    final r = await _get((b) => b.loadRanking(key));
    return (list: sortSolutions(r.data ?? <Solution>[]), error: r.error);
  }

  /// Venceu uma fase pronta ou o desafio do dia: manda o resultado para o
  /// ranking (fica o melhor da pessoa). Sem conta ou sem internet, não atrapalha.
  Future<bool> sendRanking(String key, double t, List<Part> parts, Pt ball) async {
    final b = backend;
    if (b == null || !signedIn || parts.isEmpty) return false;
    try {
      return await b.sendRanking(key, t, parts.length, costOf(parts), {'parts': parts.map((q) => q.toJson()).toList(), 'ball': ball.toJson()});
    } catch (_) {
      return false;
    }
  }

  // ---------- avisos ----------
  /// Avisos da conta (os mais novos primeiro) e quantos ainda não foram lidos.
  List<Notice> notices = [];
  int get unread => notices.where((n) => !n.read).length;

  /// Busca os avisos (ao entrar, ao abrir o jogo e ao voltar ao menu).
  Future<void> loadNotices() async {
    final b = backend;
    if (b == null || !signedIn) return;
    try {
      notices = await b.loadNotices();
      notifyListeners();
    } catch (_) {}
  }

  /// Marca os avisos como lidos (quando a pessoa abre a lista).
  Future<void> readNotices() async {
    final b = backend;
    if (b == null || !signedIn || unread == 0) return;
    notices = [for (final n in notices) (id: n.id, kind: n.kind, data: n.data, read: true, at: n.at)];
    notifyListeners();
    try {
      await b.markNoticesRead();
    } catch (_) {}
  }

  // ---------- denúncias ----------
  /// Denuncia uma fase da comunidade ou um perfil. Nulo se deu certo, ou o erro.
  Future<String?> report(String target, String targetId, String place, String reason, String note) async {
    final b = backend;
    if (b == null || !signedIn) return 'Entre na sua conta para denunciar.';
    return _do(() => b.report(target, targetId, place, reason, note.trim()));
  }

  /// Denúncias, para quem administra (o banco recusa os outros).
  Future<({List<Report> list, String? error})> reports() async {
    final r = await _get((b) => b.loadReports());
    return (list: r.data ?? <Report>[], error: r.error);
  }

  Future<String?> moderateLevel(String id, bool hide) async {
    final b = backend;
    if (b == null) return 'O jogo está sem servidor agora.';
    return _do(() => b.moderateLevel(id, hide));
  }

  Future<String?> moderateNickname(String profileId, String nickname) async {
    final b = backend;
    if (b == null) return 'O jogo está sem servidor agora.';
    final n = nickname.trim();
    if (n.isEmpty) return 'Escreva um apelido.';
    if (n.runes.length > nicknameMax) return 'O apelido pode ter até 15 letras.';
    return _do(() => b.moderateNickname(profileId, n));
  }

  Future<String?> setReportStatus(int id, String status) async {
    final b = backend;
    if (b == null) return 'O jogo está sem servidor agora.';
    return _do(() => b.setReportStatus(id, status));
  }

  Future<void> _sendBest(String remoteId, Map<String, dynamic> best) async {
    final parts = (best['parts'] as List? ?? const []).map((q) => Part.fromJson(q)).whereType<Part>().toList();
    final ball = Pt.fromJson(best['ball']);
    if (ball != null) await sendSolution(remoteId, (best['time'] as num).toDouble(), parts, ball);
  }

  /// Dá (ou tira) o joinha numa fase da comunidade (id na nuvem).
  Future<String?> like(String remoteId, bool on) async {
    final b = backend;
    if (b == null || !signedIn) return 'Entre na sua conta para dar joinha.';
    final err = await _do(() => b.like(remoteId, on));
    if (err == null && on != liked.contains(remoteId)) {
      on ? liked.add(remoteId) : liked.remove(remoteId);
      final n = _likes[remoteId];
      if (n != null) _likes[remoteId] = n + (on ? 1 : -1) < 0 ? 0 : n + (on ? 1 : -1);
    }
    notifyListeners();
    return err;
  }

  /// Quem jogou com a conta num dia ("2026-12-29"): apelido, código, e-mail,
  /// nome, quando entrou e quantas fases venceu (só para quem administra).
  Future<({List<Map<String, dynamic>> list, String? error})> playersOfDay(String day) async {
    final b = backend;
    if (b == null || !admin) return (list: <Map<String, dynamic>>[], error: 'Só quem administra o jogo vê as métricas.');
    final r = await _get((b) => b.playersOfDay(day));
    return (list: r.data ?? <Map<String, dynamic>>[], error: r.error);
  }

  /// Resumo das métricas (só para quem administra; o banco confere de novo).
  Future<({Map<String, dynamic>? data, String? error})> metrics(int days) async {
    final b = backend;
    if (b == null || !admin) return (data: null, error: 'Só quem administra o jogo vê as métricas.');
    try {
      return (data: await b.metrics(days), error: null);
    } on BackendError catch (e) {
      return (data: null, error: e.message);
    } catch (_) {
      return (data: null, error: 'Não deu certo. Tente de novo.');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _push?.cancel();
    super.dispose();
  }
}

/// Os melhores primeiro: menor tempo, depois menor custo, depois menos peças.
/// A ordem é garantida aqui, sem depender de como o servidor ordenou.
List<Solution> sortSolutions(List<Solution> list) => [...list]
  ..sort((a, b) => a.t != b.t
      ? a.t.compareTo(b.t)
      : a.c != b.c
      ? a.c.compareTo(b.c)
      : a.n.compareTo(b.n));
