// Estado e regras do jogo. A interface só lê daqui e repassa toques e botões.
//
// O controlador é montado em partes, cada uma num arquivo:
//   build_tools.dart   construção, seleção e encaixe
//   camera_input.dart  câmera, zoom e toques na bancada
//   run_control.dart   simulação, pausa, câmera lenta, rastro e vitória
//   level_editor.dart  editor de fases
//   tutorial.dart      tutorial guiado da primeira fase
// O progresso (medalhas, recordes, fases liberadas) fica em progress.dart.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/challenge.dart';
import '../core/clash.dart';
import '../core/daily.dart';
import '../core/detmath.dart';
import '../core/i18n.dart';
import '../core/levels.dart';
import '../core/model.dart';
import '../core/share.dart';
import '../core/sim.dart';
import '../net/backend.dart';
import '../net/telemetry.dart';
import 'account.dart';
import 'fx.dart';
import 'progress.dart';
import 'storage.dart';

part 'build_tools.dart';
part 'camera_input.dart';
part 'level_editor.dart';
part 'run_control.dart';
part 'tutorial.dart';

enum Mode { build, run, edit }

/// Onde ficam as peças e as ferramentas: automático (na lateral com a tela deitada),
/// sempre na lateral ou sempre embaixo.
enum PanelSide { auto, side, bottom }

/// Onde a lupa aparece: num canto do alto, do lado oposto ao dedo (auto), sempre
/// num canto, ou logo acima do dedo.
enum LensPos { auto, left, right, finger }

const kHints = {
  'rod': 'Arraste para criar uma barra. Solte perto de uma junta para conectar.',
  'water': 'Barra de borracha: o corpo atravessa tudo, inclusive outras barras; só as pontas batem, até no chão.',
  'cw': 'Toque para uma roda horária; arraste para mudar o tamanho. O motor só gira com o centro preso a alguma coisa.',
  'ccw': 'Toque para uma roda anti-horária; arraste para mudar o tamanho. O motor só gira com o centro preso a alguma coisa.',
  'free': 'Roda sem motor: gira quando é puxada ou empurrada. Toque para colocar; arraste para mudar o tamanho.',
  'magN': 'Toque para pôr um ímã norte. Ele atrai sul e repele norte.',
  'magS': 'Toque para pôr um ímã sul. Ele atrai norte e repele sul.',
  'move': 'Arraste a bola ou uma junta. Peças presas nela vão junto.',
  'select': 'Toque nas peças ou arraste um retângulo para selecionar. Arraste a seleção para mover.',
  'del': 'Toque numa peça para apagar.',
};
const kEHints = {
  'eselect': 'Toque num elemento para selecionar. Arraste para mover; arraste as bolinhas para mudar o tamanho.',
  'block': 'Arraste para desenhar um bloco.',
  'crate': 'Arraste para desenhar uma caixa solta. Ela cai, pode ser empurrada e aperta botões.',
  'hill': 'Arraste para desenhar um morro: a largura é a base, a altura é o topo.',
  'plat': 'Arraste para desenhar uma plataforma. Inclinada, vira rampa.',
  'lift': 'Arraste do ponto de partida até o ponto de chegada do elevador.',
  'seesaw': 'Arraste para desenhar a prancha. O eixo fica no meio.',
  'door': 'Arraste para desenhar a porta. Ela abre quando algo pisa num botão.',
  'button': 'Toque para pôr um botão. Qualquer botão abre todas as portas. Sem botões, as portas abrem e fecham sozinhas.',
  'zone': 'Arraste para redesenhar a área de construção.',
  'goal': 'Arraste para redesenhar a área vermelha da meta.',
  'ball': 'Toque para posicionar a bola. Na área de construção, quem joga pode mudá-la de lugar; fora dela, a bola fica fixa.',
  'magN': 'Toque para pôr um ímã fixo norte.',
  'magS': 'Toque para pôr um ímã fixo sul.',
  'edel': 'Toque num elemento do cenário para apagar.',
};

/// Número com [d] casas: vírgula em português, ponto em inglês.
String fmt(double n, [int d = 2]) {
  final s = n.toStringAsFixed(d);
  return lang == Lang.pt ? s.replaceAll('.', ',') : s;
}

class Cam {
  double x, y, z;
  Cam([this.x = 0, this.y = 0, this.z = 1]);
}

/// Ação em andamento com o dedo/mouse.
class Act {
  final String type; // pan | drag | selmove | band | draft | edraft
  Pt? last, start, a, b;
  Part? q, d;
  bool onBall = false, moved = false;
  List<Pt> refs = [];
  List<(Pt, double, double)> followers = [];
  List<(Pt, double, double)> orig = [];
  ({double x0, double x1, double y0, double y1})? bb;
  String? et;
  Pt? down;
  Map<Part, String> clash0 = const {}; // barras que já estavam mal postas antes do arraste
  Set<Part> out0 = const {}; // peças que já estavam fora da área verde antes do arraste
  double inset = 0; // raio da roda ou ímã cujo centro está sendo arrastado
  Act(this.type);
}

class WinInfo {
  final bool replay;
  final double t;
  final int n, c;
  final Map<String, bool> m;
  final List<String> fresh;
  final Targets tg;
  final String? unlocked; // nome da fase que esta vitória liberou
  final Set<String> badges, freshBadges; // desafios extras: todos os da fase e os ganhos agora
  final Level? next; // próxima fase pronta, se já liberada
  WinInfo(this.replay, this.t, this.n, this.c, this.m, this.fresh, this.tg,
      {this.unlocked, this.badges = const {}, this.freshBadges = const {}, this.next});
}

/// Estado que todas as partes compartilham, e o que uma parte usa da outra.
abstract class GameState extends ChangeNotifier {
  final Store store;
  final Progress progress;
  GameState(this.store) : progress = Progress(store);

  late Level level;
  Mode mode = Mode.build;
  List<Part> parts = [];
  Pt ball0 = Pt(0, 0);
  Act? action;
  Level? editLevel;
  Cam cam = Cam();
  String hint = '';
  bool hintWin = false;
  double viewWidth = kW; // largura da bancada na tela, para o raio de encaixe

  Level get cur => mode == Mode.edit ? editLevel! : level;

  // ---------- opções (ficam salvas no aparelho) ----------
  late PanelSide panelSide = PanelSide.values.firstWhere((v) => v.name == store.get<String>('ui-panel', 'auto'), orElse: () => PanelSide.auto);
  late bool soundOn = store.get<bool>('sound', true);
  late bool lensOn = store.get<bool>('lens', true);
  late LensPos lensPos = LensPos.values.firstWhere((v) => v.name == store.get<String>('lens-pos', 'auto'), orElse: () => LensPos.auto);
  late bool vibeOn = store.get<bool>('vibe', true);

  /// Volume dos sons, de 0 a 1.
  late double volume = store.get<num>('volume', .8).toDouble().clamp(0.0, 1.0);

  /// Idioma: 'auto' (o do aparelho), 'pt' ou 'en'.
  late String langPref = store.get<String>('lang', 'auto');

  /// Idioma do aparelho (os testes trocam para não depender da máquina).
  static String Function() deviceLanguage = () => PlatformDispatcher.instance.locale.languageCode;

  /// Aplica a opção de idioma; [device] é o código do idioma do aparelho.
  void applyLang([String? device]) {
    lang = switch (langPref) {
      'pt' => Lang.pt,
      'en' => Lang.en,
      _ => langFor(device ?? deviceLanguage()),
    };
  }

  void setLang(String pref) {
    langPref = pref;
    store.set('lang', pref);
    applyLang();
    // a dica da linha de baixo passa para o idioma novo
    say(mode == Mode.edit ? tr(kEHints[etoolName] ?? '') : tr(kHints[tool]!));
    notifyListeners();
  }

  String get etoolName;

  void setLens(bool on) {
    lensOn = on;
    store.set('lens', on);
    notifyListeners();
  }

  void setLensPos(LensPos v) {
    lensPos = v;
    store.set('lens-pos', v.name);
    notifyListeners();
  }

  void setPanelSide(PanelSide v) {
    panelSide = v;
    store.set('ui-panel', v.name);
    notifyListeners();
  }

  void setSound(bool on) {
    soundOn = on;
    store.set('sound', on);
    if (on) fx(Sfx.tap);
    notifyListeners();
  }

  /// Muda o volume; [preview] toca um som de teste (ao soltar o controle).
  void setVolume(double v, {bool preview = false}) {
    volume = v.clamp(0.0, 1.0);
    store.set('volume', volume);
    if (preview) fx(Sfx.place);
    notifyListeners();
  }

  void setVibe(bool on) {
    vibeOn = on;
    store.set('vibe', on);
    if (on) fx(Sfx.tap);
    notifyListeners();
  }

  /// Saída de sons e vibração; a interface liga (nos testes fica muda).
  void Function(Sfx s, {required bool sound, required bool vibe, double amount, double volume})? fxOut;

  /// Métricas e erros (nulo nos testes e sem servidor); a opção fica nas Opções.
  Telemetry? telemetry;

  /// Métricas de uso (anônimas; veja net/telemetry.dart). Nulo: não anota nada.
  void Function(String name, {String? level, Map<String, Object?> props})? trackOut;

  /// Pede um quadro novo da bancada sem avisar a tela inteira (a câmera mudou).
  VoidCallback? redrawOut;
  void track(String name, {String? level, Map<String, Object?> props = const {}}) => trackOut?.call(name, level: level, props: props);
  void fx(Sfx s, [double amount = 1]) {
    if (soundOn || vibeOn) fxOut?.call(s, sound: soundOn, vibe: vibeOn, amount: amount, volume: volume);
  }

  // ---------- efeitos visuais curtos (só desenho; não entram na física) ----------
  /// Marcas na bancada: o anel de uma peça posta ou apagada, a batida da bola e a
  /// explosão da vitória. A bancada envelhece e apaga cada uma (veja OficinaGame).
  final List<FxMark> marks = [];

  void mark(FxKind kind, Pt at, [double amount = 1]) {
    marks.add(FxMark(kind, Pt(at.x, at.y), amount));
    if (marks.length > 32) marks.removeAt(0);
  }

  /// A bola conta como eixo e ponto de encaixe? Não numa fase com bola solta.
  Pt? get hubBall => level.looseBall ? null : ball0;

  void say(String msg, [bool win = false]) {
    hint = msg;
    hintWin = win;
  }

  /// Mostra uma mensagem na linha de dicas e avisa a interface.
  void tell(String msg) {
    say(msg);
    notifyListeners();
  }

  /// Recusa uma ação: mensagem e o som de erro.
  void _deny(String msg) {
    say(msg);
    fx(Sfx.error);
  }

  /// Testando uma fase do editor: a bancada mostra o rascunho, sem guardar progresso.
  bool testing = false;

  void _saveBuild() {
    if (!testing) progress.saveBuild(level.id!, parts, ball0);
  }

  // implementados nas partes
  String get tool;
  void setTool(String t);
  bool get watching;
  void selectLevel(String id);
  void stop({bool quiet = false});
  void _clearUndo();
  void _clearTrail();
  void _fitTool();
  void _testWon(double t, int n, int c);
  void _solvedCommunity(double t, List<Part> parts, Pt ball);
  double snapRadius();
  void _clearSel();
  void _cancelBuildAction();
  void _buildDown(Pt p);
  void _buildMove(Pt p);
  void _buildUp();
  void _editDown(Pt p);
  void _editMove(Pt p);
  void _editUp();
}

/// Uma vitória que pode virar a solução da pessoa na fase da comunidade, e a
/// solução guardada hoje (para comparar no painel).
typedef SolutionChoice = ({String levelId, double t, List<Part> parts, Pt ball, ({double t, int n, int c}) current});

class GameController extends GameState with _BuildTools, _CameraInput, _RunControl, _LevelEditor, _Tutorial {
  GameController(super.store) {
    applyLang();
    final id = progress.currentId;
    final lv = id == null ? null : progress.find(id);
    selectLevel(lv != null && progress.isUnlocked(lv.id!) ? lv.id! : 'l1');
    // salvamento: avisa quando algo estava danificado ou quando não dá para gravar
    if (store.recovered.isNotEmpty) {
      say(tr('Parte do progresso salvo estava danificada; o jogo usou a cópia de segurança.'));
    }
    store.onWriteError = () => tell(tr('Não deu para salvar no aparelho (sem espaço ou bloqueado). O progresso desta sessão pode se perder.'));
  }

  String get countText =>
      mode == Mode.edit ? tr('editando fase') : tr('{n}/{max} peças · custo \${c}', {'n': parts.length, 'max': kLimit, 'c': costOf(parts)});

  Map<String, dynamic>? get best => progress.bestOf(level.id!);

  /// Abre uma fase da comunidade para jogar (fica entre as visitadas, não nas próprias).
  String playCommunity(CommunityLevel c) {
    community = c;
    final lv = Level.fromJson(c.data)..name = c.name.isEmpty ? c.data['name']?.toString() ?? '' : c.name;
    final id = progress.visitLevel(c.id, lv);
    chooseLevel(id);
    return id;
  }

  /// A última fase da comunidade aberta (autor, joinhas, soluções).
  CommunityLevel? community;

  /// Id na nuvem da fase da comunidade aberta (nulo se não é da comunidade).
  String? get communityId => progress.isCommunity(level.id) ? level.id!.substring(1) : null;

  /// Assiste a uma solução de uma fase da comunidade (sem conta e sem jogar a fase antes).
  void watchSolution(CommunityLevel c, Solution sol) {
    final shown = Level.fromJson(c.data)
      ..id = 'replay'
      ..name = c.name;
    final b = Pt.fromJson(sol.data['ball']);
    watchReplay(shown, normalizeParts(sol.data['parts'], shown), b == null ? shown.ball.copy() : Pt(rnd(b.x), rnd(b.y)));
    notifyListeners();
  }

  /// Venceu uma fase da comunidade: a engenhoca entra na lista de soluções dela.
  /// Fase pronta ou desafio do dia: o resultado vai para o ranking.
  /// Vitória numa fase da comunidade que não entrou na lista porque a solução
  /// guardada da pessoa é melhor: o painel oferece "Usar como minha solução".
  SolutionChoice? solutionChoice;

  @override
  void _solvedCommunity(double t, List<Part> parts, Pt ball) {
    final id = communityId;
    solutionChoice = null;
    if (id != null) unawaited(_sendCommunitySolution(id, t, List.of(parts), ball.copy()));
    final key = rankingKey;
    if (key != null) unawaited(account?.sendRanking(key, t, parts, ball));
  }

  // ---------- desafio do dia e ranking ----------
  /// O dia de hoje em Brasília (troca à meia-noite; nos testes dá para fixar).
  DateTime Function() now = DateTime.now;
  String get today => dayOf(now());

  /// A fase pronta do desafio de hoje.
  Level get dailyLevel => dailyBase(today);

  /// Abre o desafio do dia: a fase pronta de hoje, aberta para todos (mesmo sem
  /// conta e mesmo que ainda esteja bloqueada), sem mexer no progresso dela.
  String playDaily() {
    final day = today, base = dailyBase(day);
    final lv = Level.fromJson(base.toJson())..name = base.name;
    final id = progress.visitLevel(dailyLocalId(day).substring(1), lv, prefix: 'd');
    selectLevel(id);
    track('desafio_do_dia', level: base.id);
    return id;
  }

  /// A fase aberta é o desafio do dia (de hoje ou de outro dia ainda aberto)?
  bool get isDaily => isDailyId(level.id);

  /// Chave do ranking da fase aberta: fase pronta ("l12"), desafio do dia
  /// ("d2026-12-10:l42") ou nula (fase própria, da comunidade ou replay).
  String? get rankingKey {
    final id = level.id;
    if (isDailyId(id)) return dailyKey(id!.substring(1));
    // fase pronta aberta por um desafio ("bl12"): o resultado vale para o ranking dela
    if (id != null && id.startsWith('b') && isBuiltin(id.substring(1))) return id.substring(1);
    return isBuiltin(id) ? id : null;
  }

  // ---------- "bata meu tempo" ----------
  /// O último desafio aceito (por link ou revanche).
  Challenge? challenge;

  /// O desafio, se ele vale para a fase aberta.
  Challenge? get activeChallenge {
    final ch = challenge;
    if (ch == null) return null;
    if (ch.community) return communityId != null && community?.code == ch.code ? ch : null;
    final id = level.id;
    return id == ch.level || id == 'b${ch.level}' ? ch : null;
  }

  /// Aceita um desafio. Fase pronta: abre a fase de verdade, se já estiver
  /// liberada; senão abre uma visita a ela (como o desafio do dia), aberta para
  /// todos sem mexer no progresso. Fase da comunidade: quem chamou abre a página
  /// da fase, e o desafio passa a valer quando a pessoa jogar.
  void acceptChallenge(Challenge ch) {
    challenge = ch;
    track('desafio_aceito', level: ch.community ? null : ch.level, props: {'comunidade': ch.community});
    if (!ch.community) {
      if (mode == Mode.run) stop();
      final id = ch.level;
      if (progress.isUnlocked(id) && !progress.needsAccount(id)) {
        selectLevel(id);
      } else {
        final base = progress.find(id)!;
        selectLevel(progress.visitLevel(id, Level.fromJson(base.toJson())..name = base.name, prefix: 'b'));
      }
    }
    notifyListeners();
  }

  /// "Desafio de fulano: termine em menos de 3,21 s."
  String challengeText(Challenge ch) => ch.by.isEmpty
      ? tr('Desafio: chegue à meta em menos de {t} s.', {'t': fmt(ch.t)})
      : tr('Desafio de {p}: chegue à meta em menos de {t} s.', {'p': ch.by, 't': fmt(ch.t)});

  /// O desafio "Bata meu tempo" desta fase, com o melhor tempo da pessoa nela
  /// (o desta vitória ou o recorde). Nulo quando a fase não dá para desafiar
  /// (fase própria, testando no editor, replay).
  Challenge? myChallenge(double t) {
    if (testing || watching) return null;
    final key = rankingKey;
    String? lv;
    if (key != null) {
      lv = key.startsWith('d') ? key.substring(key.indexOf(':') + 1) : key;
    } else if (communityId != null && community != null) {
      lv = 'f:${community!.code}';
    }
    if (lv == null) return null;
    final rec = progress.recordOf(level.id!)['t'];
    final me = account?.signedIn == true ? account?.me : null;
    return Challenge(lv, rec is num ? math.min(rec.toDouble(), t) : t, me == null || me.nickname.isEmpty ? '' : handleOf(me));
  }

  Future<void> _sendCommunitySolution(String id, double t, List<Part> parts, Pt ball) async {
    final a = account;
    if (a == null || await a.sendSolution(id, t, parts, ball) != false) return;
    final cur = await a.mySolution(id);
    // só oferece se a pessoa ainda está no painel desta vitória
    if (cur == null || communityId != id || winInfo == null || winInfo!.t != t) return;
    solutionChoice = (levelId: id, t: t, parts: parts, ball: ball, current: cur);
    notifyListeners();
  }

  /// Troca a solução guardada desta fase pela desta vitória (escolha da pessoa).
  Future<void> useThisSolution() async {
    final ch = solutionChoice, a = account;
    if (ch == null || a == null) return;
    final err = await a.replaceSolution(ch.levelId, ch.t, ch.parts, ch.ball);
    if (err == null) {
      solutionChoice = null;
      say(tr('Pronto: esta é agora a sua solução nesta fase.'), true);
    } else {
      say(tr(err));
    }
    notifyListeners();
  }

  /// Assiste a um resultado do ranking (só para quem já venceu a fase; a tela confere).
  void watchRanked(Level base, Solution sol) {
    final shown = Level.fromJson(base.toJson())
      ..id = 'replay'
      ..name = base.name;
    final b = Pt.fromJson(sol.data['ball']);
    watchReplay(shown, normalizeParts(sol.data['parts'], shown), b == null ? shown.ball.copy() : Pt(rnd(b.x), rnd(b.y)));
    notifyListeners();
  }

  /// Textos das medalhas da fase atual: (ganhou, rótulo, recorde).
  List<(bool, String, String)> get medalChips {
    final tg = level.targets, m = progress.medalsOf(level.id!), r = progress.recordOf(level.id!);
    final out = <(bool, String, String)>[];
    final none = tr('Ainda sem recorde');
    if (tg.t != null) {
      out.add((m['t'] ?? false, tr('Tempo ≤ {v} s', {'v': fmt(tg.t!, 1)}), r['t'] != null ? tr('Seu recorde: {v} s', {'v': fmt((r['t'] as num).toDouble())}) : none));
    }
    if (tg.n != null) out.add((m['n'] ?? false, tr('Peças ≤ {v}', {'v': tg.n}), r['n'] != null ? tr('Seu recorde: {v} peças', {'v': r['n']}) : none));
    if (tg.c != null) out.add((m['c'] ?? false, tr('Custo ≤ \${v}', {'v': tg.c}), r['c'] != null ? tr('Seu recorde: \${v}', {'v': r['c']}) : none));
    return out;
  }

  // ---------- fases ----------
  @override
  void selectLevel(String id) {
    level = progress.find(id) ?? kBuiltin[0];
    progress.currentId = level.id;
    progress.markSeen(level.id!);
    final saved = progress.savedBall(level.id!);
    ball0 = saved != null && level.zone.contains(saved) ? saved : level.ball.copy();
    parts = progress.savedParts(level.id!) ?? (level.id == 'l1' ? sampleFor(level, ball0) ?? [] : []);
    _clearUndo();
    _clearSel();
    _clearTrail();
    _fitTool();
    cam = Cam();
    say(level.tip.isNotEmpty ? tr(level.tip) : tr(kHints[tool]!));
    notifyListeners();
  }

  /// Conta do jogador (nula nos testes e quando o jogo não tem servidor).
  Account? account;

  /// Redesenha a tela depois de uma mudança de fora (a conta entrou ou saiu).
  void refresh() {
    if (!progress.isUnlocked(level.id!) && mode == Mode.build && !testing) selectLevel('l1');
    notifyListeners();
  }

  static String get needsAccountText => tr('Entre na sua conta para jogar a partir da fase {n}.', {'n': kGuestLevels + 1});

  /// Troca de fase pela lista. Fases bloqueadas avisam o que falta.
  void chooseLevel(String id) {
    if (progress.needsAccount(id)) {
      _deny(needsAccountText);
      return notifyListeners();
    }
    final b = progress.blocker(id);
    if (b != null) {
      _deny(tr('Fase bloqueada: conclua "{b}" para liberar.', {'b': tr(b.name)}));
      return notifyListeners();
    }
    if (mode == Mode.run) stop();
    selectLevel(id);
    track('fase', level: id);
  }

  // ---------- compartilhar ----------
  String currentCode() => encodeShare(level, parts, ball0);

  /// Link para esta fase e a engenhoca atual (o código vai depois do #, não sai do aparelho
  /// até alguém abrir o link).
  String linkFor(String pageUrl) => '$pageUrl#c=${linkCode(level, parts, ball0)}';

  /// Link de replay: quem abre só assiste a esta engenhoca rodando, no jogo,
  /// sem conta e sem precisar ter liberado a fase.
  String replayLinkFor(String pageUrl, List<Part> ps, Pt ball) => '$pageUrl#c=${linkCode(level, ps, ball, replay: true)}';

  /// Abre um código ou link recebido. Verdadeiro quando a fase ficou aberta na bancada.
  bool importCode(String code) {
    final i = code.indexOf('#c=');
    Map<String, dynamic> o;
    Level? lv;
    try {
      if (i >= 0) code = Uri.decodeComponent(code.substring(i + 3));
      o = decodeShare(code);
      // fase pronta pela referência; senão a fase vem no código (ou o código é a própria fase)
      final ref = o['ref'];
      if (!(ref is String && isBuiltin(ref))) {
        final m = o['level'] is Map ? o['level'] : o;
        if (m is! Map || !(m.containsKey('zone') || m.containsKey('goal'))) throw const FormatException('sem fase');
        lv = Level.fromJson(m);
      }
    } catch (_) {
      _deny(tr('Código inválido. Cole o link ou o código completo (começa por OG1:).'));
      notifyListeners();
      return false;
    }
    track('link', level: o['ref'] is String ? o['ref'] as String : null, props: {'replay': o['replay'] == true});
    // replay: só assistir; não guarda a fase nem confere se ela está liberada
    if (o['replay'] == true) {
      final shown = lv ?? progress.find(o['ref'] as String)!;
      if (lv != null) shown.id = 'replay';
      final b = Pt.fromJson(o['ball']);
      final ball = b == null ? shown.ball.copy() : Pt(rnd(b.x), rnd(b.y));
      watchReplay(shown, normalizeParts(o['parts'], shown), ball);
      notifyListeners();
      return true;
    }
    if (mode == Mode.run) stop();
    final id = lv == null ? o['ref'] as String : progress.importLevel(lv);
    lv = progress.find(id)!;
    final hasParts = o['parts'] is List;
    if (hasParts) {
      final b = Pt.fromJson(o['ball']);
      final ball = b == null ? null : Pt(rnd(b.x), rnd(b.y));
      progress.importBuild(id, normalizeParts(o['parts'], lv), ball != null && lv.zone.contains(ball) ? ball : null);
    }
    if (progress.needsAccount(id)) {
      say(tr('A engenhoca de "{lv}" ficou guardada. Entre na sua conta para jogar esta fase.', {'lv': tr(lv.name)}));
      notifyListeners();
      return false;
    }
    final blocker = progress.blocker(id);
    if (blocker != null) {
      say(tr('A engenhoca de "{lv}" ficou guardada, mas a fase ainda está bloqueada: conclua "{b}" para liberar.', {'lv': tr(lv.name), 'b': tr(blocker.name)}));
      notifyListeners();
      return false;
    }
    selectLevel(id);
    say(tr(hasParts ? 'Código importado: fase "{lv}" com a engenhoca. Toque em Rodar.' : 'Código importado: fase "{lv}".', {'lv': tr(lv.name)}));
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    sim?.dispose();
    super.dispose();
  }
}
