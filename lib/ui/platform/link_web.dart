// Links de compartilhamento no navegador: ler o código do endereço (#c=...),
// montar o endereço da página e abrir o compartilhar do sistema.
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Código que veio no endereço (#c=...), tirado do endereço para não abrir de novo ao recarregar.
String? takeLinkCode() {
  final hash = web.window.location.hash;
  if (!hash.startsWith('#c=')) return null;
  final loc = web.window.location;
  web.window.history.replaceState(null, '', '${loc.pathname}${loc.search}');
  try {
    return Uri.decodeComponent(hash.substring(3));
  } catch (_) {
    return hash.substring(3); // % quebrado: o jogo avisa que o código é inválido
  }
}

/// Código de perfil que veio no endereço (#u=bs76bd), tirado do endereço como o de cima.
String? takeProfileTag() {
  final hash = web.window.location.hash;
  if (!hash.startsWith('#u=')) return null;
  final loc = web.window.location;
  web.window.history.replaceState(null, '', '${loc.pathname}${loc.search}');
  final tag = hash.substring(3).replaceAll(RegExp(r'[^a-z0-9]'), '');
  return tag.isEmpty ? null : tag;
}

/// Código de fase da comunidade que veio no endereço (#f=hy8fr5), tirado do endereço como os de cima.
String? takeLevelCode() {
  final hash = web.window.location.hash;
  if (!hash.startsWith('#f=')) return null;
  final loc = web.window.location;
  web.window.history.replaceState(null, '', '${loc.pathname}${loc.search}');
  final code = hash.substring(3).replaceAll(RegExp(r'[^a-z0-9]'), '');
  return code.isEmpty ? null : code;
}

/// Código de desafio "Bata meu tempo" que veio no endereço (#b=...), tirado do endereço como os de cima.
String? takeChallengeCode() {
  final hash = web.window.location.hash;
  if (!hash.startsWith('#b=')) return null;
  final loc = web.window.location;
  web.window.history.replaceState(null, '', '${loc.pathname}${loc.search}');
  final code = hash.substring(3).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  return code.isEmpty ? null : code;
}

/// Endereço da página, sem o # e sem parâmetros.
String pageUrl() {
  final loc = web.window.location;
  return '${loc.origin}${loc.pathname}';
}

/// Abre o compartilhar do sistema (celular); falso quando o navegador não tem.
Future<bool> systemShare(String url, String title, {String? text}) async {
  final nav = web.window.navigator;
  if (!nav.has('share')) return false;
  try {
    await nav.share(text == null ? web.ShareData(title: title, url: url) : web.ShareData(title: title, text: text, url: url)).toDart;
    return true;
  } catch (_) {
    return false; // cancelado ou bloqueado: quem chamou copia o link
  }
}

/// Compartilha uma imagem PNG pelo compartilhar do sistema (celular). Sem ele,
/// baixa o arquivo. Verdadeiro quando abriu o compartilhar (mesmo se a pessoa
/// desistiu); falso quando baixou.
Future<bool> shareImage(Uint8List png, String name, String text) async {
  final file = web.File(<web.BlobPart>[png.toJS].toJS, name, web.FilePropertyBag(type: 'image/png'));
  final nav = web.window.navigator;
  if (nav.has('canShare')) {
    final data = web.ShareData(files: <web.File>[file].toJS, text: text);
    try {
      if (nav.canShare(data)) {
        await nav.share(data).toDart;
        return true;
      }
    } catch (e) {
      // a pessoa fechou o compartilhar: não baixa por cima
      if (e.toString().contains('AbortError')) return true;
    }
  }
  final url = web.URL.createObjectURL(file);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body?.append(a);
  a.click();
  a.remove();
  Future.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return false;
}

/// O navegador deixa a página ocupar a tela inteira? (No iPhone, não: lá o jogo
/// já ocupa toda a área da página.)
bool canFullscreen() => web.document.fullscreenEnabled && (web.document.documentElement?.has('requestFullscreen') ?? false);

bool isFullscreen() => web.document.fullscreenElement != null;

Future<void> setFullscreen(bool on) async {
  try {
    if (on) {
      await web.document.documentElement?.requestFullscreen().toDart;
    } else if (isFullscreen()) {
      await web.document.exitFullscreen().toDart;
    }
  } catch (_) {
    // recusado pelo navegador: fica como estava
  }
}
