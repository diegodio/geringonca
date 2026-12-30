// Janelas e folhas: opções, versões, lista de fases, metas, compartilhar e conta.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/changelog.dart';
import 'package:geringonca/core/i18n.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/changelog_dialog.dart';
import 'package:geringonca/ui/game_page.dart';
import 'package:geringonca/ui/options.dart';

import 'account_test.dart' show FakeBackend, settle;

/// Tela com um botão que abre a janela a testar.
Future<void> _open(WidgetTester t, void Function(BuildContext) open) async {
  await t.pumpWidget(MaterialApp(
    home: Scaffold(body: Builder(builder: (ctx) => TextButton(onPressed: () => open(ctx), child: const Text('abrir')))),
  ));
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
}

Future<void> _frames(WidgetTester t, [int n = 40]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  void phone(WidgetTester t) {
    t.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('opções: cada escolha muda o jogo na hora', (t) async {
    phone(t);
    addTearDown(() => lang = Lang.pt);
    final g = GameController(Store(null));
    await _open(t, (ctx) => showOptions(ctx, g));
    Future<void> tap(String s) async {
      await t.ensureVisible(find.text(s));
      await t.pumpAndSettle();
      await t.tap(find.text(s));
      await t.pumpAndSettle();
    }

    await t.drag(find.byType(Slider), const Offset(-400, 0));
    await t.pumpAndSettle();
    expect(g.volume, 0);
    await tap('Sons');
    expect(g.soundOn, isFalse);
    expect(find.byType(Slider), findsNothing, reason: 'sem som, sem volume');
    final vibe = g.vibeOn;
    await tap('Vibração');
    expect(g.vibeOn, !vibe);
    await tap('Lupa acima do dedo');
    expect(g.lensPos, LensPos.finger);
    await tap('Lupa');
    expect(g.lensOn, isFalse);
    expect(find.text('Lupa acima do dedo'), findsNothing);
    await tap('Sempre embaixo');
    expect(g.panelSide, PanelSide.bottom);
    await tap('English');
    expect(lang, Lang.en);
    expect(find.text('Options'), findsOneWidget, reason: 'a janela aberta muda de idioma');
    await tap('Português');
    await tap('Fechar');
    expect(find.text('Opções'), findsNothing);
  });

  testWidgets('versões: a mais nova primeiro, marcada como esta versão', (t) async {
    phone(t);
    await _open(t, (ctx) => showChangelog(ctx, Palette.light));
    expect(find.text('v${kChangelog.first.version}'), findsOneWidget);
    expect(find.text('esta versão'), findsOneWidget);
    await t.tap(find.text('Fechar'));
    await t.pumpAndSettle();
    expect(find.text('Versões'), findsNothing);
  });

  group('folhas da bancada', () {
    Future<GameController> game(WidgetTester t, {String level = 'l1'}) async {
      phone(t);
      final g = GameController(Store(null))..selectLevel(level);
      await t.pumpWidget(MaterialApp(home: GamePage(g: g)));
      await _frames(t, 5);
      return g;
    }

    Future<void> menu(WidgetTester t, String item) async {
      await t.tap(find.byIcon(Icons.more_vert));
      await _frames(t);
      await t.ensureVisible(find.text(item));
      await _frames(t);
      await t.tap(find.text(item));
      await _frames(t);
    }

    testWidgets('lista de fases: tocar numa aberta troca a fase; bloqueada não', (t) async {
      final g = await game(t);
      await t.tap(find.byIcon(Icons.expand_more));
      await _frames(t);
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      final second = kBuiltin[1];
      await t.tap(find.text(tr(second.name)));
      await _frames(t);
      expect(g.level.id, second.id);
      await t.tap(find.byIcon(Icons.expand_more));
      await _frames(t);
      await t.tap(find.text(tr(kBuiltin[4].name)));
      await _frames(t);
      expect(g.level.id, second.id, reason: 'a quinta ainda está bloqueada');
    });

    testWidgets('metas: medalhas, desafios extras e as regras da fase', (t) async {
      final lv = kBuiltin.firstWhere((l) => l.allowed != null);
      await game(t, level: lv.id!);
      await menu(t, 'Metas e desafios');
      expect(find.text(tr(lv.tip)), findsWidgets);
      expect(find.text('De primeira'), findsOneWidget);
      expect(find.text('PEÇAS LIBERADAS NESTA FASE'), findsOneWidget);
    });

    testWidgets('compartilhar: copia o link e abre um link colado', (t) async {
      final copied = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final g = await game(t);
      g.loadSample();
      final n = g.parts.length;
      await menu(t, 'Compartilhar ou abrir link');
      await t.tap(find.text('Copiar link'));
      await _frames(t);
      expect(copied.single, contains('#'));
      expect(g.hint, 'Link copiado.');
      g.clear();
      await menu(t, 'Compartilhar ou abrir link');
      await t.enterText(find.byType(TextField), copied.single);
      await t.ensureVisible(find.text('Abrir'));
      await _frames(t);
      await t.tap(find.text('Abrir'));
      await _frames(t);
      expect(g.parts, hasLength(n), reason: 'a engenhoca do link voltou para a bancada');
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('conta: erro do Google aparece; entrar, mudar o apelido e sair', (t) async {
    phone(t);
    final fb = FakeBackend();
    final g = GameController(Store(null));
    final a = g.account = Account(fb, g.progress, pushDelay: Duration.zero);
    Future<void> tap(String s) async {
      await t.tap(find.text(s).last);
      await t.runAsync(() => settle());
      await _frames(t);
    }

    await _open(t, (ctx) => showAccountSheet(ctx, g));
    await tap('CONTINUAR COM O GOOGLE');
    expect(find.text('Login com o Google cancelado.'), findsOneWidget);
    fb.google = (email: 'ana@x.com', name: 'Ana');
    await tap('CONTINUAR COM O GOOGLE');
    expect(find.text('ana@x.com'), findsOneWidget);
    expect(find.textContaining('Progresso salvo na nuvem'), findsOneWidget);
    await tap('Mudar apelido');
    await t.enterText(find.byType(TextField), '   ');
    await tap('Salvar');
    expect(find.text('Escolha um apelido.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Aninha');
    await tap('Salvar');
    expect(a.me!.nickname, 'Aninha');
    expect(find.textContaining('Aninha#'), findsOneWidget);
    fb.offline = true;
    await tap('Sincronizar agora');
    expect(find.textContaining('Sem conexão'), findsOneWidget);
    fb.offline = false;
    await tap('Sair');
    expect(a.signedIn, isFalse);
    expect(find.text('CONTINUAR COM O GOOGLE'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    a.dispose();
  });
}
