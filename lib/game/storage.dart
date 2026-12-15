import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Versão do formato do progresso guardado no aparelho. Sobe quando o formato
/// de alguma chave muda; cada subida ganha um passo em [Store._migrations].
/// O formato 1 é o de sempre (inclusive o das versões sem número gravado).
const kSaveVersion = 1;

/// Guarda o progresso no aparelho, com as mesmas chaves da versão HTML (prefixo "og-").
///
/// As gravações são agrupadas: [set] só anota o valor, e [flush] grava tudo de uma
/// vez meio segundo depois da última mudança (ou na hora, quando o app vai para o
/// fundo). Assim, montar uma engenhoca peça por peça não regrava o progresso de
/// todas as fases a cada toque.
///
/// Proteções contra perder o progresso:
/// - as chaves mais valiosas ([kBackedUp]) guardam a versão anterior em
///   "og-chave.bak"; se a principal estiver danificada, a cópia é usada;
/// - um valor danificado nunca é apagado: o texto original fica em
///   "og-chave.corrupt" antes que uma gravação nova ocupe o lugar dele;
/// - uma gravação que falha (por exemplo, sem espaço) avisa por [onWriteError].
class Store {
  final SharedPreferences? _p;
  Store(this._p) {
    _checkVersion();
  }

  static const _delay = Duration(milliseconds: 500);
  final _pending = <String, Object?>{};
  Timer? _timer;

  /// Chaves com cópia de segurança: fases próprias e o que foi conquistado.
  static const kBackedUp = {
    'levels',
    'done',
    'medals',
    'bests',
    'badges',
    'published',
  };

  /// Chaves que estavam danificadas e foram recuperadas da cópia (ou zeradas).
  final Set<String> recovered = {};

  /// O progresso foi gravado por uma versão mais nova do jogo (por exemplo, uma
  /// aba antiga aberta depois de atualizar). O número da versão não é rebaixado.
  bool newerSave = false;

  /// Chamado quando uma gravação falha (sem espaço, armazenamento bloqueado).
  void Function()? onWriteError;
  bool writeFailed = false;

  static Future<Store> open() async {
    try {
      return Store(await SharedPreferences.getInstance());
    } catch (_) {
      return Store(null); // sem armazenamento, o jogo funciona sem salvar
    }
  }

  /// Passos de um formato para o seguinte: a chave é a versão de origem.
  /// Nenhum ainda; nunca apague um passo depois de publicado.
  static final Map<int, void Function(Store)> _migrations = {};

  void _checkVersion() {
    final p = _p;
    if (p == null) return;
    final raw = p.getString('og-schema');
    var v = int.tryParse(raw ?? '') ?? 1;
    if (v > kSaveVersion) {
      newerSave = true;
      return;
    }
    while (v < kSaveVersion) {
      _migrations[v]?.call(this);
      v++;
    }
    if (raw != '$kSaveVersion') _write('og-schema', '$kSaveVersion');
  }

  /// Lê e decodifica uma chave; nulo quando não existe, [_bad] quando está danificada.
  static final _bad = Object();
  Object? _read(String key) {
    final v = _p?.getString(key);
    if (v == null) return null;
    try {
      return jsonDecode(v);
    } catch (_) {
      return _bad;
    }
  }

  T get<T>(String k, T d) {
    if (_pending.containsKey(k)) flush(); // lê o que acabou de mudar
    try {
      final o = _read('og-$k');
      if (o == null) return d;
      if (!identical(o, _bad) && o is T) return o as T;
      // danificado ou de outro tipo: guarda o original e tenta a cópia de segurança
      _keepCorrupt(k);
      recovered.add(k);
      final b = kBackedUp.contains(k) ? _read('og-$k.bak') : null;
      return b != null && !identical(b, _bad) && b is T ? b as T : d;
    } catch (_) {
      return d;
    }
  }

  void _keepCorrupt(String k) {
    final p = _p;
    if (p == null || p.getString('og-$k.corrupt') != null) return;
    final raw = p.getString('og-$k');
    if (raw != null) _write('og-$k.corrupt', raw);
  }

  /// Anota [v] para gravar em seguida. O valor é convertido só na hora de gravar,
  /// então várias mudanças no mesmo objeto viram uma gravação só.
  void set(String k, Object? v) {
    if (_p == null) return;
    _pending[k] = v;
    _timer ??= Timer(_delay, flush);
  }

  /// Grava agora tudo o que está pendente.
  void flush() {
    _timer?.cancel();
    _timer = null;
    if (_pending.isEmpty) return;
    final items = Map.of(_pending);
    _pending.clear();
    for (final MapEntry(:key, :value) in items.entries) {
      final String text;
      try {
        text = jsonEncode(value);
      } catch (_) {
        continue;
      }
      final k = 'og-$key';
      if (kBackedUp.contains(key)) {
        // a versão anterior vira a cópia, desde que esteja inteira
        final old = _p?.getString(k);
        if (old != null && old != text && !identical(_read(k), _bad)) {
          _write('$k.bak', old);
        }
      }
      _write(k, text);
    }
  }

  void _write(String k, String text) {
    final p = _p;
    if (p == null) return;
    try {
      p.setString(k, text).then((ok) {
        if (!ok) _failed();
      }, onError: (_) => _failed());
    } catch (_) {
      _failed();
    }
  }

  void _failed() {
    if (writeFailed) return;
    writeFailed = true;
    onWriteError?.call();
  }
}
