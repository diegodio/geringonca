part of 'controller.dart';

/// Construção: ferramentas de peça, desfazer, seleção múltipla e encaixe das pontas.
mixin _BuildTools on GameState {
  @override
  String tool = 'rod';
  final List<String> _undo = [];
  final List<String> _redo = [];
  List<String> _redoKeep = []; // o refazer de antes de uma mudança que acabou não acontecendo
  Set<Part> sel = {};
  bool selBall = false;
  Pt? snapHint;

  /// Encaixe: pontas soltas perto de uma junta, roda, ímã ou da bola se ligam a ela.
  /// Desligado, a ponta fica onde o dedo soltar. A escolha fica salva.
  late bool snapOn = store.get<bool>('snap', true);

  bool get showSelBar => mode == Mode.build && tool == 'select';
  String get selText {
    final n = sel.length;
    if (n > 0) return trN(n, '1 peça', '{n} peças') + (selBall ? tr(' + bola') : '');
    return selBall ? tr('Bola selecionada') : tr('Nada selecionado');
  }

  /// A fase atual deixa usar a peça da ferramenta [t]? (Mover, Selecionar e Apagar sempre.)
  bool toolAllowed(String t) => !kPieceTools.contains(t) || level.allowed == null || level.allowed!.contains(t);

  @override
  void setTool(String t) {
    if (!toolAllowed(t)) {
      _deny(tr('Esta fase não permite {p}.', {'p': tr(kPieceNames[t]!)}));
      return notifyListeners();
    }
    if (t != tool) fx(Sfx.tap);
    tool = t;
    say(tr(kHints[t]!));
    notifyListeners();
  }

  /// Ao trocar de fase, sai de uma ferramenta que a fase nova não permite.
  @override
  void _fitTool() {
    if (toolAllowed(tool)) return;
    tool = kPieceTools.firstWhere(toolAllowed, orElse: () => 'move');
  }

  void toggleSnap() {
    snapOn = !snapOn;
    store.set('snap', snapOn);
    fx(Sfx.tap);
    say(snapOn
        ? tr('Encaixe ligado: pontas perto de uma junta, roda, ímã ou da bola se conectam a ela.')
        : tr('Encaixe desligado: a ponta fica exatamente onde você soltar.'));
    notifyListeners();
  }

  // ---------- desfazer ----------
  void _pushUndo() {
    _undo.add(_buildSnap());
    if (_undo.length > 100) _undo.removeAt(0);
    // mudança nova: o que dava para refazer se perde (guardado, caso a mudança desista)
    _redoKeep = List.of(_redo);
    _redo.clear();
  }

  @override
  void _clearUndo() {
    _undo.clear();
    _redo.clear();
  }

  String _buildSnap() => jsonEncode({'parts': parts.map((q) => q.toJson()).toList(), 'ball': ball0.toJson()});

  /// Uma mudança registrada que acabou não acontecendo (arraste cancelado, toque sem mover).
  void _dropUndo() {
    if (_undo.isNotEmpty) _undo.removeLast();
    _redo
      ..clear()
      ..addAll(_redoKeep);
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void _restoreBuild(String snap) {
    final o = jsonDecode(snap) as Map;
    parts = (o['parts'] as List).map((q) => Part.fromJson(q)).whereType<Part>().toList();
    ball0 = Pt.fromJson(o['ball'])!;
    _clearSel();
    _saveBuild();
    notifyListeners();
  }

  @override
  void _clearSel() {
    sel = {};
    selBall = false;
  }

  void undo() {
    if (_undo.isEmpty) return;
    fx(Sfx.undo);
    _redo.add(_buildSnap());
    _restoreBuild(_undo.removeLast());
  }

  /// Refaz o que o Desfazer desfez (até a próxima mudança nova).
  void redo() {
    if (_redo.isEmpty) return;
    fx(Sfx.undo);
    _undo.add(_buildSnap());
    _restoreBuild(_redo.removeLast());
  }

  void clear() {
    if (parts.isEmpty) return;
    _pushUndo();
    parts = [];
    _clearSel();
    _saveBuild();
    say(tr('Bancada limpa. Use Desfazer para recuperar.'));
    fx(Sfx.remove);
    notifyListeners();
  }

  /// O carrinho de exemplo é o tutorial da primeira fase; nas outras, montar é o desafio.
  bool get hasSample => level.id == 'l1';

  void loadSample() {
    if (!hasSample) return tell(tr('O exemplo só existe na primeira fase. Aqui, a engenhoca é com você!'));
    final s = sampleFor(level, ball0);
    if (s != null && !s.every((q) => toolAllowed(toolOf(q)))) {
      _deny(tr('O exemplo usa peças que esta fase não permite.'));
    } else if (s == null) {
      _deny(tr('O exemplo não cabe na área de construção nesta posição da bola.'));
    } else {
      _pushUndo();
      parts = s;
      _clearSel();
      _saveBuild();
      say(tr('Exemplo carregado: carrinho com gaiola para a bola.'));
      fx(Sfx.place);
    }
    notifyListeners();
  }

  /// Bola fora da área verde fica onde está: a fase quer que a engenhoca a alcance.
  bool get _ballMovable => level.zone.contains(ball0);

  // ---------- barras mal postas ----------
  /// Barras que começam cruzando uma peça não ligada a elas, a bola ou o cenário.
  /// O desenho pede isto a cada quadro; a conta só é refeita quando a fase, a
  /// bola ou alguma peça (qual é, ou onde está) mudou desde a última vez.
  Map<Part, String> get clashMap {
    final sig = <Object?>[level, ball0.x, ball0.y, parts.length];
    for (final q in parts) {
      sig
        ..add(q)
        ..add(q.t)
        ..add(q.k);
      for (final p in q.points) {
        sig
          ..add(p.x)
          ..add(p.y);
      }
      if (!q.isRod) {
        sig
          ..add(q.r)
          ..add(q.rot);
      }
    }
    final old = _clashSig;
    if (old != null && old.length == sig.length) {
      var same = true;
      for (var i = 0; i < sig.length && same; i++) {
        final a = old[i], b = sig[i];
        same = a is num || a is String ? a == b : identical(a, b);
      }
      if (same) return _clashCache;
    }
    _clashSig = sig;
    return _clashCache = Map.unmodifiable(clashes(parts, level, ball0));
  }

  List<Object?>? _clashSig;
  Map<Part, String> _clashCache = const {};

  static String _clashMsg(String why) => switch (why) {
        'bola' => tr('A barra não pode atravessar a bola. Prenda a ponta nela ou passe por fora.'),
        'cenario' => tr('A barra não pode entrar no chão nem no cenário.'),
        _ => tr('A barra não pode cruzar outra peça, só as que estão ligadas a ela por uma junta.'),
      };

  /// Recusa a mudança se ela deixou alguma barra mal posta que antes não estava.
  /// Verdadeiro quando recusou (quem chamou desfaz a mudança).
  bool _newClash(Map<Part, String> before) {
    final fresh = clashMap.entries.where((e) => !before.containsKey(e.key)).firstOrNull;
    if (fresh == null) return false;
    _deny(_clashMsg(fresh.value));
    return true;
  }

  // ---------- área de construção ----------
  /// Peças que saem da área verde (rodas e ímãs contam o círculo inteiro).
  List<Part> get outOfZone => [for (final q in parts) if (!partInZone(q, level.zone)) q];

  /// Recusa a mudança se ela deixou alguma peça para fora da área verde.
  bool _newOutOfZone(Set<Part> before) {
    if (!outOfZone.any((q) => !before.contains(q))) return false;
    _deny(tr('A peça precisa caber inteira na área verde.'));
    return true;
  }

  /// Retângulo que envolve a seleção, contando o raio das rodas e dos ímãs.
  ({double x0, double x1, double y0, double y1}) _selBox() {
    final xs = <double>[], ys = <double>[];
    void add(double x, double y, double r) {
      xs..add(x - r)..add(x + r);
      ys..add(y - r)..add(y + r);
    }
    for (final q in sel) {
      if (q.isRod) {
        add(q.a!.x, q.a!.y, 0);
        add(q.b!.x, q.b!.y, 0);
      } else {
        add(q.c!.x, q.c!.y, q.r);
      }
    }
    if (selBall) add(ball0.x, ball0.y, 0);
    return (x0: xs.reduce(math.min), x1: xs.reduce(math.max), y0: ys.reduce(math.min), y1: ys.reduce(math.max));
  }

  // ---------- seleção ----------
  List<Pt> _selPoints() => [for (final q in sel) ...q.points, if (selBall) ball0];

  ({double x0, double x1, double y0, double y1}) _bbox(List<Pt> pts) => (
        x0: pts.map((p) => p.x).reduce(math.min),
        x1: pts.map((p) => p.x).reduce(math.max),
        y0: pts.map((p) => p.y).reduce(math.min),
        y1: pts.map((p) => p.y).reduce(math.max),
      );

  void selectAll() {
    sel = parts.toSet();
    selBall = _ballMovable;
    notifyListeners();
  }

  void deleteSel() {
    if (sel.isEmpty) {
      _deny(tr('Nada selecionado para apagar.'));
    } else {
      _pushUndo();
      parts = parts.where((q) => !sel.contains(q)).toList();
      _clearSel();
      _saveBuild();
    }
    notifyListeners();
  }

  void duplicateSel() {
    final list = sel.toList();
    if (list.isEmpty) {
      _deny(tr('Selecione peças para duplicar. A bola não é duplicada.'));
      return notifyListeners();
    }
    if (parts.length + list.length > kLimit) {
      _deny(tr('A cópia passaria do limite de 150 peças.'));
      return notifyListeners();
    }
    const offs = [[40, -40], [40, 40], [-40, -40], [-40, 40], [80, 0], [-80, 0], [0, -80], [0, 80], [20, -20], [-20, 20]];
    final before = clashMap;
    for (final o in offs) {
      final cl = list.map((q) => q.copy()).toList();
      var ok = true;
      for (final q in cl) {
        for (final pt in q.points) {
          pt.x = rnd(pt.x + o[0]);
          pt.y = rnd(pt.y + o[1]);
        }
        if (!partInZone(q, level.zone)) ok = false;
      }
      if (!ok) continue;
      if (clashes([...parts, ...cl], level, ball0).keys.any((q) => !before.containsKey(q))) continue;
      _pushUndo();
      parts.addAll(cl);
      sel = cl.toSet();
      selBall = false;
      _saveBuild();
      say(tr('Cópia criada e selecionada. Arraste para posicionar.'));
      fx(Sfx.place);
      return notifyListeners();
    }
    _deny(tr('Não há espaço na área verde para a cópia. Mova ou gire a seleção antes.'));
    notifyListeners();
  }

  void rotateSel(double deg) {
    final pts = _selPoints();
    if (sel.isEmpty) {
      _deny(tr('Selecione peças para girar.'));
      return notifyListeners();
    }
    final bb = _bbox(pts), cx = (bb.x0 + bb.x1) / 2, cy = (bb.y0 + bb.y1) / 2;
    final a = deg * math.pi / 180, cs = dcos(a), sn = dsin(a);
    final next = pts.map((pt) {
      final dx = pt.x - cx, dy = pt.y - cy;
      return Pt(rnd(cx + dx * cs - dy * sn), rnd(cy + dx * sn + dy * cs));
    }).toList();
    if (!next.every(level.zone.contains)) {
      _deny(tr('Girando, a seleção sairia da área verde. Mova antes de girar.'));
      return notifyListeners();
    }
    void place(List<Pt> to) {
      for (var i = 0; i < pts.length; i++) {
        pts[i].x = to[i].x;
        pts[i].y = to[i].y;
      }
    }

    final before = clashMap, out0 = outOfZone.toSet(), old = [for (final p in pts) p.copy()];
    place(next);
    final refused = _newOutOfZone(out0) || _newClash(before);
    place(old);
    if (refused) return notifyListeners();
    _pushUndo();
    place(next);
    for (final q in sel) {
      if (q.isWheel) q.rot += a;
    }
    _saveBuild();
    say(tr(deg > 0 ? 'Seleção girada {d}° no sentido horário.' : 'Seleção girada {d}° no sentido anti-horário.', {'d': deg.abs().round()}));
    fx(Sfx.tap);
    notifyListeners();
  }

  // ---------- encaixe ----------
  @override
  double snapRadius() => clampD(28 * kW / (viewWidth * cam.z), 10, 48);

  Pt? findSnap(Pt p, {List<Part>? list, bool endsOnly = false}) {
    Pt? best;
    var bs = snapRadius();
    void consider(Pt pt, double score) {
      if (score < bs) {
        bs = score;
        best = pt;
      }
    }

    for (final q in list ?? parts) {
      if (q.isWheel) {
        final rim = q.perim;
        for (final pt in rim) {
          consider(pt, dist(p, pt));
        }
        if (!endsOnly) {
          consider(q.c!, dist(p, q.c!));
          // dedo dentro da roda: vale o ponto (centro ou borda) mais próximo
          if (dist(p, q.c!) <= q.r) consider([...rim, q.c!].reduce((m, pt) => dist(p, pt) < dist(p, m) ? pt : m), 0);
        }
      } else if (q.isCircle) {
        if (!endsOnly) consider(q.c!, math.max(0, dist(p, q.c!) - q.r));
      } else {
        consider(q.a!, dist(p, q.a!));
        consider(q.b!, dist(p, q.b!));
      }
    }
    // com bola solta, nada encaixa na bola
    if (!endsOnly && !level.looseBall) consider(ball0, math.max(0, dist(p, ball0) - kBallR));
    final b = best;
    return b == null ? null : Pt(rnd(b.x), rnd(b.y));
  }

  // Mover continua usando findSnap direto: ali é escolher a junta a arrastar, não corrigir a posição.
  Pt _snapOr(Pt p, {bool endsOnly = false}) => (snapOn ? findSnap(p, endsOnly: endsOnly) : null) ?? Pt(rnd(p.x), rnd(p.y));

  int _hitPart(Pt p) {
    final tol = math.max(6.0, snapRadius() * .5);
    for (var i = parts.length - 1; i >= 0; i--) {
      final q = parts[i];
      if (q.isCircle && dist(p, q.c!) <= q.r + tol * .4) return i;
      if (q.isRod && segDist(p, q.a!, q.b!) <= tol) return i;
    }
    return -1;
  }

  // ---------- toques na construção ----------
  /// Um segundo dedo virou pinça: desfaz o arraste que estava em andamento.
  @override
  void _cancelBuildAction() {
    final a = action;
    if (a != null && (a.type == 'drag' || a.type == 'selmove')) {
      for (final (pt, x, y) in a.orig) {
        pt.x = x;
        pt.y = y;
      }
      _dropUndo();
    }
    action = null;
    snapHint = null;
  }

  @override
  void _buildDown(Pt p) {
    if (tool == 'del') {
      final i = _hitPart(p);
      if (i >= 0) {
        _pushUndo();
        final q = parts[i];
        sel.remove(q);
        parts.removeAt(i);
        _saveBuild();
        fx(Sfx.remove);
        mark(FxKind.remove, q.isRod ? Pt((q.a!.x + q.b!.x) / 2, (q.a!.y + q.b!.y) / 2) : q.c!, q.isRod ? 18 : q.r);
      }
      return;
    }
    if (tool == 'move') {
      // bola fora da área verde (fase que pede alcance) não pode ser arrastada
      final onBall = _ballMovable && dist(p, ball0) <= kBallR + 6;
      final target = onBall ? ball0 : findSnap(p);
      if (target == null) return;
      final refs = <Pt>[];
      if (target.key == ball0.key && _ballMovable) refs.add(ball0);
      for (final q in parts) {
        for (final pt in q.points) {
          if (pt.key == target.key) refs.add(pt);
        }
      }
      // pontas presas na borda de uma roda arrastada pelo eixo vão junto
      if (refs.isEmpty) return;
      final followers = <(Pt, double, double)>[];
      for (final q in parts) {
        if (!q.isWheel || !refs.contains(q.c)) continue;
        for (final pp in q.perim) {
          for (final o in parts) {
            if (identical(o, q)) continue;
            for (final pt in o.points) {
              if (!refs.contains(pt) && !followers.any((f) => identical(f.$1, pt)) && dist(pt, pp) < .75) {
                followers.add((pt, pt.x - q.c!.x, pt.y - q.c!.y));
              }
            }
          }
        }
      }
      _pushUndo();
      action = Act('drag')
        ..out0 = outOfZone.toSet()
        ..inset = [for (final q in parts) if (q.isCircle && refs.contains(q.c)) q.r].fold(0.0, math.max)
        ..clash0 = clashMap
        ..refs = refs
        ..followers = followers
        ..orig = [for (final pt in [...refs, ...followers.map((f) => f.$1)]) (pt, pt.x, pt.y)];
      return;
    }
    if (tool == 'select') {
      final i = _hitPart(p);
      final q = i >= 0 ? parts[i] : null;
      final onBall = q == null && _ballMovable && dist(p, ball0) <= kBallR + 6;
      if ((q != null && sel.contains(q)) || (onBall && selBall)) {
        final pts = _selPoints();
        _pushUndo();
        action = Act('selmove')
          ..out0 = outOfZone.toSet()
          ..clash0 = clashMap
          ..start = p
          ..q = q
          ..onBall = onBall
          ..bb = _selBox()
          ..orig = [for (final pt in pts) (pt, pt.x, pt.y)];
      } else {
        action = Act('band')
          ..a = p
          ..b = p
          ..q = q
          ..onBall = onBall;
      }
      return;
    }
    if (parts.length >= kLimit) return _deny(tr('Limite de 150 peças atingido.'));
    if (!toolAllowed(tool)) return _deny(tr('Esta fase não permite {p}.', {'p': tr(kPieceNames[tool]!)}));
    final isRod = tool == 'rod' || tool == 'water';
    final s = _snapOr(p, endsOnly: !isRod);
    if (!level.zone.contains(s)) return _deny(tr('Construa dentro da área verde.'));
    final Part d;
    if (isRod) {
      d = Part.rod(tool == 'rod' ? 'solid' : 'water', s, s.copy());
    } else if (tool == 'magN' || tool == 'magS') {
      d = Part.mag(tool == 'magN' ? 'N' : 'S', s);
    } else {
      d = Part.wheel(tool, s, 28);
    }
    action = Act('draft')
      ..d = d
      ..down = p;
  }

  @override
  void _buildMove(Pt p) {
    final a = action;
    if (a == null) return;
    switch (a.type) {
      case 'drag':
        // o centro de uma roda ou ímã arrastado fica a um raio da borda da área verde
        final z = level.zone, m = math.min(a.inset, math.min(z.w, z.h) / 2);
        final c = clampToRect(p, R(z.x + m, z.y + m, z.w - 2 * m, z.h - 2 * m)), cx = rnd(c.x), cy = rnd(c.y);
        for (final pt in a.refs) {
          pt.x = cx;
          pt.y = cy;
        }
        for (final (pt, dx, dy) in a.followers) {
          pt.x = rnd(cx + dx);
          pt.y = rnd(cy + dy);
        }
      case 'selmove':
        final z = level.zone, bb = a.bb!;
        final dx = clampD(p.x - a.start!.x, z.x - bb.x0, z.x + z.w - bb.x1);
        final dy = clampD(p.y - a.start!.y, z.y - bb.y0, z.y + z.h - bb.y1);
        if (dist(p, a.start!) > 4 / cam.z) a.moved = true;
        if (a.moved) {
          for (final (pt, x, y) in a.orig) {
            pt.x = rnd(x + dx);
            pt.y = rnd(y + dy);
          }
        }
      case 'band':
        a.b = p;
      case 'draft':
        final d = a.d!;
        if (d.isRod) {
          snapHint = snapOn ? findSnap(p) : null;
          d.b = snapHint ?? Pt(rnd(p.x), rnd(p.y));
        } else if (d.isWheel) {
          final r = dist(p, a.down!);
          d.r = r > 10 ? clampD(r, kWheelMinR, kWheelMaxR) : 28;
        }
    }
  }

  @override
  void _buildUp() {
    final a = action;
    action = null;
    snapHint = null;
    if (a == null) return;
    // arraste que deixou uma barra mal posta volta para onde estava
    void revert() {
      for (final (pt, x, y) in a.orig) {
        pt.x = x;
        pt.y = y;
      }
      _dropUndo();
    }

    switch (a.type) {
      case 'drag':
        if (_newOutOfZone(a.out0) || _newClash(a.clash0)) return revert();
        _saveBuild();
      case 'selmove':
        if (a.moved && (_newOutOfZone(a.out0) || _newClash(a.clash0))) return revert();
        if (a.moved) {
          _saveBuild();
        } else {
          _dropUndo();
          if (a.q != null) {
            sel.remove(a.q);
          } else if (a.onBall) {
            selBall = false;
          }
        }
      case 'band':
        if (dist(a.a!, a.b!) < 6 / cam.z) {
          if (a.q != null) {
            sel.add(a.q!);
          } else if (a.onBall) {
            selBall = true;
          } else {
            _clearSel();
          }
        } else {
          final r = R.fromPoints(a.a!, a.b!);
          sel = parts.where((q) => q.points.every(r.contains)).toSet();
          selBall = _ballMovable && r.contains(ball0);
        }
      case 'draft':
        final d = a.d!;
        if (d.isRod) {
          if (dist(d.a!, d.b!) < 14) return;
          if (!level.zone.contains(d.b!)) return _deny(tr('As duas pontas precisam ficar na área verde.'));
          final before = clashMap;
          parts.add(d);
          if (_newClash(before)) {
            parts.removeLast();
            return;
          }
          parts.removeLast();
          _pushUndo();
          parts.add(d);
          fx(Sfx.place);
          mark(FxKind.place, d.b!, 14);
        } else {
          d.r = d.r.roundToDouble();
          if (!partInZone(d, level.zone)) return _deny(tr('A peça precisa caber inteira na área verde.'));
          final before = clashMap;
          parts.add(d);
          if (_newClash(before)) {
            parts.removeLast();
            return;
          }
          parts.removeLast();
          _pushUndo();
          parts.add(d);
          fx(Sfx.place);
          mark(FxKind.place, d.c!, d.r);
          if (d.isWheel && d.k != 'free' && !hubConnected(d, parts, hubBall)) {
            say(tr('O motor só gira com o centro da roda preso: ligue uma barra, outra peça ou a bola no eixo.'));
          }
        }
        _saveBuild();
    }
  }
}
