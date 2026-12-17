// Fora do navegador não há endereço da página nem compartilhamento do sistema.
import 'dart:typed_data';

String? takeLinkCode() => null;
String? takeProfileTag() => null;
String? takeLevelCode() => null;
String? takeChallengeCode() => null;
String pageUrl() => 'https://diegodio.github.io/geringonca/';
Future<bool> systemShare(String url, String title, {String? text}) async => false;
Future<bool> shareImage(Uint8List png, String name, String text) async => false;

// Tela cheia só existe no navegador.
bool canFullscreen() => false;
bool isFullscreen() => false;
Future<void> setFullscreen(bool on) async {}
