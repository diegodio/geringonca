// Apoio dos testes de tela: um servidor falso já com contas e fases publicadas.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/platform/link_stub.dart';

import 'account_test.dart' show FakeBackend;

const anaId = 'u-ana@x.com', biaId = 'u-bia@x.com';

/// Servidor falso que também modera, denuncia e recusa o que o teste mandar.
class World extends FakeBackend {
  late final GameController g;
  List<Report> reportList = [];
  final List<String> actions = [];

  /// Mensagem com que o servidor recusa cada ação ("like", "seal", "public"...).
  final Map<String, String> refuse = {};
  void _may(String what) {
    if (refuse[what] case final m?) throw BackendError(m);
  }

  World({bool signedIn = true, bool admin = false, Store? store}) {
    if (admin) admins.add(anaId);
    profiles[anaId] = (nickname: 'Ana', tag: 'aaaaaa');
    profiles[biaId] = (nickname: 'Bia', tag: 'bbbbbb');
    accounts['ana@x.com'] = (password: 'segredo', name: 'Ana Souza');
    if (signedIn) user = const AccountUser(anaId, 'ana@x.com', 'Ana Souza');
    g = GameController(store ?? Store(null));
    final a = Account(this, g.progress, pushDelay: Duration.zero)..sealRetry = Duration.zero;
    g.account = a;
    a.addListener(g.refresh);
  }

  Account get a => g.account!;

  /// Publica uma fase de [owner]; [change] ajusta a fase antes.
  CommunityLevel publishAs(String owner, String id, String name, {void Function(Level)? change}) {
    final lv = blankLevel()..name = name;
    change?.call(lv);
    levelsOf.putIfAbsent(owner, () => {})[id] = (id: id, data: lv.toJson(), verified: true);
    public.add(id);
    return byId(id);
  }

  CommunityLevel byId(String id) => communityOf(id);

  Solution solution(String owner, {double t = 2, int n = 1, int c = 20, bool ball = true}) => (
        author: (id: owner, nickname: profiles[owner]?.nickname ?? '', tag: profiles[owner]?.tag ?? ''),
        t: t,
        n: n,
        c: c,
        data: {'parts': <Object>[], if (ball) 'ball': blankLevel().ball.toJson()},
      );

  void won(String id) => g.progress.recordWin(Level.fromJson(blankLevel().toJson())..id = id, 2, [], Pt(100, 300));

  @override
  Future<void> like(String id, bool on) async {
    _may('like');
    return super.like(id, on);
  }

  @override
  Future<void> setSeal(String id, String seal, bool on) async {
    _may('seal');
    return super.setSeal(id, seal, on);
  }

  @override
  Future<void> setPublic(String id, bool on) async {
    _may('public');
    return super.setPublic(id, on);
  }

  @override
  Future<void> signOut() async {
    _may('signOut');
    return super.signOut();
  }

  @override
  Future<List<Report>> loadReports() async {
    _may('reports');
    return reportList;
  }

  @override
  Future<void> setReportStatus(int id, String status) async {
    _may('status');
    actions.add('$id $status');
  }

  @override
  Future<void> moderateLevel(String id, bool hide) async {
    _may('hide');
    actions.add('$id ${hide ? 'oculta' : 'mostra'}');
  }

  @override
  Future<void> moderateNickname(String profileId, String nickname) async {
    _may('nick');
    actions.add('$profileId $nickname');
  }
}

/// Alguns quadros (o jogo anima sem parar: pumpAndSettle não termina na bancada).
Future<void> frames(WidgetTester t, [int n = 40]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

void screen(WidgetTester t, [Size s = const Size(900, 1800)]) {
  t.view
    ..physicalSize = s
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

/// Toca em algo, rolando até aparecer.
Future<void> tapOn(WidgetTester t, Object what) async {
  final f = switch (what) {
    String s => find.text(s),
    IconData i => find.byIcon(i),
    Finder f => f,
    _ => throw ArgumentError(what),
  };
  expect(f, findsWidgets, reason: 'para tocar');
  await t.ensureVisible(f.first);
  await frames(t, 5);
  await t.tap(f.first);
  await frames(t);
}

/// Mostra [page] dentro de um app; os textos copiados ficam na lista devolvida.
Future<List<String>> show(WidgetTester t, Widget page) async {
  final copied = <String>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (m) async {
    if (m.method == 'Clipboard.setData') copied.add((m.arguments as Map)['text'] as String);
    return null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  fakeBrowser = FakeBrowser();
  addTearDown(() => fakeBrowser = FakeBrowser());
  await t.pumpWidget(MaterialApp(home: page));
  await frames(t);
  return copied;
}

/// Tela com um botão "abrir" que chama [f] (janelas e folhas).
Future<List<String>> opener(WidgetTester t, void Function(BuildContext) f) async {
  final copied = await show(t, Scaffold(body: Builder(builder: (ctx) => TextButton(onPressed: () => f(ctx), child: const Text('abrir')))));
  await t.tap(find.text('abrir'));
  await frames(t);
  return copied;
}

/// Fecha tudo e espera os avisos e temporizadores acabarem.
Future<void> close(WidgetTester t, World w) async {
  // folhas e janelas precisam fechar de verdade: algumas não abrem duas vezes
  if (find.byType(Navigator).evaluate().isNotEmpty) {
    t.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
    await frames(t);
  }
  await t.pumpWidget(const SizedBox());
  w.a.dispose();
  await t.pump(const Duration(seconds: 10));
}
