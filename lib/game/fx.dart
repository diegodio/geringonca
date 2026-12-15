// Sons e vibração do jogo. O controlador só diz o que aconteceu (Sfx);
// aqui isso vira um som curto sintetizado e uma vibração leve.
import 'package:flutter/services.dart';

import '../core/model.dart';

import 'sound/sound_stub.dart'
    if (dart.library.js_interop) 'sound/sound_web.dart'
    as sound;

/// O que aconteceu, do ponto de vista de quem joga.
enum Sfx {
  tap, // trocar de ferramenta, ligar uma opção
  place, // peça posta na bancada
  remove, // peça apagada
  undo,
  start, // rodar
  stop, // parar
  win, // bola na meta
  medal, // vitória com medalha ou desafio novo
  error, // ação recusada
  bump, // a bola bate com força em alguma coisa (só som; força em "amount")
}

/// Toca o som e a vibração de [s], conforme as opções ligadas. [amount] (0 a 1)
/// é a força do acontecimento; [volume] (0 a 1) é a opção de Volume.
void playFx(
  Sfx s, {
  required bool sound,
  required bool vibe,
  double amount = 1,
  double volume = .8,
}) {
  if (sound) _sound(s, amount, volume);
  // batidas da bola não vibram: seriam demais
  if (vibe && s != Sfx.bump) _vibe(s);
}

void _sound(Sfx s, double amount, double volume) {
  try {
    sound.setVolume(volume);
    sound.play(s.name, amount);
  } catch (_) {} // sem áudio no aparelho: segue em silêncio
}

void _vibe(Sfx s) {
  final Future<void> Function() f = switch (s) {
    Sfx.tap || Sfx.undo => HapticFeedback.selectionClick,
    Sfx.place || Sfx.remove || Sfx.stop => HapticFeedback.lightImpact,
    Sfx.start => HapticFeedback.mediumImpact,
    Sfx.error => HapticFeedback.heavyImpact,
    Sfx.win || Sfx.medal => HapticFeedback.vibrate,
    Sfx.bump => HapticFeedback.selectionClick,
  };
  f().catchError((_) {});
}

/// Tipos de marca visual na bancada (veja [FxMark]).
enum FxKind {
  place, // anel pequeno onde a peça entrou
  remove, // anel que encolhe onde a peça saiu
  bump, // poeira onde a bola bateu com força
  win, // explosão de confete onde a bola entrou na meta
}

/// Efeito visual curto na bancada. Só desenho: nunca entra na física.
/// [age] conta o tempo real (não o da simulação), em segundos.
class FxMark {
  final FxKind kind;
  final Pt at;
  final double amount;
  double age = 0;
  FxMark(this.kind, this.at, this.amount);

  /// Quanto tempo a marca fica na tela, em segundos.
  double get life => switch (kind) {
    FxKind.place => .32,
    FxKind.remove => .28,
    FxKind.bump => .35,
    FxKind.win => 1.1,
  };
  bool get done => age >= life;
}
