// Sons sintetizados com Web Audio: nenhum arquivo para baixar, e funciona offline.
//
// Mixagem: todo som passa por um volume geral (a opção de Volume) e por um
// compressor que segura os picos, para que vários sons juntos (a fanfarra da
// medalha, batidas da bola em sequência) não estourem nem distorçam.
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

web.AudioContext? _ctx;
web.GainNode? _master;
double _volume = .64; // 0,8 ao quadrado (o padrão da opção)

/// Contexto de áudio criado no primeiro som (depois de um toque, como o navegador exige).
web.AudioContext? get _ac {
  if (_ctx == null) {
    final ac = web.AudioContext();
    final comp = ac.createDynamicsCompressor();
    comp.threshold.value = -10;
    comp.knee.value = 6;
    comp.ratio.value = 12;
    comp.attack.value = .003;
    comp.release.value = .15;
    _master = ac.createGain()..gain.value = _volume;
    _master!.connect(comp);
    comp.connect(ac.destination);
    _ctx = ac;
  }
  if (_ctx!.state == 'suspended') _ctx!.resume().toDart.catchError((_) => null);
  return _ctx;
}

/// Volume geral, de 0 a 1. Vai ao quadrado: assim o controle muda o volume de
/// um jeito uniforme em todo o curso (o ouvido percebe o volume em escala log).
void setVolume(double v) {
  final x = v.clamp(0.0, 1.0);
  _volume = x * x;
  _master?.gain.value = _volume;
}

final _rng = math.Random();
final _last = <String, double>{};

/// Um tom: forma de onda, frequência inicial e final, duração, volume e atraso.
void _tone(
  String type,
  double f0,
  double f1,
  double dur,
  double vol, [
  double delay = 0,
  double? cutoff,
]) {
  final ac = _ac, out0 = _master;
  if (ac == null || out0 == null) return;
  final t = ac.currentTime + delay;
  final osc = ac.createOscillator()..type = type;
  osc.frequency.setValueAtTime(f0, t);
  osc.frequency.exponentialRampToValueAtTime(f1, t + dur);
  final g = ac.createGain();
  g.gain.setValueAtTime(0.0001, t);
  g.gain.exponentialRampToValueAtTime(math.max(vol, 0.0002), t + 0.008);
  g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  web.AudioNode out = g;
  if (cutoff != null) {
    final lp = ac.createBiquadFilter()..type = 'lowpass';
    lp.frequency.value = cutoff;
    g.connect(lp);
    out = lp;
  }
  osc.connect(g);
  out.connect(out0);
  osc.start(t);
  osc.stop(t + dur + 0.02);
}

/// Toca o som [name]. [amount] (0 a 1) é a força do acontecimento, usada nas
/// batidas da bola: batida forte soa mais alto e mais grave.
void play(String name, [double amount = 1]) {
  final ac = _ac;
  if (ac == null) return;
  // o mesmo som repetido quase junto vira um só (evita o efeito "metralhadora")
  final now = ac.currentTime, gap = name == 'bump' ? .07 : .03;
  if (now - (_last[name] ?? -1) < gap) return;
  _last[name] = now;
  // variação pequena de altura nos sons que se repetem muito
  final p = switch (name) {
    'tap' ||
    'place' ||
    'remove' ||
    'bump' => 1 + (_rng.nextDouble() - .5) * .08,
    _ => 1.0,
  };
  switch (name) {
    case 'tap':
      _tone('sine', 1400 * p, 1100 * p, 0.04, 0.05);
    case 'place': // batida de madeira
      _tone('triangle', 320 * p, 140 * p, 0.09, 0.28);
      _tone('square', 900 * p, 500 * p, 0.025, 0.03, 0, 2000);
    case 'remove':
      _tone('triangle', 520 * p, 180 * p, 0.13, 0.18);
    case 'undo':
      _tone('triangle', 300, 520, 0.1, 0.14);
    case 'bump': // a bola bate em alguma coisa: "toc" abafado
      final a = amount.clamp(0.0, 1.0);
      final f = (260 - 90 * a) * p;
      _tone('triangle', f, f * .55, 0.07 + .05 * a, .05 + .17 * a, 0, 900);
    case 'start': // motor ligando
      _tone('sawtooth', 70, 180, 0.32, 0.09, 0, 900);
    case 'stop':
      _tone('sawtooth', 170, 60, 0.22, 0.08, 0, 700);
    case 'error':
      _tone('square', 160, 150, 0.07, 0.06, 0, 1200);
      _tone('square', 160, 150, 0.07, 0.06, 0.1, 1200);
    case 'win':
      for (final (i, f) in [523.25, 659.25, 783.99, 1046.5].indexed) {
        _tone('triangle', f, f, 0.22, 0.16, i * 0.09);
      }
    case 'medal':
      for (final (i, f) in [523.25, 659.25, 783.99, 1046.5, 1318.5].indexed) {
        _tone('triangle', f, f, 0.24, 0.16, i * 0.08);
      }
      _tone('sine', 2093, 2093, 0.5, 0.06, 0.42);
  }
}
