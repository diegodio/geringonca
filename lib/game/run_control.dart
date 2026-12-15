part of 'controller.dart';

/// Simulação: rodar e parar, replay, pausa, câmera lenta, rastro da bola e vitória.
mixin _RunControl on GameState {
  Sim? sim;
  bool replaying = false, won = false;
  WinInfo? winInfo;
  double _acc = 0;

  /// Pausa e velocidade valem para a tentativa em andamento; a velocidade fica para as próximas.
  bool paused = false;
  double speed = 1;

  /// Rastro: o caminho da bola na tentativa atual e o da última tentativa (visto ao construir).
  late bool trailOn = store.get<bool>('trail', true);
  final List<Pt> trail = [];
  List<Pt> lastTrail = [];
  static const _trailEvery = 2; // um ponto a cada 2 passos (30 por segundo)
  static const _trailMax = 3600; // dois minutos de simulação
  int _stepCount = 0;

  /// Batidas da bola: velocidade no passo anterior e o passo da última batida.
  /// Só lemos a velocidade (nada muda na física); vira som e poeira na bancada.
  ({double x, double y})? _lastVel;
  int _lastBump = -100;

  /// Mudança mínima de velocidade em um passo (m/s) para contar como batida.
  /// A gravidade sozinha muda cerca de 0,16 m/s por passo.
  static const kBumpDv = 1.6;

  /// Replay recebido por link: só assistir. A fase e a engenhoca não vão para o
  /// progresso nem para a bancada salva; nada se constrói até sair ([endWatch]).
  ({Level level, List<Part> parts, Pt ball, String backTo})? watch;
  @override
  bool get watching => watch != null;

  /// Assiste a uma engenhoca de outra pessoa (fase pronta ou não; não precisa de conta).
  void watchReplay(Level lv, List<Part> ps, Pt b) {
    if (mode == Mode.run) stop(quiet: true);
    final back = watch?.backTo ?? level.id ?? 'l1';
    watch = (level: lv, parts: ps.map((q) => q.copy()).toList(), ball: b.copy(), backTo: back);
    level = lv;
    parts = ps.map((q) => q.copy()).toList();
    ball0 = b.copy();
    _clearSel();
    start(parts, ball0, true);
    // abre pausado, na posição inicial: quem assiste solta com o play (embaixo)
    if (mode == Mode.run) {
      paused = true;
      notifyListeners();
    }
  }

  /// Sai do replay e volta à fase em que estava, com a engenhoca dela.
  void endWatch() {
    final w = watch;
    if (w == null) return;
    watch = null;
    if (mode == Mode.run) stop(quiet: true);
    selectLevel(w.backTo);
  }

  void togglePlay() => watching
      ? (mode == Mode.run ? stop() : start(watch!.parts, watch!.ball, true))
      : mode == Mode.run
          ? stop()
          : start(parts, ball0, false);

  void replay() {
    final b = progress.bestOf(level.id!);
    if (b == null || mode == Mode.edit) return;
    final ps = (b['parts'] as List).map((q) => Part.fromJson(q)).whereType<Part>().toList();
    start(ps, Pt.fromJson(b['ball']) ?? level.ball.copy(), true);
  }

  /// Peças da engenhoca que esta fase não permite (nomes, sem repetir).
  List<String> forbiddenIn(List<Part> ps) {
    final ok = level.allowed;
    if (ok == null) return [];
    return {for (final q in ps) if (!ok.contains(toolOf(q))) tr(kPieceNames[toolOf(q)]!)}.toList();
  }

  void start(List<Part> ps, Pt b, bool isReplay) {
    final bad = isReplay ? <String>[] : forbiddenIn(ps);
    if (bad.isNotEmpty) {
      _deny(tr('Esta fase não permite {p}. Apague essas peças para rodar.', {'p': bad.join(', ')}));
      return notifyListeners();
    }
    if (!isReplay && ps.any((q) => !partInZone(q, level.zone))) {
      _deny(tr('Há peças saindo da área verde (em vermelho). Ajuste antes de rodar.'));
      return notifyListeners();
    }
    if (!isReplay && clashes(ps, level, b).isNotEmpty) {
      _deny(tr('Há barras cruzando peças, a bola ou o cenário (em vermelho). Ajuste antes de rodar.'));
      return notifyListeners();
    }
    final budget = level.budget;
    if (!isReplay && budget != null && costOf(ps) > budget) {
      _deny(tr('A engenhoca custa \${c}, mas o orçamento desta fase é \${b}.', {'c': costOf(ps), 'b': budget}));
      return notifyListeners();
    }
    if (!isReplay && !testing) progress.addTry(level.id!);
    if (!isReplay) track(testing ? 'teste_rodar' : 'rodar', level: level.id, props: {'n': ps.length, 'c': costOf(ps), 'tent': progress.triesOf(level.id!)});
    sim?.dispose();
    sim = Sim(level, ps.map((q) => q.copy()).toList(), b.copy());
    mode = Mode.run;
    replaying = isReplay;
    won = false;
    winInfo = null;
    paused = false;
    _acc = 0;
    _stepCount = 0;
    _lastVel = null;
    _lastBump = -100;
    marks.clear();
    trail
      ..clear()
      ..add(b.copy());
    _clearSel();
    fx(Sfx.start);
    final time = isReplay && !watching ? (progress.bestOf(level.id!)!['time'] as num).toDouble() : 0.0;
    final idle = ps.where((q) => q.isWheel && q.k != 'free' && !motorOn(q, ps, level.looseBall ? null : b)).length;
    say(watching
        ? tr('Assistindo a um replay. Para jogar, saia do replay.')
        : isReplay
        ? tr('Replay da melhor solução ({t} s).', {'t': fmt(time)})
        : idle > 0
            ? trN(idle, 'Rodando. Uma roda com motor está com o centro solto e não vai girar (seta apagada).',
                'Rodando. {n} rodas com motor estão com o centro solto e não vão girar (seta apagada).')
            : tr('Rodando. Leve a bola amarela até a área vermelha.'));
    notifyListeners();
  }

  /// Para a simulação. [quiet] sem o som de parar (ao trocar de fase).
  @override
  void stop({bool quiet = false}) {
    if (mode == Mode.run && !quiet) fx(Sfx.stop);
    sim?.dispose();
    sim = null;
    mode = Mode.build;
    replaying = false;
    won = false;
    winInfo = null;
    paused = false;
    lastTrail = List.of(trail);
    trail.clear();
    say(tr(kHints[tool]!));
    notifyListeners();
  }

  @override
  void _clearTrail() {
    trail.clear();
    lastTrail = [];
  }

  // ---------- pausa, velocidade e rastro ----------
  void togglePause() {
    if (mode != Mode.run) return;
    paused = !paused;
    say(paused ? tr('Pausado. Toque em Avançar para ver passo a passo, ou em Continuar.') : tr('Rodando.'));
    notifyListeners();
  }

  /// Com a simulação pausada, avança um décimo de segundo (6 passos).
  void stepForward() {
    if (mode != Mode.run || !paused) return;
    for (var i = 0; i < 6; i++) {
      _step();
    }
    notifyListeners();
  }

  void setSpeed(double s) {
    speed = s;
    say(tr(s == 1 ? 'Velocidade normal.' : s == .5 ? 'Câmera lenta: metade da velocidade.' : 'Câmera lenta: um quarto da velocidade.'));
    notifyListeners();
  }

  void toggleTrail() {
    trailOn = !trailOn;
    store.set('trail', trailOn);
    say(tr(trailOn ? 'Rastro ligado: o caminho da bola aparece na bancada.' : 'Rastro desligado.'));
    notifyListeners();
  }

  /// Avança a simulação em passos fixos de 1/60 s, qualquer que seja a taxa de quadros.
  /// Chamado pelo laço do Flame (OficinaGame.update). A câmera lenta só muda quantos
  /// passos cabem em cada quadro; cada passo é sempre igual, então o resultado não muda.
  void tick(double elapsed) {
    if (mode != Mode.run || sim == null || paused) return;
    _acc = math.min(_acc + elapsed * speed, kDt * 4);
    while (_acc >= kDt) {
      _acc -= kDt;
      _step();
    }
  }

  void _step() {
    final s = sim!;
    s.step();
    if (++_stepCount % _trailEvery == 0) {
      final p = s.ballPose;
      trail.add(Pt(p.x, p.y));
      if (trail.length > _trailMax) trail.removeAt(0);
    }
    _bumpCheck(s);
    if (!won && s.won()) {
      won = true;
      final p = s.ballPose;
      mark(FxKind.win, Pt(p.x, p.y));
      _onWin();
      notifyListeners(); // medalhas e mensagem mudaram
    }
  }

  void _bumpCheck(Sim s) {
    final v = s.ballVel, l = _lastVel;
    _lastVel = v;
    if (l == null) return;
    final dv = math.sqrt((v.x - l.x) * (v.x - l.x) + (v.y - l.y) * (v.y - l.y));
    // uma batida por vez: no mínimo 6 passos (0,1 s) entre uma e outra
    if (dv < kBumpDv || _stepCount - _lastBump < 6) return;
    _lastBump = _stepCount;
    final a = ((dv - kBumpDv) / 6).clamp(.15, 1.0);
    fx(Sfx.bump, a);
    final p = s.ballPose;
    mark(FxKind.bump, Pt(p.x, p.y), a);
  }

  /// Próxima fase pronta depois da atual, se existir e já estiver liberada.
  Level? get nextLevel {
    final i = kBuiltin.indexWhere((l) => l.id == level.id);
    if (i < 0 || i + 1 >= kBuiltin.length) return null;
    final n = kBuiltin[i + 1];
    return progress.isUnlocked(n.id!) ? n : null;
  }

  /// A próxima fase pronta, quando o que falta para abrir é só entrar na conta
  /// (sem conta, o jogo para depois da fase [kGuestLevels]).
  Level? get nextNeedsAccount {
    final i = kBuiltin.indexWhere((l) => l.id == level.id);
    if (i < 0 || i + 1 >= kBuiltin.length) return null;
    final n = kBuiltin[i + 1];
    return progress.needsAccount(n.id!) ? n : null;
  }

  // ---------- ações da tela de vitória ----------
  /// Roda de novo, do começo: a mesma engenhoca, ou o mesmo replay.
  void retry() => watching ? start(watch!.parts, watch!.ball, true) : replaying ? replay() : start(parts, ball0, false);

  /// Volta à construção para melhorar a engenhoca.
  void improve() => stop();

  /// Vai para a próxima fase pronta.
  void goNext() {
    final n = nextLevel;
    if (n == null) return;
    stop(quiet: true);
    selectLevel(n.id!);
  }

  void _onWin() {
    final s = sim!;
    if (replaying) {
      winInfo = WinInfo(true, s.t, s.n, s.cost, {}, [], level.targets);
      say(tr('Replay: meta alcançada em {t} s.', {'t': fmt(s.t)}), true);
      fx(Sfx.win);
      return;
    }
    track(testing ? 'teste_vitoria' : 'vitoria',
        level: level.id, props: {'t': (s.t * 100).round() / 100, 'n': s.n, 'c': s.cost, 'tent': progress.triesOf(level.id!)});
    if (testing) {
      _testWon(s.t, s.n, s.cost);
      winInfo = WinInfo(false, s.t, s.n, s.cost, {}, [], level.targets);
      say(tr('Venceu o teste! A fase está verificada. Volte ao editor para salvar.'), true);
      fx(Sfx.medal);
      return;
    }
    // fase própria vencida: fica verificada (vai assim no link)
    if (progress.isCustom(level.id) && !level.verified) progress.markVerified(level.id!);
    final r = progress.recordWin(level, s.t, s.parts, s.ball0);
    _solvedCommunity(s.t, s.parts, s.ball0);
    var msg = trN(s.n, 'Fase concluída em {t} s, com 1 peça e custo \${c}.', 'Fase concluída em {t} s, com {n} peças e custo \${c}.',
        {'t': fmt(s.t), 'c': s.cost});
    if (r.fresh.isNotEmpty) msg += tr(' Nova medalha: {m}!', {'m': r.fresh.map(tr).join(', ')});
    if (r.unlocked != null) msg += tr(' Fase liberada: {lv}.', {'lv': tr(r.unlocked!.name)});
    if (r.freshBadges.isNotEmpty) msg += tr(' Desafio: {c}!', {'c': r.freshBadges.map((b) => tr(challengeName(b))).join(', ')});
    winInfo = WinInfo(false, s.t, s.n, s.cost, Map.of(r.medals), r.fresh, level.targets,
        unlocked: r.unlocked?.name, badges: r.badges, freshBadges: r.freshBadges, next: nextLevel);
    say(msg, true);
    fx(r.fresh.isNotEmpty || r.freshBadges.isNotEmpty ? Sfx.medal : Sfx.win);
  }
}
