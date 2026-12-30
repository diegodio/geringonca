// Fora do navegador não há endereço da página nem compartilhamento do sistema.
// Os testes simulam o que o navegador faria preenchendo [fakeBrowser].
import 'dart:typed_data';

/// O que o "navegador" dos testes tem: códigos no endereço (pela letra do link:
/// c, u, f ou b), compartilhar do sistema e tela cheia.
class FakeBrowser {
  final Map<String, String> hash = {};
  String page = 'https://diegodio.github.io/geringonca/';
  bool canShare = false;
  final List<String> shared = [];

  /// Nulo quando o navegador não deixa usar a tela cheia.
  bool? fullscreen;
}

FakeBrowser fakeBrowser = FakeBrowser();

String? takeLinkCode() => fakeBrowser.hash.remove('c');
String? takeProfileTag() => fakeBrowser.hash.remove('u');
String? takeLevelCode() => fakeBrowser.hash.remove('f');
String? takeChallengeCode() => fakeBrowser.hash.remove('b');
String pageUrl() => fakeBrowser.page;

Future<bool> systemShare(String url, String title, {String? text}) async {
  if (fakeBrowser.canShare) fakeBrowser.shared.add(url);
  return fakeBrowser.canShare;
}

Future<bool> shareImage(Uint8List png, String name, String text) async {
  if (fakeBrowser.canShare) fakeBrowser.shared.add(name);
  return fakeBrowser.canShare;
}

// Tela cheia só existe no navegador.
bool canFullscreen() => fakeBrowser.fullscreen != null;
bool isFullscreen() => fakeBrowser.fullscreen ?? false;
Future<void> setFullscreen(bool on) async => fakeBrowser.fullscreen = on;
