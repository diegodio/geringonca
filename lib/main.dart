import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:forge2d/forge2d.dart';

import 'core/challenge.dart';
import 'game/account.dart';
import 'game/controller.dart';
import 'core/i18n.dart';
import 'game/fx.dart';
import 'game/palette.dart';
import 'game/storage.dart';
import 'ui/game_page.dart';
import 'ui/menu_page.dart';
import 'core/version.dart';
import 'net/backend.dart';
import 'net/telemetry.dart';
import 'ui/account_sheet.dart';
import 'ui/platform/link.dart';

Future<void> main() => openGame();

Future<Backend> connectServer() => SupabaseBackend.start(redirectTo: pageUrl());

/// Abre o jogo. [connect] liga ao servidor; só existe quando a publicação traz
/// o endereço e a chave dele.
Future<void> openGame({Future<Backend> Function()? connect = kBackendConfigured ? connectServer : null}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // as fontes vêm de assets/fonts; sem buscar no Google ao abrir
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [('IBM Plex Sans', 'ibmplexsans'), ('IBM Plex Mono', 'ibmplexmono'), ('Chakra Petch', 'chakrapetch')]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/fonts/OFL-$file.txt'));
    }
    yield LicenseEntryWithLineBreaks(['Noto Sans Symbols 2', 'Noto Sans Ethiopic', 'Noto Color Emoji'], await rootBundle.loadString('assets/symbols/OFL-noto.txt'));
  });
  // na web, carrega o Box2D em WebAssembly direto do lugar certo (sem tentativas)
  await initializeForge2D(wasmUri: kIsWeb ? Uri.parse('assets/packages/forge2d/lib/src/backend/wasm/box2d.wasm') : null);
  final store = await Store.open();
  // ao ir para o fundo ou fechar, grava na hora o que estava esperando
  // (o próprio Flutter guarda o ouvinte enquanto o app vive)
  AppLifecycleListener(onHide: store.flush, onPause: store.flush, onDetach: store.flush);
  final g = GameController(store)..fxOut = playFx;
  // conta: só quando a publicação traz o endereço e a chave do Supabase
  Backend? backend;
  if (connect != null) {
    try {
      backend = await connect();
    } catch (_) {
      backend = null; // sem servidor: o jogo segue só no aparelho
    }
  }
  // métricas e erros, anônimos (dá para desligar nas Opções)
  final telemetry = Telemetry(backend, store, version: kAppVersion, platform: kIsWeb ? 'web' : defaultTargetPlatform.name);
  g
    ..telemetry = telemetry
    ..trackOut = telemetry.event;
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    telemetry.error(d.exception, d.stack, context: d.context?.toString() ?? d.library ?? '');
  };
  PlatformDispatcher.instance.onError = (e, st) {
    telemetry.error(e, st, context: 'plataforma');
    return false; // segue o tratamento normal (mostra no console)
  };
  AppLifecycleListener(onHide: telemetry.flush, onPause: telemetry.flush, onDetach: telemetry.flush);
  final view = PlatformDispatcher.instance.views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  telemetry.event('abrir', props: {
    'idioma': g.langPref,
    'largura': (size.width / 50).round() * 50,
    'altura': (size.height / 50).round() * 50,
  });
  final account = Account(backend, g.progress);
  g.account = account;
  account.addListener(g.refresh);
  g.refresh();
  runApp(GeringoncaApp(controller: g));
  // chegou pelo link de "esqueci minha senha": pede a senha nova
  void askNewPassword() {
    final ctx = _nav.currentContext;
    if (account.recovering && ctx != null) showAccountSheet(ctx, g);
  }
  account.addListener(askNewPassword);
  WidgetsBinding.instance.addPostFrameCallback((_) => askNewPassword());
  // entrou e ainda não tem apelido (primeira vez, ou conta de antes dos apelidos): pede
  void askNick() {
    final ctx = _nav.currentContext;
    if (account.needsNickname && ctx != null) askNickname(ctx, account);
  }
  account.addListener(askNick);
  WidgetsBinding.instance.addPostFrameCallback((_) => askNick());
  // link de perfil (#u=código): abre o perfil público
  final tag = takeProfileTag();
  if (tag != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openProfile(g, tag));
  // link de fase da comunidade (#f=código): abre a página da fase
  final fcode = takeLevelCode();
  if (fcode != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openLevel(g, fcode));
  // link "Bata meu tempo" (#b=...): abre a fase com o tempo a bater
  final bcode = takeChallengeCode();
  if (bcode != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openChallenge(g, bcode));
  // aberto por um link de compartilhamento (#c=...): vai direto para a fase
  final code = takeLinkCode();
  if (code != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openLink(g, code));
}

final _nav = GlobalKey<NavigatorState>();
final _messenger = GlobalKey<ScaffoldMessengerState>();

void _openLink(GameController g, String code) {
  // no editor ou testando uma fase, abrir outra fase perderia o que está sendo feito
  if (g.mode == Mode.edit || g.testing) return g.tell(tr('Salve ou cancele a fase antes de voltar ao menu.'));
  if (g.importCode(code)) {
    // uma bancada só: volta ao menu antes de abrir (o link pode chegar com o jogo aberto)
    _nav.currentState?.popUntil((r) => r.isFirst);
    _nav.currentState?.push(MaterialPageRoute(builder: (_) => GamePage(g: g)));
  } else {
    // código quebrado ou fase ainda bloqueada: avisa no menu
    _messenger.currentState?.showSnackBar(SnackBar(content: Text(g.hint), duration: const Duration(seconds: 6)));
  }
}

void _openChallenge(GameController g, String code) {
  // no editor ou testando uma fase, abrir outra fase perderia o que está sendo feito
  if (g.mode == Mode.edit || g.testing) return g.tell(tr('Salve ou cancele a fase antes de voltar ao menu.'));
  final ch = decodeChallenge(code);
  if (ch == null || (ch.community && g.account?.enabled != true)) {
    _messenger.currentState?.showSnackBar(SnackBar(content: Text(tr('Link de desafio inválido.')), duration: const Duration(seconds: 6)));
    return;
  }
  _nav.currentState?.popUntil((r) => r.isFirst);
  final ctx = _nav.currentContext;
  if (ctx != null) startChallenge(ctx, g, ch);
}

void _openProfile(GameController g, String tag) {
  if (g.account?.enabled != true) return;
  _nav.currentState?.popUntil((r) => r.isFirst);
  _nav.currentState?.push(MaterialPageRoute(builder: (_) => ProfilePage(g: g, tag: tag)));
}

void _openLevel(GameController g, String code) {
  if (g.account?.enabled != true) return;
  // no editor ou testando uma fase, abrir outra fase perderia o que está sendo feito
  if (g.mode == Mode.edit || g.testing) return g.tell(tr('Salve ou cancele a fase antes de voltar ao menu.'));
  _nav.currentState?.popUntil((r) => r.isFirst);
  final ctx = _nav.currentContext;
  if (ctx != null) openLevelByCode(ctx, g, code);
}

/// Link aberto com o jogo já aberto na aba: o navegador só troca o # do
/// endereço, e o Flutter entrega isso como uma rota (que o jogo não tem).
class _LinkRoutes with WidgetsBindingObserver {
  final GameController g;
  _LinkRoutes(this.g);

  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    final loc = info.uri.toString();
    final b = loc.indexOf('b=');
    if (b >= 0 && !loc.contains('c=')) {
      final code = takeChallengeCode() ?? loc.substring(b + 2).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      if (code.isNotEmpty) _openChallenge(g, code);
      return true;
    }
    final u = loc.indexOf('u=');
    if (u >= 0 && !loc.contains('c=')) {
      final tag = takeProfileTag() ?? loc.substring(u + 2).replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (tag.isNotEmpty) _openProfile(g, tag);
      return true;
    }
    final f = loc.indexOf('f=');
    if (f >= 0 && !loc.contains('c=')) {
      final code = takeLevelCode() ?? loc.substring(f + 2).replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (code.isNotEmpty) _openLevel(g, code);
      return true;
    }
    final i = loc.indexOf('c=');
    if (i < 0) return false;
    _openLink(g, takeLinkCode() ?? '#c=${loc.substring(i + 2)}'); // importCode decodifica (e avisa se vier quebrado)
    return true;
  }
}

class GeringoncaApp extends StatefulWidget {
  final GameController controller;
  const GeringoncaApp({super.key, required this.controller});

  @override
  State<GeringoncaApp> createState() => _GeringoncaAppState();
}

class _GeringoncaAppState extends State<GeringoncaApp> {
  late final _links = _LinkRoutes(widget.controller);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_links); // antes do MaterialApp: vê a rota primeiro
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_links);
    super.dispose();
  }

  ThemeData _theme(Palette c, Brightness b) => ThemeData(
        brightness: b,
        useMaterial3: true,
        // símbolos que as fontes do jogo não têm, sem buscar fonte na internet (veja pubspec.yaml)
        fontFamilyFallback: kSymbolFonts,
        scaffoldBackgroundColor: c.bg,
        colorScheme: ColorScheme.fromSeed(seedColor: c.accent, brightness: b, surface: c.paper),
      );

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Geringonça',
        navigatorKey: _nav,
        scaffoldMessengerKey: _messenger,
        debugShowCheckedModeBanner: false,
        theme: _theme(Palette.light, Brightness.light),
        darkTheme: _theme(Palette.dark, Brightness.dark),
        home: MenuPage(g: widget.controller),
      );
}
