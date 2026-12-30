// A conversa com o Supabase: o que o jogo pede e como lê as respostas e os erros.
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/main.dart' show connectServer;
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/platform/link_stub.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'fake_supabase.dart';

Matcher _fails(String text) => throwsA(isA<BackendError>().having((e) => e.toString(), 'mensagem', contains(text)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final srv = FakeSupabase();
  final web = FakeLauncher();
  late SupabaseBackend b;

  const author = {'id': 'u2', 'nickname': 'Bia', 'tag': 'bbbbbb'};
  final level = {
    'id': 'lv1',
    'code': 'abc123',
    'name': 'Rampa',
    'likes': 3,
    'seals': {'criativa': 2},
    'data': {'name': 'Rampa'},
    'author': author,
    'solutions': [
      {'count': 4},
    ],
  };
  final sol = {'t': 2, 'n': 3, 'c': 40, 'data': {'parts': []}, 'author': author};

  setUpAll(() async {
    UrlLauncherPlatform.instance = web;
    await srv.install();
    fakeBrowser.page = 'https://jogo/'; // para onde o Google devolve
    b = await connectServer() as SupabaseBackend;
  });

  Future<void> enter() async {
    srv.answers['AUTH token'] = FakeSupabase.session();
    await b.signIn('ana@x.com', 'segredo');
  }

  setUp(() async {
    srv
      ..offline = false
      ..answers.clear();
    web
      ..ok = true
      ..opened.clear();
    await enter();
    srv.calls.clear();
  });

  group('entrar', () {
    test('com senha: a conta aparece e o jogo é avisado', () async {
      await b.signOut();
      expect(b.user, isNull);
      expect(await b.isAdmin(), isFalse);
      await expectLater(b.loadProgress(), _fails('Entre na sua conta'));
      final next = b.changes.firstWhere((e) => e.user != null);
      await enter();
      final e = await next;
      expect((e.user!.id, e.user!.email, e.user!.name, e.recovery), ('u1', 'ana@x.com', 'Ana', false));
      expect(b.user!.name, 'Ana');
    });

    test('o nome vem do cadastro ou do Google; sem nenhum, fica vazio', () async {
      for (final (meta, name) in [
        ({'full_name': ' Ana Souza '}, 'Ana Souza'),
        ({'display_name': '', 'name': 'Aninha'}, 'Aninha'),
        (<String, Object?>{}, ''),
      ]) {
        srv.answers['AUTH token'] = FakeSupabase.session(as: FakeSupabase.user(meta: meta));
        await b.signIn('ana@x.com', 'segredo');
        expect(b.user!.name, name);
      }
    });

    test('cadastro: com confirmação por e-mail não entra ainda', () async {
      srv.answers['AUTH signup'] = FakeSupabase.user();
      expect(await b.signUp('ana@x.com', 'segredo', 'Ana'), isFalse);
      expect(srv.last.query['redirect_to'], 'https://jogo/');
      expect((srv.last.body as Map)['data'], {'display_name': 'Ana'});
      srv.answers['AUTH signup'] = FakeSupabase.session();
      expect(await b.signUp('ana@x.com', 'segredo', 'Ana'), isTrue);
    });

    test('senha: pedir o link e trocar', () async {
      await b.sendPasswordReset('ana@x.com');
      expect(srv.last.what, 'AUTH recover');
      srv.answers['AUTH user'] = FakeSupabase.user();
      await b.setNewPassword('novasenha');
      expect((srv.last.body as Map)['password'], 'novasenha');
    });

    test('Google: abre a página de login; se não abrir, avisa', () async {
      await b.signInWithGoogle();
      expect(web.opened.single, contains('provider=google'));
      web.ok = false;
      await expectLater(b.signInWithGoogle(), _fails('Google'));
    });

    test('erros do login viram mensagens para o jogador', () async {
      for (final (msg, code, shown) in [
        ('Invalid login credentials', 400, 'incorretos'),
        ('Email not confirmed', 400, 'Confirme o e-mail'),
        ('User already registered', 422, 'Já existe uma conta'),
        ('Password should be at least 6 characters', 422, 'pelo menos 6'),
        ('Request rate limit reached', 429, 'Muitas tentativas'),
        ('Unable to validate: invalid email', 400, 'não parece válido'),
        ('Outra coisa', 400, 'Não deu certo: Outra coisa'),
      ]) {
        srv.answers['AUTH token'] = FakeSupabase.error(code, {'msg': msg, 'message': msg});
        await expectLater(b.signIn('a@x.com', 'segredo'), _fails(shown), reason: msg);
      }
    });
  });

  test('sem rede e erros do banco viram mensagens para o jogador', () async {
    srv.offline = true;
    await expectLater(b.loadProgress(), _fails('Sem conexão'));
    srv.offline = false;
    for (final (msg, shown) in [
      ('fase ocultada pela moderação', 'ocultada pela moderação'),
      ('new row violates policy for table "level_seals"', 'Só quem venceu'),
      ('coisa estranha', 'Erro ao falar com o servidor: coisa estranha'),
    ]) {
      srv.answers['GET levels'] = FakeSupabase.error(400, {'message': msg, 'code': 'P0001', 'details': null, 'hint': null});
      await expectLater(b.loadLevels(), _fails(shown));
    }
  });

  group('progresso e fases da conta', () {
    test('progresso: lê, grava e aceita conta sem nada guardado', () async {
      srv.answers['GET progress'] = [
        {'data': {'done': ['l1']}},
      ];
      expect(await b.loadProgress(), {'done': ['l1']});
      expect(srv.last.query['user_id'], 'eq.u1');
      srv.answers['GET progress'] = [];
      expect(await b.loadProgress(), isNull);
      await b.saveProgress({'done': []});
      expect(srv.last.body, {'user_id': 'u1', 'data': {'done': []}});
    });

    test('fases: lê as inteiras, atualiza, cria e apaga', () async {
      srv.answers['GET levels'] = [
        {'id': 'a', 'data': {'name': 'A'}, 'verified': true},
        {'id': 'quebrada', 'data': null, 'verified': false},
      ];
      final list = await b.loadLevels();
      expect((list.single.id, list.single.verified, list.single.data['name']), ('a', true, 'A'));
      srv.answers['PATCH levels'] = [{'id': 'a'}];
      expect(await b.saveLevel('a', 'N' * 60, {}, true), 'a');
      expect(((srv.last.body as Map)['name'] as String).length, 40);
      // apagada em outro aparelho: cria de novo
      srv.answers['PATCH levels'] = [];
      srv.answers['POST levels'] = {'id': 'nova'};
      expect(await b.saveLevel('a', 'A', {}, true), 'nova');
      expect((srv.last.body as Map)['owner'], 'u1');
      expect(await b.saveLevel(null, 'A', {}, false), 'nova');
      await b.deleteLevel('a');
      expect((srv.last.what, srv.last.query['id']), ('DELETE levels', 'eq.a'));
    });
  });

  group('perfis e comunidade', () {
    test('perfil: o próprio, o apelido e o de outra pessoa com as fases', () async {
      srv.answers['GET profiles'] = [author];
      expect(handleOf((await b.myProfile())!), 'Bia#bbbbbb');
      await b.setNickname('Aninha');
      expect(srv.last.body, {'nickname': 'Aninha'});
      srv.answers['GET levels'] = [level];
      final p = (await b.loadProfile('bbbbbb'))!;
      expect((p.profile.nickname, p.levels.single.name), ('Bia', 'Rampa'));
      srv.answers['GET profiles'] = [];
      expect(await b.loadProfile('nada'), isNull);
      srv.answers['RPC conquistas_perfil'] = {'done': ['l1']};
      expect(await b.loadAchievements('u2'), {'done': ['l1']});
      srv.answers['RPC conquistas_perfil'] = null;
      expect(await b.loadAchievements('u2'), isNull);
    });

    test('lista: campos que faltam têm um valor, e a busca trata % e _ como texto', () async {
      srv.answers['GET levels'] = [level, {'id': 'x', 'data': {}}, {'id': 'quebrada', 'data': 1}];
      final list = await b.loadCommunity(search: r' 50%_\ ', recent: true);
      expect(list, hasLength(2));
      final a = list.first, x = list.last;
      expect((a.code, a.likes, a.solutions, a.author.tag), ('abc123', 3, 4, 'bbbbbb'));
      expect(a.seals, {'criativa': 2});
      expect((x.code, x.name, x.likes, x.solutions, x.author.id), ('', '', 0, 0, ''));
      expect(srv.last.query['name'], r'ilike.%50\%\_\\%');
      expect(srv.last.query['order'], startsWith('published_at'));
      await b.loadCommunity();
      expect(srv.last.query.containsKey('name'), isFalse);
      expect(srv.last.query['order'], startsWith('likes'));
      expect((await b.loadLevelByCode('abc123'))!.id, 'lv1');
      expect(await b.loadRemixes('abc123'), hasLength(2));
      srv.answers['GET levels'] = [];
      expect(await b.loadLevelByCode('nada'), isNull);
    });

    test('publicar e tirar da comunidade', () async {
      await b.setPublic('lv1', true);
      expect((srv.last.body as Map)['published_at'], isNotNull);
      await b.setPublic('lv1', false);
      expect(srv.last.body, {'is_public': false, 'published_at': null});
    });

    test('soluções: lista, manda, a própria e a troca', () async {
      srv.answers['GET solutions'] = [sol, {...sol, 'data': null}, {...sol, 'author': null}];
      final list = await b.loadSolutions('lv1');
      expect(list, hasLength(2));
      expect((list.first.t, list.first.author.nickname, list.last.author.id), (2.0, 'Bia', ''));
      expect(srv.last.query['order'], contains('t.asc'), reason: 'as melhores primeiro');
      srv.answers['RPC enviar_solucao'] = true;
      expect(await b.sendSolution('lv1', 2, 3, 40, {}), isTrue);
      srv.answers['GET solutions'] = [sol];
      expect(await b.mySolution('lv1'), (t: 2.0, n: 3, c: 40));
      srv.answers['GET solutions'] = [];
      expect(await b.mySolution('lv1'), isNull);
      await b.replaceSolution('lv1', 3, 3, 40, {});
      expect(srv.last.what, 'RPC trocar_solucao');
    });

    test('ranking', () async {
      srv.answers['GET rankings'] = [sol, {...sol, 'data': 'x'}, {...sol, 'author': null}];
      final list = await b.loadRanking('l1');
      expect(list.map((s) => s.author.id), ['u2', '']);
      expect(srv.last.query['order'], contains('t.asc'));
      srv.answers['RPC enviar_ranking'] = false;
      expect(await b.sendRanking('l1', 2, 3, 40, {}), isFalse);
    });

    test('joinhas e selos', () async {
      srv.answers['GET level_likes'] = [{'level_id': 'lv1'}];
      expect(await b.myLikes(), {'lv1'});
      await b.like('lv1', true);
      expect(srv.last.what, 'POST level_likes');
      expect(srv.last.body, {'level_id': 'lv1'});
      await b.like('lv1', false);
      expect((srv.last.what, srv.last.query['user_id']), ('DELETE level_likes', 'eq.u1'));
      srv.answers['GET level_seals'] = [
        {'level_id': 'lv1', 'seal': 'criativa'},
        {'level_id': 'lv1', 'seal': 'dificil'},
      ];
      expect(await b.mySeals(), {'lv1': {'criativa', 'dificil'}});
      await b.setSeal('lv1', 'criativa', true);
      expect(srv.last.body, {'level_id': 'lv1', 'seal': 'criativa'});
      await b.setSeal('lv1', 'criativa', false);
      expect(srv.last.query['seal'], 'eq.criativa');
    });

    test('avisos: lê (com data quebrada também) e marca como lidos', () async {
      srv.answers['GET notifications'] = [
        {'id': 1, 'kind': 'joinha', 'data': {'level': 'lv1'}, 'read': false, 'created_at': '2026-01-01T00:00:00Z'},
        {'id': 2, 'kind': 'tempo', 'data': null, 'read': true, 'created_at': null},
      ];
      final l = await b.loadNotices();
      expect(l.first.data, {'level': 'lv1'});
      expect((l.first.read, l.first.at.year), (false, 2026));
      expect((l.last.data.isEmpty, l.last.read), (true, true));
      await b.markNoticesRead();
      expect(srv.last.body, {'read': true});
    });
  });

  group('denúncias e administração', () {
    test('denunciar; repetida avisa', () async {
      await b.report('fase', 'lv1', 'nome', 'spam', '');
      expect((srv.last.body as Map)['reporter'], 'u1');
      srv.answers['POST reports'] = FakeSupabase.error(409, {'message': 'duplicate', 'code': '23505'});
      await expectLater(b.report('fase', 'lv1', 'nome', 'spam', ''), _fails('já denunciou'));
      srv.answers['POST reports'] = FakeSupabase.error(400, {'message': 'outra', 'code': 'x'});
      await expectLater(b.report('fase', 'lv1', 'nome', 'spam', ''), _fails('outra'));
    });

    test('lista de denúncias junta o nome da fase, o dono e o perfil', () async {
      Map<String, Object?> r(int id, String target, String tid) =>
          {'id': id, 'target': target, 'target_id': tid, 'place': 'nome', 'reason': 'spam', 'note': null, 'status': 'nova', 'created_at': null};
      srv.answers['GET reports'] = [r(1, 'fase', 'lv1'), r(2, 'perfil', 'u2'), r(3, 'fase', 'sumiu')];
      srv.answers['GET levels'] = [
        {'id': 'lv1', 'name': 'Rampa', 'code': 'abc123', 'owner': 'u2', 'hidden': true},
      ];
      srv.answers['GET profiles'] = [author];
      final l = await b.loadReports();
      expect((l[0].label, l[0].link, l[0].ownerId, l[0].ownerNick, l[0].hidden), ('Rampa', 'abc123', 'u2', 'Bia', true));
      expect((l[1].label, l[1].link, l[1].ownerId, l[1].hidden), ('Bia#bbbbbb', 'bbbbbb', 'u2', false));
      expect((l[2].label, l[2].link, l[2].ownerId, l[2].ownerNick), ('(não encontrado)', '', '', ''));
      srv.answers['GET reports'] = [];
      expect(await b.loadReports(), isEmpty);
    });

    test('moderação e situação da denúncia', () async {
      await b.moderateLevel('lv1', true);
      expect(srv.last.what, 'RPC moderar_fase');
      expect(srv.last.body, {'fase': 'lv1', 'ocultar': true});
      await b.moderateNickname('u2', 'Jogador');
      expect(srv.last.body, {'perfil': 'u2', 'novo': 'Jogador'});
      await b.setReportStatus(1, 'vista');
      expect(srv.last.body, {'status': 'vista'});
    });

    test('métricas: junta os quatro resumos', () async {
      srv.answers.addAll({
        'GET admins': [{'user_id': 'u1'}],
        'RPC metricas': {'aparelhos': 5},
        'RPC metricas_desistencia': [1],
        'RPC metricas_desafio': [2],
        'RPC contas_por_dia': [3],
        'RPC jogadores_do_dia': [{'email': 'a'}, 'lixo'],
      });
      expect(await b.isAdmin(), isTrue);
      expect(await b.metrics(7), {'aparelhos': 5, 'desistencia': [1], 'desafio': [2], 'contas_por_dia': [3]});
      expect(await b.playersOfDay('2026-01-01'), [{'email': 'a'}]);
      srv.answers['RPC metricas'] = null;
      expect((await b.metrics(7)).containsKey('aparelhos'), isFalse);
      await b.markDay();
      expect(srv.last.what, 'RPC marcar_dia');
    });

    test('eventos e erros vão sem ler nada de volta', () async {
      await b.sendEvents([{'name': 'abrir'}]);
      expect(srv.last.what, 'POST events');
      await b.sendError({'message': 'x'});
      expect(srv.last.what, 'POST errors');
    });
  });
}
