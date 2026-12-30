// O que só existe no navegador: endereço da página, compartilhar, baixar
// imagem, tela cheia e os sons. Roda com:
//   flutter test --platform chrome test/navegador
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/game/fx.dart';
import 'package:geringonca/game/sound/sound_web.dart' as sound;
import 'package:geringonca/ui/platform/link_web.dart';
import 'package:web/web.dart' as web;

void _hash(String h) => web.window.history.replaceState(null, '', '${web.window.location.pathname}$h');

/// Troca (ou esconde, com nulo) uma função do navegador durante o teste.
void _nav(String name, JSAny? f) {
  final nav = web.window.navigator as JSObject;
  final opts = JSObject()
    ..['value'] = f
    ..['configurable'] = true.toJS
    ..['writable'] = true.toJS;
  (globalContext['Object']! as JSObject).callMethod('defineProperty'.toJS, nav, name.toJS, opts);
  addTearDown(() => nav.delete(name.toJS));
}

JSPromise<JSAny?> _ok(JSAny? data) => Future<JSAny?>.value(null).toJS;
JSPromise<JSAny?> _reject(String name) =>
    (globalContext['Promise']! as JSObject).callMethod<JSPromise<JSAny?>>('reject'.toJS, web.DOMException('não', name));

void main() {
  test('cada código sai do endereço uma vez só, limpo', () {
    addTearDown(() => _hash(''));
    _hash('#c=OG1%3Aabc');
    expect(takeProfileTag(), isNull);
    expect(takeLevelCode(), isNull);
    expect(takeChallengeCode(), isNull);
    expect(takeLinkCode(), 'OG1:abc');
    expect((web.window.location.hash, takeLinkCode()), ('', null));
    _hash('#c=%E0%A4');
    expect(takeLinkCode(), '%E0%A4', reason: 'quebrado: o jogo avisa que é inválido');
    _hash('#u=bs7/6bd');
    expect(takeProfileTag(), 'bs76bd');
    _hash('#u=/');
    expect(takeProfileTag(), isNull);
    _hash('#f=hy8fr5');
    expect(takeLevelCode(), 'hy8fr5');
    _hash('#f=/');
    expect(takeLevelCode(), isNull);
    _hash('#b=Ab_-1!');
    expect(takeChallengeCode(), 'Ab_-1');
    _hash('#b=!');
    expect(takeChallengeCode(), isNull);
    _hash('#x');
    expect(pageUrl(), '${web.window.location.origin}${web.window.location.pathname}');
  });

  test('compartilhar: abre, desiste, ou não existe', () async {
    final sent = <web.ShareData>[];
    _nav(
        'share',
        ((web.ShareData d) {
          sent.add(d);
          return _ok(null);
        }).toJS);
    expect(await systemShare('https://jogo/', 'Fase'), isTrue);
    expect(await systemShare('https://jogo/', 'Fase', text: 'Bata'), isTrue);
    expect([for (final d in sent) d.url], ['https://jogo/', 'https://jogo/']);
    expect(sent.last.text, 'Bata');
    _nav('share', ((JSAny? d) => _reject('AbortError')).toJS);
    expect(await systemShare('u', 't'), isFalse);
  });

  group('imagem', () {
    final png = Uint8List.fromList([1, 2, 3]);
    // o clique de baixar não pode baixar de verdade no teste
    late int clicks;
    setUp(() {
      clicks = 0;
      final f = ((web.Event e) {
        clicks++;
        e.preventDefault();
      }).toJS;
      web.document.addEventListener('click', f);
      addTearDown(() => web.document.removeEventListener('click', f));
    });

    test('compartilha o arquivo quando dá', () async {
      _nav('canShare', ((JSAny? d) => true.toJS).toJS);
      _nav('share', _ok.toJS);
      expect(await shareImage(png, 'a.png', 'texto'), isTrue);
      expect(clicks, 0);
    });

    test('a pessoa desistiu: não baixa por cima', () async {
      _nav('canShare', ((JSAny? d) => true.toJS).toJS);
      _nav('share', ((JSAny? d) => _reject('AbortError')).toJS);
      expect(await shareImage(png, 'a.png', 'texto'), isTrue);
      expect(clicks, 0);
    });

    test('sem compartilhar, ou bloqueado, baixa', () async {
      _nav('canShare', ((JSAny? d) => false.toJS).toJS);
      expect(await shareImage(png, 'a.png', 'texto'), isFalse);
      _nav('canShare', ((JSAny? d) => true.toJS).toJS);
      _nav('share', ((JSAny? d) => _reject('NotAllowedError')).toJS);
      expect(await shareImage(png, 'a.png', 'texto'), isFalse);
      expect(clicks, 2);
    });
  });

  test('tela cheia sem um toque é recusada sem quebrar', () async {
    expect(canFullscreen(), isA<bool>());
    expect(isFullscreen(), isFalse);
    await setFullscreen(true);
    await setFullscreen(false);
    expect(isFullscreen(), isFalse);
  });

  test('tela cheia aceita: entra e sai', () async {
    final doc = web.document as JSObject, page = web.document.documentElement! as JSObject;
    final calls = <String>[];
    void put(JSObject on, String name, JSAny? v) {
      final opts = JSObject()
        ..['value'] = v
        ..['configurable'] = true.toJS;
      (globalContext['Object']! as JSObject).callMethod('defineProperty'.toJS, on, name.toJS, opts);
      addTearDown(() => on.delete(name.toJS));
    }

    put(
        page,
        'requestFullscreen',
        (() {
          calls.add('entra');
          return _ok(null);
        }).toJS);
    put(
        doc,
        'exitFullscreen',
        (() {
          calls.add('sai');
          return _ok(null);
        }).toJS);
    await setFullscreen(true);
    put(doc, 'fullscreenElement', page);
    expect(isFullscreen(), isTrue);
    await setFullscreen(false);
    expect(calls, ['entra', 'sai']);
  });

  test('todos os sons tocam em qualquer volume, repetidos ou não', () async {
    for (final v in [0.0, .8, 1.0]) {
      sound.setVolume(v);
      for (final s in Sfx.values) {
        sound.play(s.name, .5);
        sound.play(s.name); // quase junto: vira um só
      }
    }
    sound.play('nenhum');
    playFx(Sfx.win, sound: true, vibe: false);
  });
}
