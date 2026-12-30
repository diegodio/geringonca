// A bancada como jogo Flame.
//
// O Flame cuida do laço do jogo, da câmera (zoom e arraste), da árvore de
// componentes que desenha a cena e dos eventos de toque, arraste e rolagem.
// As regras continuam no GameController e a física no Sim (Forge2D), que
// é recriado a cada tentativa para que a mesma engenhoca sempre rode igual.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:forge2d/forge2d.dart' show Body;

import '../core/i18n.dart';
import '../core/clash.dart';
import '../core/model.dart';
import '../core/sim.dart';
import 'controller.dart';
import 'fx.dart';
import 'ink.dart';
import 'palette.dart';

class OficinaGame extends FlameGame {
  final GameController g;
  final Ink ink;
  OficinaGame(this.g, {required String mono, required String display})
      : ink = Ink(g, Palette.light, mono: mono, display: display),
        super(camera: CameraComponent.withFixedResolution(width: kW, height: kH));

  set palette(Palette p) {
    if (identical(p, ink.c)) return;
    ink.c = p;
    wake();
  }

  // ---------- descanso: parada, a bancada não redesenha ----------
  // Construindo e sem tocar na tela, nada se mexe: depois de alguns quadros o laço
  // do jogo para (poupa bateria e deixa o celular frio). Qualquer mudança no
  // controlador ou toque na bancada acorda.
  int _still = 0;
  bool _asleep = false;

  void wake() {
    _still = 0;
    if (_asleep) {
      _asleep = false;
      resumeEngine();
    }
  }

  void _maybeSleep() {
    if (g.mode == Mode.run || g.action != null || g.marks.isNotEmpty) {
      _still = 0;
    } else if (++_still > 20 && !_asleep) {
      _asleep = true;
      pauseEngine();
    }
  }

  Sim? _shownSim;
  final List<Component> _runParts = [];

  @override
  Color backgroundColor() => ink.c.paper;

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    world.addAll([
      // quadriculado, zonas e cenário parado: desenhados uma vez e reaproveitados
      _CachedLayer(this, 0, () => 'grade|${g.cam.z}', (i) => i.grid()),
      _CachedLayer(this, 1, () => g.mode == Mode.edit ? null : 'zonas|${_levelKey()}|${g.mode == Mode.run && g.won}',
          (i) => i.zones(g.cur)),
      // rodando, só dá para guardar se nada do cenário se mexe (elevador, gangorra, porta, botão)
      _CachedLayer(this, 2, () => g.mode == Mode.edit || (g.mode == Mode.run && _movingScenery) ? null : 'cenario|${_levelKey()}',
          (i) => i
            ..scenery(g.cur, g.mode == Mode.run ? g.sim : null)
            ..borders(g.cur)),
      // rastro da tentativa atual, ou o da última tentativa (mais claro) enquanto se constrói
      _Layer(this, 4, (i) {
        if (!g.trailOn || g.mode == Mode.edit) return;
        g.mode == Mode.run ? i.trail(g.trail, .8) : i.trail(g.lastTrail, .35);
      }),
      _BuildLayer(this),
      // marcas curtas: peça posta ou apagada, batidas da bola, confete da vitória
      _Layer(this, 16, (i) => drawMarks(i, g.marks)),
    ]);
    camera.viewport.addAll([_InputLayer(this), _Hud(this)]);
  }

  /// A bancada pode ser recriada pela tela (por exemplo, ao ir do editor para o
  /// teste com o celular em pé): ao voltar, ela acorda.
  @override
  void onMount() {
    super.onMount();
    wake();
  }

  /// Identifica a fase na tela (muda ao trocar de fase ou depois de editá-la).
  String _levelKey() => '${identityHashCode(g.cur)}|${g.editRev}';

  bool get _movingScenery {
    final lv = g.cur;
    return lv.lifts.isNotEmpty || lv.seesaws.isNotEmpty || lv.crates.isNotEmpty || lv.doors.isNotEmpty || lv.buttons.isNotEmpty;
  }

  @override
  void update(double dt) {
    g.viewWidth = size.x; // raio de encaixe em pixels de tela
    g.tick(dt); // passos fixos de 1/60 s
    _ageMarks(dt);
    _syncRun();
    final vf = camera.viewfinder;
    vf.position = Vector2(g.cam.x, g.cam.y);
    vf.zoom = g.cam.z;
    super.update(dt);
    _maybeSleep();
  }

  /// As marcas envelhecem em tempo real (pausa e câmera lenta não as seguram).
  void _ageMarks(double dt) {
    if (g.marks.isEmpty) return;
    for (final m in g.marks) {
      m.age += dt;
    }
    g.marks.removeWhere((m) => m.done);
  }

  /// Cria um componente por corpo quando uma tentativa começa e os remove quando ela termina.
  void _syncRun() {
    final s = g.mode == Mode.run ? g.sim : null;
    if (identical(s, _shownSim)) return;
    world.removeAll(_runParts);
    _runParts.clear();
    _shownSim = s;
    if (s == null) return;
    for (final b in s.bodies) {
      _runParts.add(switch (b.part.t) {
        'rod' => _RodBody(this, s, b),
        'wheel' => _WheelBody(this, s, b),
        _ => _MagnetBody(this, s, b),
      });
    }
    _runParts
      ..add(_BallBody(this, s))
      ..add(_Layer(this, 14, (i) => _rodEnds(i, s)));
    world.addAll(_runParts);
  }

  // as juntas nas pontas das barras ficam por cima das rodas
  void _rodEnds(Ink i, Sim s) {
    for (final b in s.bodies) {
      if (!b.part.isRod) continue;
      final p = s.pose(b.body), cx = math.cos(p.angle) * b.halfLen, sy = math.sin(p.angle) * b.halfLen;
      i.joint(p.x - cx, p.y - sy);
      i.joint(p.x + cx, p.y + sy);
    }
  }
}

/// Camada que só desenha, com uma função do pincel.
class _Layer extends Component {
  final OficinaGame game;
  final void Function(Ink) draw;
  _Layer(this.game, int priority, this.draw) : super(priority: priority);
  @override
  void render(Canvas canvas) => draw(game.ink.on(canvas));
}

/// Camada que não muda a cada quadro: o desenho é gravado uma vez e repetido
/// enquanto a chave for a mesma (a paleta entra na chave). Chave nula: desenha
/// direto (no editor, ou com peças do cenário se mexendo).
class _CachedLayer extends Component {
  final OficinaGame game;
  final String? Function() cacheKey;
  final void Function(Ink) draw;
  _CachedLayer(this.game, int priority, this.cacheKey, this.draw) : super(priority: priority);

  Picture? _pic;
  String? _picKey;

  @override
  void render(Canvas canvas) {
    final k0 = cacheKey();
    if (k0 == null) return draw(game.ink.on(canvas));
    final k = '$k0|${identityHashCode(game.ink.c)}|${lang.name}';
    if (k != _picKey || _pic == null) {
      _pic?.dispose();
      final rec = PictureRecorder();
      draw(game.ink.on(Canvas(rec)));
      _pic = rec.endRecording();
      _picKey = k;
    }
    canvas.drawPicture(_pic!);
  }

  @override
  void onRemove() {
    _pic?.dispose();
    _pic = null;
    super.onRemove();
  }
}

/// Engenhoca em construção, rascunhos e a bola parada (fora da simulação).
class _BuildLayer extends Component {
  final OficinaGame game;
  _BuildLayer(this.game) : super(priority: 5);

  @override
  void render(Canvas canvas) => paintBuild(game, canvas);

  /// Desenha a bola, as peças e o que está sendo montado. A lupa usa também.
  static void paintBuild(OficinaGame game, Canvas canvas) {
    final g = game.g, i = game.ink.on(canvas);
    if (g.mode == Mode.run) return;
    final bp = g.mode == Mode.edit ? g.cur.ball : g.ball0;
    i.ball(bp.x, bp.y, -math.pi / 2);
    final a = g.action;
    if (g.mode == Mode.edit) {
      if (a != null && a.type == 'edraft') i.editDraft(a);
      i.editSelection();
      return;
    }
    i.parts(g.parts);
    // barras mal postas ficam marcadas em vermelho
    final bad = i.stroke(i.c.goal, 9, .45)..strokeCap = StrokeCap.round;
    for (final q in g.clashMap.keys) {
      i.line(q.a!.x, q.a!.y, q.b!.x, q.b!.y, bad);
    }
    // peças saindo da área verde também
    for (final q in g.outOfZone) {
      if (q.isRod) {
        i.line(q.a!.x, q.a!.y, q.b!.x, q.b!.y, bad);
      } else {
        canvas.drawCircle(Offset(q.c!.x, q.c!.y), q.r, i.stroke(i.c.goal, 6, .5));
      }
    }
    if (a != null && a.type == 'draft') {
      final d = a.d!;
      if (d.isRod) {
        // vermelha quando não vai ser construída: cruzando algo ou com uma ponta fora da área verde
        if (dist(d.a!, d.b!) >= 14 && (!g.level.zone.contains(d.b!) || clashOf(d, [...g.parts, d], g.level, g.ball0) != null)) {
          i.line(d.a!.x, d.a!.y, d.b!.x, d.b!.y, bad);
        }
        i.rod(d.a!.x, d.a!.y, d.b!.x, d.b!.y, d.k, .6);
        i.text('${fmt(dist(d.a!, d.b!) / 100)} m', d.b!.x + 12, d.b!.y - 12, i.c.ink);
      } else if (d.isWheel) {
        i.wheel(d.c!.x, d.c!.y, d.r, d.k, 0, .6);
      } else {
        i.magnet(d.c!.x, d.c!.y, d.r, d.k, false, .6);
      }
      // roda ou ímã que não cabe inteiro na área verde fica vermelho
      if (!d.isRod && !partInZone(d, g.level.zone)) canvas.drawCircle(Offset(d.c!.x, d.c!.y), d.r, i.stroke(i.c.goal, 6, .5));
    }
    if (a != null && a.type == 'band') {
      final r = R.fromPoints(a.a!, a.b!);
      i.dashRect(Rect.fromLTWH(r.x, r.y, r.w, r.h), i.stroke(i.c.accent, 1.5 / g.cam.z), 5, 4);
    }
    // tutorial: onde pôr a roda ou qual barra falta
    final spot = g.tutSpot, tl = g.tutLine;
    if (spot != null) i.dashCircle(Offset(spot.x, spot.y), 28, i.stroke(i.c.accent, 2.5), 6, 6);
    if (tl != null) i.dashLine(Offset(tl.a.x, tl.a.y), Offset(tl.b.x, tl.b.y), i.stroke(i.c.accent, 2.5), 6, 6);
    final sh = g.snapHint;
    if (sh != null) canvas.drawCircle(Offset(sh.x, sh.y), 12, i.stroke(i.c.accent, 2.5));
  }
}

/// Peça da simulação: segue a posição e o ângulo do seu corpo no Box2D.
abstract class _SimBody extends PositionComponent {
  final OficinaGame game;
  final Sim sim;
  _SimBody(this.game, this.sim, int priority) : super(priority: priority);
  Body get body;

  @override
  void update(double dt) {
    final p = sim.pose(body);
    position.setValues(p.x, p.y);
    angle = p.angle;
  }

  @override
  void onMount() {
    super.onMount();
    update(0);
  }
}

class _RodBody extends _SimBody {
  final SimPart b;
  _RodBody(OficinaGame g, Sim s, this.b) : super(g, s, 10);
  @override
  Body get body => b.body;
  @override
  void render(Canvas canvas) => game.ink.on(canvas).rod(-b.halfLen, 0, b.halfLen, 0, b.part.k);
}

class _WheelBody extends _SimBody {
  final SimPart b;
  _WheelBody(OficinaGame g, Sim s, this.b) : super(g, s, 12);
  @override
  Body get body => b.body;
  // os raios giram com a roda; a seta fica parada para ser lida
  @override
  void render(Canvas canvas) {
    final i = game.ink.on(canvas)..wheel(0, 0, b.part.r, b.part.k, b.part.rot, 1, false);
    canvas.save();
    canvas.rotate(-angle);
    i.wheelArrow(0, 0, b.part.r, b.part.k, b.powered ? 1 : .3);
    canvas.restore();
  }
}

class _MagnetBody extends _SimBody {
  final SimPart b;
  _MagnetBody(OficinaGame g, Sim s, this.b) : super(g, s, 13);
  @override
  Body get body => b.body;
  // a letra do polo fica sempre de pé: desfaz a rotação antes de desenhar
  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.rotate(-angle);
    game.ink.on(canvas).magnet(0, 0, b.part.r, b.part.k, false);
    canvas.restore();
  }
}

class _BallBody extends _SimBody {
  _BallBody(OficinaGame g, Sim s) : super(g, s, 11);
  @override
  Body get body => sim.ball;
  @override
  void render(Canvas canvas) => game.ink.on(canvas).ball(0, 0, -math.pi / 2);
}

/// Painel fixo na tela: tempo, velocidade da bola e banner de vitória.
class _Hud extends Component {
  final OficinaGame game;
  _Hud(this.game) : super(priority: 20);

  @override
  void render(Canvas canvas) {
    final g = game.g, s = g.sim;
    if (g.mode == Mode.build) _lens(canvas);
    if (g.mode != Mode.run || s == null) return;
    final i = game.ink.on(canvas);
    final hs = clampD((14 * kW / math.max(1, game.size.x)).roundToDouble(), 14, 30);
    i.text('t = ${fmt(s.t)} s', 16, 12 + hs * 1.2, i.c.ink, size: hs);
    i.text(tr('v(bola) = {v} m/s', {'v': fmt(s.ballSpeed)}), 16, 12 + hs * 2.5, i.c.ink, size: hs);
    var line = 3.8;
    if (g.replaying) {
      i.text('REPLAY', 16, 12 + hs * line, i.c.accent, size: hs);
      line += 1.3;
    }
    if (g.paused || g.speed != 1) {
      final sp = g.speed == 1 ? '' : g.speed == .5 ? '½×' : '¼×';
      i.text([if (g.paused) tr('PAUSADO'), if (sp.isNotEmpty) tr('CÂMERA LENTA {s}', {'s': sp})].join(' · '), 16, 12 + hs * line, i.c.goalText, size: hs);
    }
  }
}

/// Tamanho da lupa, em unidades da tela da bancada (0..kW): o raio [r] do
/// círculo e o aumento [scale] em relação à bancada sem zoom. O que aparece
/// dentro dela cobre um pouco mais que a maior roda (raio 1,2 × [kWheelMaxR]),
/// para ver a roda inteira e a ponta da barra junto. O círculo não passa de 30%
/// da altura da bancada e sempre amplia pelo menos 15% além do zoom da câmera;
/// só com a câmera bem aproximada (perto do máximo) o campo fica menor.
/// [u]: unidades da bancada por pixel de tela.
({double r, double scale}) lensSize(double camZ, double u) {
  const field = kWheelMaxR * 1.2, minScreen = 54.0;
  final lo = minScreen * u, hi = math.max(lo, kH * .3);
  final r = clampD(field * camZ * 1.5, lo, hi);
  return (r: r, scale: math.max(r / field, camZ * 1.15));
}

extension _Lens on _Hud {
  /// Lupa: enquanto o dedo arrasta a ponta de uma barra (ou uma junta), mostra
  /// ampliado o que está embaixo dele. Por padrão fica num canto do alto da
  /// bancada, do lado oposto ao dedo, onde a mão não cobre (veja [LensPos]).
  void _lens(Canvas canvas) {
    final g = game.g, a = g.action;
    if (a == null || !g.lensOn) return;
    final Pt p;
    if (a.type == 'draft' && a.d!.isRod) {
      p = a.d!.b!;
    } else if (a.type == 'drag' && a.refs.isNotEmpty) {
      p = a.refs.first;
    } else {
      return;
    }
    final cam = g.cam;
    final s = Offset((p.x - cam.x) * cam.z, (p.y - cam.y) * cam.z); // onde está o dedo, na bancada
    final u = kW / math.max(1, game.size.x); // unidades da bancada por pixel de tela
    final (:r, :scale) = lensSize(cam.z, u);
    final gap = 46 * u, m = 10 * u;
    Offset c;
    if (g.lensPos == LensPos.finger) {
      c = s.translate(0, -(r + gap)); // acima do dedo; sem espaço, embaixo
      if (c.dy - r < 0) c = s.translate(0, r + gap);
      c = Offset(clampD(c.dx, r, kW - r), c.dy);
    } else {
      final left = Offset(r + m, r + m), right = Offset(kW - r - m, r + m);
      c = switch (g.lensPos) {
        LensPos.left => left,
        LensPos.right => right,
        // do lado oposto ao dedo; se o dedo chegar perto desse canto, troca de lado
        _ => s.dx > kW / 2 ? ((s - left).distance < r * 2.2 ? right : left) : ((s - right).distance < r * 2.2 ? left : right),
      };
      // ligação discreta entre o dedo e a lupa, para saber o que está ampliado
      final ink0 = game.ink.on(canvas);
      canvas.drawCircle(s, 10 * u, ink0.stroke(ink0.c.accent.withValues(alpha: .7), 1.5 * u));
    }
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);
    canvas.translate(-p.x, -p.y);
    final i = game.ink.on(canvas);
    i.grid();
    i.zones(g.cur);
    i.scenery(g.cur, null, rulers: false);
    _BuildLayer.paintBuild(game, canvas);
    canvas.restore();
    final ink = game.ink.on(canvas);
    canvas.drawCircle(c, r, ink.stroke(ink.c.ink, 2 * u));
    final cross = ink.stroke(ink.c.accent, 1.5 * u);
    canvas.drawLine(c.translate(-7 * u, 0), c.translate(7 * u, 0), cross);
    canvas.drawLine(c.translate(0, -7 * u), c.translate(0, 7 * u), cross);
  }
}

/// Recebe os toques na bancada. O toque chega na hora (TapCallbacks); se o
/// dedo andar, o Flame cancela o toque e segue como arraste (DragCallbacks).
/// O arraste tem um id próprio do Flame, então ele é ligado ao toque que
/// começou no mesmo ponto. As posições já vêm em coordenadas da bancada sem
/// zoom (0..1000, 0..560).
class _InputLayer extends PositionComponent with TapCallbacks, DragCallbacks, ScrollCallbacks {
  final OficinaGame game;
  _InputLayer(this.game) : super(size: Vector2(kW, kH));
  GameController get g => game.g;

  final Map<int, Vector2> _taps = {}; // toques em andamento: id -> onde começaram
  final Map<int, int> _dragToTap = {}; // id do arraste -> id do toque
  /// Onde está o dedo de cada arraste: o início mais a soma dos movimentos. A
  /// posição que o Flame entrega em cada movimento não serve: a "final" conta o
  /// último movimento duas vezes, e a peça ficava um passo à frente do dedo.
  final Map<int, Vector2> _dragAt = {};
  final Map<int, int> _orphans = {}; // toque cancelado ainda sem arraste: id -> quadros de espera

  static Pt _pt(Vector2 v) => Pt(v.x, v.y);

  @override
  void onTapDown(TapDownEvent e) {
    game.wake();
    _taps[e.pointerId] = e.localPosition.clone();
    g.pointerDown(e.pointerId, _pt(e.localPosition));
  }

  @override
  void onTapUp(TapUpEvent e) {
    _taps.remove(e.pointerId);
    g.pointerUp(e.pointerId);
  }

  @override
  void onTapCancel(TapCancelEvent e) {
    if (!_dragToTap.containsValue(e.pointerId) && _taps.containsKey(e.pointerId)) _orphans[e.pointerId] = 3;
  }

  @override
  void onDragStart(DragStartEvent e) {
    game.wake();
    super.onDragStart(e);
    // o toque livre mais próximo do início do arraste
    int? best;
    var bd = double.infinity;
    for (final MapEntry(key: id, value: at) in _taps.entries) {
      if (_dragToTap.containsValue(id)) continue;
      final d = at.distanceTo(e.localPosition);
      if (d < bd) {
        bd = d;
        best = id;
      }
    }
    if (best == null) {
      best = -1 - e.pointerId; // arraste sem toque registrado
      g.pointerDown(best, _pt(e.localPosition));
    }
    _orphans.remove(best);
    _dragToTap[e.pointerId] = best;
    _dragAt[e.pointerId] = e.localPosition.clone();
  }

  @override
  void onDragUpdate(DragUpdateEvent e) {
    game.wake();
    final id = _dragToTap[e.pointerId];
    final at = _dragAt[e.pointerId];
    if (id != null && at != null) g.pointerMove(id, _pt(at..add(e.localDelta)));
  }

  @override
  void onDragEnd(DragEndEvent e) {
    super.onDragEnd(e);
    final id = _dragToTap.remove(e.pointerId);
    _dragAt.remove(e.pointerId);
    if (id == null) return;
    _taps.remove(id);
    g.pointerUp(id);
  }

  @override
  void onScroll(ScrollEvent e) {
    game.wake();
    final k = HardwareKeyboard.instance;
    if (k.isControlPressed || k.isMetaPressed) g.zoomAt(_pt(e.localPosition), math.exp(-e.scrollDelta.y * .01));
  }

  @override
  void update(double dt) {
    // toque cancelado que não virou arraste (outro gesto ganhou): solta o ponteiro
    if (_orphans.isEmpty) return;
    for (final id in _orphans.keys.toList()) {
      final n = _orphans[id]! - 1;
      if (n > 0) {
        _orphans[id] = n;
      } else {
        _orphans.remove(id);
        if (!_dragToTap.containsValue(id)) {
          _taps.remove(id);
          g.pointerUp(id);
        }
      }
    }
  }
}

/// O sistema pediu menos movimento (acessibilidade): sem confete nem anéis
/// animados; a vitória fica só com um círculo parado na meta.
bool get reduceMotion => SchedulerBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

/// Desenha as marcas curtas da bancada (veja [FxMark]). Só desenho: nada aqui
/// toca a simulação. As posições do confete vêm de uma conta fixa, sem sorteio.
void drawMarks(Ink i, List<FxMark> marks) {
  if (marks.isEmpty) return;
  final calm = reduceMotion;
  for (final m in marks) {
    final t = (m.age / m.life).clamp(0.0, 1.0);
    final out = 1 - (1 - t) * (1 - t) * (1 - t); // desacelera no fim
    final x = m.at.x, y = m.at.y;
    switch (m.kind) {
      case FxKind.place:
        if (calm) continue;
        i.cv.drawCircle(Offset(x, y), m.amount + 6 + 14 * out, i.stroke(i.c.accent, 3 * (1 - t), .55 * (1 - t)));
      case FxKind.remove:
        if (calm) continue;
        i.cv.drawCircle(Offset(x, y), (m.amount + 10) * (1 - out * .7), i.stroke(i.c.muted, 3 * (1 - t), .5 * (1 - t)));
      case FxKind.bump:
        if (calm) continue;
        // poeira: quatro pontinhos que se afastam e somem
        final r = kBallR + 4 + (10 + 14 * m.amount) * out;
        for (var k = 0; k < 5; k++) {
          final a = math.pi * (.95 + k * .275); // para cima e para os lados
          i.cv.drawCircle(Offset(x + math.cos(a) * r, y + math.sin(a) * r), (2 + 2.5 * m.amount) * (1 - t), i.fill(i.c.muted, .7 * (1 - t)));
        }
      case FxKind.win:
        if (calm) {
          i.cv.drawCircle(Offset(x, y), kBallR + 16, i.stroke(i.c.medal, 4, (1 - t * t)));
          continue;
        }
        // anel que se abre e confete nas cores das peças
        i.cv.drawCircle(Offset(x, y), kBallR + 8 + 90 * out, i.stroke(i.c.medal, 6 * (1 - t), 1 - t));
        final cols = [i.c.medal, i.c.zone, i.c.accent, i.c.cw, i.c.ccw, i.c.goal];
        for (var k = 0; k < 18; k++) {
          final a = k * 2.399963 + .3; // ângulo áureo: espalha sem sortear
          final sp = 80 + 70 * ((k * 37) % 11) / 10;
          final px = x + math.cos(a) * sp * out;
          final py = y + math.sin(a) * sp * out + 60 * t * t; // cai um pouco no fim
          final sz = 9.0 + (k % 3) * 3;
          i.cv.save();
          i.cv.translate(px, py);
          i.cv.rotate(a + t * 6);
          i.cv.drawRect(Rect.fromCenter(center: Offset.zero, width: sz, height: sz * .6), i.fill(cols[k % cols.length], 1 - t * t));
          i.cv.restore();
        }
    }
  }
}
