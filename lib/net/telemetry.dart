// Métricas de uso e registro de erros, anônimos.
//
// O aparelho ganha um código aleatório (não ligado à conta, ao nome nem ao
// e-mail). Os eventos vão em lotes, alguns segundos depois, e na hora quando o
// jogo vai para o fundo. Sem internet, o lote se perde: o jogo não espera nem
// trava por causa disso. Dá para desligar nas Opções ("Estatísticas anônimas").
import 'dart:async';
import 'dart:math' as math;

import '../game/storage.dart';
import 'backend.dart';

class Telemetry {
  final Backend? backend;
  final Store store;
  final String version, platform;

  /// Quanto tempo esperar para juntar eventos num envio só.
  final Duration delay;
  Telemetry(this.backend, this.store, {required this.version, required this.platform, this.delay = const Duration(seconds: 10)});

  /// Código aleatório deste aparelho (16 letras), criado na primeira vez.
  late final String device = () {
    final saved = store.get<String>('device', '');
    if (saved.isNotEmpty) return saved;
    final r = math.Random.secure();
    final id = List.generate(16, (_) => '0123456789abcdef'[r.nextInt(16)]).join();
    store.set('device', id);
    return id;
  }();

  late bool enabled = store.get<bool>('stats', true);

  void setEnabled(bool on) {
    enabled = on;
    store.set('stats', on);
    if (!on) _queue.clear();
  }

  bool get _active => enabled && backend != null;

  final List<Map<String, dynamic>> _queue = [];
  Timer? _timer;

  /// Anota um evento. [props] são números e textos curtos (nunca dados pessoais).
  void event(String name, {String? level, Map<String, Object?> props = const {}}) {
    if (!_active) return;
    _queue.add({
      'device': device,
      'name': name.length > 40 ? name.substring(0, 40) : name,
      if (level != null) 'level': level.length > 40 ? level.substring(0, 40) : level,
      'props': props,
      'version': version,
      'platform': platform,
    });
    if (_queue.length >= 25) {
      unawaited(flush());
    } else {
      _timer ??= Timer(delay, () => unawaited(flush()));
    }
  }

  /// Manda agora o que está esperando.
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    if (_queue.isEmpty || !_active) return;
    final batch = List.of(_queue);
    _queue.clear();
    try {
      await backend!.sendEvents(batch);
    } catch (_) {
      // sem internet ou servidor fora: o lote se perde, e tudo bem
    }
  }

  final Set<String> _seenErrors = {};
  int _errors = 0;

  /// Registra um erro do jogo: cada mensagem uma vez só, até 20 por vez que o jogo abre.
  void error(Object e, StackTrace? st, {String context = ''}) {
    if (!_active) return;
    final msg = e.toString();
    if (_errors >= 20 || !_seenErrors.add(msg)) return;
    _errors++;
    String cut(String s, int n) => s.length > n ? s.substring(0, n) : s;
    unawaited(() async {
      try {
        await backend!.sendError({
          'device': device,
          'message': cut(msg, 2000),
          'stack': cut(st?.toString() ?? '', 8000),
          'context': cut(context, 200),
          'version': version,
          'platform': platform,
        });
      } catch (_) {}
    }());
  }
}
