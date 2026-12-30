// Abertura do jogo: com e sem servidor, erros que viram estatística, licenças
// das fontes e os links (#u, #f, #b, #c) antes e depois de o jogo abrir.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/challenge.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/share.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/main.dart' as app;
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/menu_page.dart';
import 'package:geringonca/ui/platform/link_stub.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

class _Server extends World {
  final auth = StreamController<({AccountUser? user, bool recovery})>.broadcast();
  @override
  Stream<({AccountUser? user, bool recovery})> get changes => auth.stream;
}

Future<void> settleReal(WidgetTester t) => t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));

/// O que o Flutter na web manda quando o # do endereço muda.
Future<void> goTo(WidgetTester t, String hash) async {
  final msg = const JSONMethodCodec().encodeMethodCall(MethodCall('pushRouteInformation', {'location': hash, 'state': null}));
  await t.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', msg, (_) {});
  await frames(t);
}

void main() {
  // abrir troca os dois ouvintes de erro: os do teste voltam no fim
  late FlutterExceptionHandler? onError;
  late bool Function(Object, StackTrace)? onPlatformError;
  FlutterExceptionHandler? gameOnError;
  bool Function(Object, StackTrace)? gameOnPlatformError;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    onError = FlutterError.onError;
    onPlatformError = PlatformDispatcher.instance.onError;
    fakeBrowser = FakeBrowser();
  });
  /// Abre de verdade; os ouvintes de erro do jogo ficam guardados e os do teste voltam na hora.
  Future<GameController> start(WidgetTester t, Future<void> Function() f) async {
    screen(t);
    await t.runAsync(f);
    await settleReal(t);
    gameOnError = FlutterError.onError;
    gameOnPlatformError = PlatformDispatcher.instance.onError;
    FlutterError.onError = onError;
    PlatformDispatcher.instance.onError = onPlatformError;
    await frames(t);
    return t.widget<app.GeringoncaApp>(find.byType(app.GeringoncaApp)).controller;
  }

  /// Abre o jogo de verdade e devolve o controlador dele.
  Future<GameController> open(WidgetTester t, {Backend? server, Map<String, String> hash = const {}, Future<Backend> Function()? connect}) async {
    fakeBrowser.hash.addAll(hash);
    return start(t, () => app.openGame(connect: connect ?? (server == null ? null : () async => server)));
  }

  Future<void> leave(WidgetTester t, GameController g) async {
    await settleReal(t); // a sincronização começou fora do relógio do teste
    t.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
    await frames(t);
    await t.pumpWidget(const SizedBox());
    await g.telemetry?.flush();
    g.account?.dispose();
    await t.pump(const Duration(seconds: 30));
  }

  testWidgets('main abre o menu, sem servidor quando a publicação não traz um', (t) async {
    final g = await start(t, app.main);
    expect(find.byType(MenuPage), findsOneWidget);
    expect(g.account!.enabled, isFalse);
    // sem servidor, os links de perfil e de fase não fazem nada
    await goTo(t, 'u=bbbbbb');
    await goTo(t, 'f=abc123');
    expect(find.byType(ProfilePage), findsNothing);
    final fonts = {for (final l in (await t.runAsync(() => LicenseRegistry.licenses.toList()))!) ...l.packages};
    expect(fonts, containsAll(['IBM Plex Sans', 'IBM Plex Mono', 'Chakra Petch', 'Noto Color Emoji']));
    await leave(t, g);
  });

  testWidgets('servidor que não responde ao abrir: o jogo segue no aparelho', (t) async {
    final g = await open(t, connect: () async => throw StateError('fora do ar'));
    expect(find.byType(MenuPage), findsOneWidget);
    expect(g.account!.enabled, isFalse);
    await leave(t, g);
  });

  testWidgets('erros do Flutter e da plataforma vão para as estatísticas', (t) async {
    final w = World();
    final g = await open(t, server: w);
    final present = FlutterError.presentError;
    FlutterError.presentError = (_) {};
    gameOnError!(FlutterErrorDetails(exception: StateError('quebrou'), library: 'teste'));
    expect(gameOnPlatformError!(StateError('caiu'), StackTrace.current), isFalse);
    FlutterError.presentError = present;
    await frames(t);
    expect([for (final e in w.errors) '${e['message']}'].join(), allOf(contains('quebrou'), contains('caiu')));
    await leave(t, g);
  });

  testWidgets('quem entra sem apelido escolhe um; pelo link da senha, cria a senha nova', (t) async {
    final w = _Server();
    w.profiles[anaId] = (nickname: '', tag: 'aaaaaa');
    final g = await open(t, server: w);
    expect(find.text('Escolha um apelido'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Ana');
    await tapOn(t, 'Salvar');
    expect(find.text('Escolha um apelido'), findsNothing);
    w.auth.add((user: w.user, recovery: true));
    await frames(t);
    expect(find.byType(AccountPanel), findsOneWidget);
    expect(find.text('Escolha a senha nova da sua conta.'), findsOneWidget);
    await leave(t, g);
  });

  group('links ao abrir', () {
    testWidgets('#u abre o perfil', (t) async {
      final g = await open(t, server: World(), hash: {'u': 'bbbbbb'});
      expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'bbbbbb');
      expect(fakeBrowser.hash, isEmpty, reason: 'o link é usado uma vez só');
      await leave(t, g);
    });

    testWidgets('#f abre a fase da comunidade', (t) async {
      final w = World();
      final lv = w.publishAs(biaId, 'x1', 'Rampa');
      final g = await open(t, server: w, hash: {'f': lv.code});
      expect(find.text('Soluções'), findsOneWidget);
      await leave(t, g);
    });

    testWidgets('#b abre o desafio', (t) async {
      final g = await open(t, hash: {'b': encodeChallenge(const Challenge('l1', 5, 'Bia#bbbbbb'))});
      expect(find.byType(GamePage), findsOneWidget);
      expect(g.activeChallenge!.t, 5);
      await leave(t, g);
    });

    testWidgets('#c abre a fase com a engenhoca', (t) async {
      final lv = kBuiltin.first, parts = sampleFor(lv, lv.ball)!;
      final g = await open(t, hash: {'c': '#c=${linkCode(lv, parts, lv.ball)}'});
      expect(find.byType(GamePage), findsOneWidget);
      expect(g.parts, hasLength(parts.length));
      await leave(t, g);
    });
  });

  testWidgets('links com o jogo já aberto: abrem, avisam se estão quebrados e não atrapalham o editor', (t) async {
    final w = World();
    final lv = w.publishAs(biaId, 'x1', 'Rampa');
    final g = await open(t, server: w);
    await goTo(t, 'u=bbbbbb');
    expect(find.byType(ProfilePage), findsOneWidget);
    await goTo(t, 'f=${lv.code}');
    expect(find.byType(ProfilePage), findsNothing, reason: 'volta ao menu antes');
    expect(find.text('Soluções'), findsOneWidget);
    await goTo(t, 'b=${encodeChallenge(const Challenge('l1', 5, ''))}');
    expect(find.byType(GamePage), findsOneWidget);
    expect(g.activeChallenge!.t, 5);
    await goTo(t, 'b=quebrado');
    expect(find.text('Link de desafio inválido.'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
    await frames(t);
    await goTo(t, 'c=quebrado');
    expect(find.byType(SnackBar), findsOneWidget);
    await goTo(t, '/nada');

    g.newLevel();
    await frames(t);
    final rampa = linkCode(kBuiltin.first, const [], kBuiltin.first.ball);
    for (final hash in ['b=${encodeChallenge(const Challenge('l1', 5, ''))}', 'f=${lv.code}', 'c=$rampa']) {
      g.tell('');
      await goTo(t, hash);
      expect(g.hint, contains('Salve ou cancele a fase'), reason: hash);
      expect(g.mode, Mode.edit, reason: hash);
    }
    g.cancelEdit();
    await leave(t, g);
  });
}
