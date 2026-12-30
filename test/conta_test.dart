// Tela da conta e regras da conta: e-mail e senha, senha nova, apelido,
// sincronização e os erros do servidor.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/levels.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/account.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/palette.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/account_sheet.dart';
import 'package:geringonca/ui/menu_page.dart' show ProfilePage;

import 'ajuda.dart';

/// Servidor com eventos na mão do teste e uma pausa no progresso.
class _Server extends World {
  _Server({super.signedIn});
  final auth = StreamController<({AccountUser? user, bool recovery})>.broadcast();
  Completer<void>? hold;
  Object? boom;

  @override
  Stream<({AccountUser? user, bool recovery})> get changes => auth.stream;

  @override
  Future<Map<String, dynamic>?> loadProgress() async {
    await hold?.future;
    if (boom != null) throw boom!;
    return super.loadProgress();
  }

  @override
  Future<void> saveProgress(Map<String, dynamic> data) async {
    if (boom != null) throw boom!;
    return super.saveProgress(data);
  }

  @override
  Future<void> setNewPassword(String password) async {
    if (refuse['pass'] case final m?) throw BackendError(m);
  }

  @override
  Future<Map<String, dynamic>> metrics(int days) async {
    if (boom != null) throw boom!;
    return super.metrics(days);
  }
}

void main() {
  Future<void> panel(WidgetTester t, World w) async {
    screen(t);
    await show(t, Scaffold(body: SingleChildScrollView(child: AccountPanel(account: w.a, c: Palette.light, g: w.g, emailLogin: true))));
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  group('e-mail e senha', () {
    testWidgets('criar conta: confere os campos, pede confirmação e entra', (t) async {
      final w = World(signedIn: false)..confirmEmail = true;
      await panel(t, w);
      await tapOn(t, find.widgetWithText(InkWell, 'Criar conta').first);
      await t.enterText(field('E-mail'), 'caio');
      await tapOn(t, find.text('Criar conta').last);
      expect(find.text('Esse e-mail não parece válido.'), findsOneWidget);
      await t.enterText(field('E-mail'), 'caio@x.com');
      await t.enterText(field('Senha'), '123');
      await tapOn(t, find.text('Criar conta').last);
      expect(find.text('A senha precisa ter pelo menos 6 caracteres.'), findsOneWidget);
      await t.enterText(field('Senha'), '123456');
      await tapOn(t, find.text('Criar conta').last);
      expect(find.text('Escolha um nome para aparecer no jogo.'), findsOneWidget);
      await t.enterText(field('Nome'), 'Caio');
      await tapOn(t, find.text('Criar conta').last);
      expect(find.textContaining('Conta criada! Abra o link que enviamos para caio@x.com'), findsOneWidget);
      expect(field('Nome'), findsNothing, reason: 'volta para Entrar');
      // de novo com o mesmo e-mail: o servidor recusa
      await tapOn(t, find.text('Criar conta').first);
      expect(find.textContaining('Conta criada!'), findsNothing);
      await tapOn(t, find.text('Criar conta').last);
      expect(find.text('Já existe uma conta com esse e-mail.'), findsOneWidget);
      // sem confirmação por e-mail, já entra
      w.confirmEmail = false;
      await t.enterText(field('E-mail'), 'duda@x.com');
      await tapOn(t, find.text('Criar conta').last);
      expect(w.a.user!.email, 'duda@x.com');
      await close(t, w);
    });

    testWidgets('entrar: senha errada avisa; Enter no campo envia', (t) async {
      final w = World(signedIn: false);
      await panel(t, w);
      await t.enterText(field('E-mail'), 'ana@x.com');
      await t.enterText(field('Senha'), 'errada');
      await tapOn(t, find.text('Entrar').last);
      expect(find.text('E-mail ou senha incorretos.'), findsOneWidget);
      await t.enterText(field('Senha'), 'segredo');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await frames(t);
      expect(w.a.signedIn, isTrue);
      expect(find.text('ana@x.com'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('esqueci a senha: pede o e-mail, avisa o erro e confirma', (t) async {
      final w = World(signedIn: false);
      await panel(t, w);
      await tapOn(t, 'Esqueci minha senha');
      expect(find.textContaining('Escreva o seu e-mail acima'), findsOneWidget);
      await t.enterText(field('E-mail'), 'ana@x.com');
      w.offline = true;
      await tapOn(t, 'Esqueci minha senha');
      expect(find.textContaining('Sem conexão com o servidor'), findsOneWidget);
      w.offline = false;
      await tapOn(t, 'Esqueci minha senha');
      expect(find.textContaining('chega um link para criar uma senha nova'), findsOneWidget);
      await close(t, w);
    });

    testWidgets('senha nova pelo link do e-mail', (t) async {
      final w = _Server(signedIn: false);
      await panel(t, w);
      w.auth.add((user: w.user = const AccountUser(anaId, 'ana@x.com', 'Ana'), recovery: true));
      await frames(t);
      expect(find.text('Escolha a senha nova da sua conta.'), findsOneWidget);
      await t.enterText(field('Senha nova'), '123');
      await tapOn(t, find.text('SALVAR SENHA'));
      expect(find.text('A senha precisa ter pelo menos 6 caracteres.'), findsOneWidget);
      await t.enterText(field('Senha nova'), 'nova-senha');
      w.refuse['pass'] = 'Escolha outra senha.';
      await tapOn(t, find.text('SALVAR SENHA'));
      expect(find.text('Escolha outra senha.'), findsOneWidget);
      w.refuse.clear();
      await tapOn(t, find.text('SALVAR SENHA'));
      expect(w.a.recovering, isFalse);
      expect(find.text('Senha nova salva.'), findsOneWidget);
      await close(t, w);
    });
  });

  testWidgets('conectado: sincronizando, perfil, apelido pelo Enter e erro ao sair', (t) async {
    final w = _Server()..hold = Completer();
    screen(t);
    await opener(t, (ctx) => showAccountSheet(ctx, w.g));
    expect(find.text('Sincronizando…'), findsOneWidget);
    w.hold!.complete();
    await frames(t);
    w.a.syncedAt = null;
    w.g.refresh();
    w.a.notices = [];
    await w.a.setNickname('Ana');
    await frames(t);
    expect(find.text('Progresso salvo na nuvem.'), findsOneWidget);
    await tapOn(t, 'Sincronizar agora');
    expect(find.textContaining('Progresso salvo na nuvem às'), findsOneWidget);
    await tapOn(t, 'Mudar apelido');
    await tapOn(t, 'Cancelar');
    expect(w.a.me!.nickname, 'Ana');
    await tapOn(t, 'Mudar apelido');
    await t.enterText(find.byType(TextField), 'Aninha');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await frames(t);
    expect(w.a.me!.nickname, 'Aninha');
    w.refuse['signOut'] = 'Não deu para sair.';
    await tapOn(t, 'Sair');
    expect(find.text('Não deu para sair.'), findsOneWidget);
    expect(w.a.signedIn, isTrue);
    await tapOn(t, 'Meu perfil');
    expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'aaaaaa');
    await t.binding.handlePopRoute();
    await frames(t);
    await t.tap(find.text('abrir'));
    await frames(t);
    await tapOn(t, 'Aninha#aaaaaa');
    expect(find.byType(ProfilePage), findsOneWidget);
    await close(t, w);
  });

  group('regras da conta', () {
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('sair manda antes o que estava esperando para ir à nuvem', () async {
      final w = World();
      final a = Account(w, w.g.progress, pushDelay: const Duration(minutes: 1));
      await settle();
      w.progressOf.clear();
      w.g.progress.recordWin(kBuiltin.first, 2, [], Pt(100, 300));
      expect(await a.signOut(), isNull);
      expect(w.progressOf[anaId]!['done'], ['l1']);
      a.dispose();
      w.a.dispose();
    });

    test('erro do servidor e erro inesperado viram mensagem; depois se recupera', () async {
      final w = _Server();
      await settle();
      final a = w.a;
      w.boom = const BackendError('Nuvem cheia.');
      await a.sync();
      expect(a.syncError, 'Nuvem cheia.');
      await a.push();
      expect(a.syncError, 'Nuvem cheia.');
      w.boom = StateError('x');
      await a.sync();
      expect(a.syncError, 'Não deu para sincronizar agora.');
      w.boom = null;
      await a.push();
      expect(a.syncError, isNull);
      w.boom = StateError('x');
      await a.push();
      expect(a.syncError, 'Não deu para sincronizar agora.');
      a.admin = true;
      expect((await a.metrics(7)).error, 'Não deu certo. Tente de novo.');
      w.boom = const BackendError('Nuvem cheia.');
      expect((await a.metrics(7)).error, 'Nuvem cheia.');
      a.dispose();
    });

    test('publicar manda também a melhor solução de quem criou', () async {
      final w = World();
      await settle();
      final lv = blankLevel()..name = 'Minha';
      final id = w.g.progress.saveLevel(lv);
      final saved = w.g.progress.custom.single;
      w.g.progress.recordWin(saved, 2.5, [Part.wheel('cw', Pt(150, 300), 28)], Pt(100, 300));
      expect(await w.a.publish(id, true), isNull);
      final rid = w.g.progress.remoteIdOf(id)!;
      expect(w.solutionsOf[rid]![anaId]!.t, 2.5);
      expect(await w.a.unpublishRemote(rid), isNull);
      expect(w.g.progress.isPublished(id), isFalse);
      w.a.dispose();
    });

    test('sem servidor ou sem conta, cada ação diz o que falta', () async {
      final g = GameController(Store(null));
      final off = Account(null, g.progress);
      final guest = World(signedIn: false);
      const noServer = 'O jogo está sem servidor agora.';
      expect(await off.moderateLevel('x', true), noServer);
      expect(await off.moderateNickname('x', 'a'), noServer);
      expect(await off.setReportStatus(1, 'vista'), noServer);
      expect(await off.replaceSolution('x', 1, [], Pt(0, 0)), noServer);
      expect((await off.community()).error, noServer);
      await off.push();
      await off.loadNotices();
      expect(off.notices, isEmpty);
      final a = guest.a;
      expect(await a.moderateNickname('x', 'nome comprido demais'), 'O apelido pode ter até 15 letras.');
      expect(await a.setNickname('Ana'), 'Entre na sua conta primeiro.');
      expect(await a.seal('x', 'criativa', true), contains('marcar selos'));
      expect(await a.publish('x', true), contains('para publicar'));
      expect(await a.unpublishRemote('x'), contains('para publicar'));
      expect(await a.replaceSolution('x', 1, [], Pt(0, 0)), contains('guardar a solução'));
      expect(await a.report('fase', 'x', 'nome', 'spam', ''), contains('denunciar'));
      expect(await a.like('x', true), contains('dar joinha'));
      expect(await a.mySolution('x'), isNull);
      a.dispose();
    });

    test('a solução e os avisos que não carregam não atrapalham', () async {
      final w = World();
      await settle();
      w.offline = true;
      final p = [Part.wheel('cw', Pt(150, 300), 28)];
      expect(await w.a.mySolution('x'), isNull);
      expect(await w.a.sendSolution('x', 2, p, Pt(0, 0)), isNull);
      expect(await w.a.sendRanking('l1', 2, p, Pt(0, 0)), isFalse);
      await w.a.loadNotices();
      w.a.notices = [(id: 1, kind: 'joinha', data: const {}, read: false, at: DateTime(2026))];
      await w.a.readNotices();
      expect(w.a.unread, 0);
      w.a.dispose();
    });

    test('empate no tempo: menor custo, depois menos peças', () async {
      final w = World();
      await settle();
      final l = sortSolutions([w.solution('a', t: 2, c: 30, n: 1), w.solution('b', t: 2, c: 20, n: 3), w.solution('c', t: 2, c: 20, n: 2), w.solution('d', t: 1, c: 90, n: 9)]);
      expect([for (final s in l) s.author.id], ['d', 'c', 'b', 'a']);
      w.a.dispose();
    });
  });
}
