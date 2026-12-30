// Métricas e moderação (só a conta que administra): denúncias, quem jogou no
// dia, onde mais desistem e o desafio do dia.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/net/backend.dart';
import 'package:geringonca/ui/menu_page.dart' show ProfilePage;
import 'package:geringonca/ui/metrics_page.dart';

import 'ajuda.dart';

class _Admin extends World {
  _Admin() : super(admin: true);
  final List<int> asked = [];
  Map<String, dynamic> extra = {};
  List<Map<String, dynamic>>? players;

  @override
  Future<Map<String, dynamic>> metrics(int days) async {
    asked.add(days);
    return {...await super.metrics(days), ...extra};
  }

  @override
  Future<List<Map<String, dynamic>>> playersOfDay(String day) async {
    if (refuse['players'] case final m?) throw BackendError(m);
    return players ?? await super.playersOfDay(day);
  }
}

Report report(int id, {String target = 'fase', String targetId = 'x1', String place = 'nome', String status = 'nova', String label = 'Rampa', String link = '', String ownerId = biaId, bool hidden = false, String note = ''}) => (
      id: id,
      target: target,
      targetId: targetId,
      place: place,
      reason: 'ofensivo',
      note: note,
      status: status,
      at: DateTime(2026, 12, 1, 10, 5),
      label: label,
      link: link,
      ownerId: ownerId,
      ownerNick: 'Bia',
      hidden: hidden,
    );

void main() {
  Future<void> open(WidgetTester t, World w) async {
    screen(t, const Size(900, 5000));
    await show(t, MetricsPage(g: w.g));
  }

  testWidgets('mudar o período pede os dias certos; sem permissão, mostra o erro', (t) async {
    final w = _Admin();
    await open(t, w);
    await tapOn(t, '7 dias');
    await tapOn(t, '30 dias');
    expect(w.asked, [14, 7, 30]);
    expect(find.text('Nenhuma denúncia.'), findsOneWidget);
    await close(t, w);

    final other = World();
    await open(t, other);
    expect(find.text('Só quem administra o jogo vê as métricas.'), findsOneWidget);
    expect(find.text('Jogadores por dia'), findsNothing);
    await close(t, other);
  });

  testWidgets('desistências e desafio do dia: porcentagens, e traço quando não há dados', (t) async {
    final w = _Admin()
      ..extra = {
        'desistencia': [
          {'fase': 'l1', 'rodaram': 8, 'desistiram': 2, 'tentativas': 3.5},
          {'fase': 'zzz', 'rodaram': 0, 'desistiram': 0, 'tentativas': null},
        ],
        'desafio': [
          {'dia': '2026-12-05', 'fase': 'l1', 'abriram': 10, 'venceram': 3, 'ranking': 1},
          {'dia': null, 'fase': null, 'abriram': 0, 'venceram': 0, 'ranking': 0},
        ],
      };
    await open(t, w);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('3.5'), findsOneWidget);
    expect(find.text('zzz'), findsOneWidget, reason: 'fase que não é do jogo aparece pelo id');
    expect(find.text('05/12 · 01 Primeiros passos'), findsOneWidget);
    expect(find.text('30%'), findsOneWidget);
    expect(find.text('? · ?'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(5), reason: '2 na tabela de fases (sem média) e 3 aqui');
    await close(t, w);
  });

  testWidgets('denúncia de fase: abrir, ocultar, mostrar de novo e dar por resolvida', (t) async {
    final w = _Admin();
    final lv = w.publishAs(biaId, 'x1', 'Rampa');
    w.reportList = [report(1, link: lv.code, note: 'nome feio')];
    await open(t, w);
    expect(find.text('Fase: Rampa'), findsOneWidget);
    expect(find.text('Criada por Bia'), findsOneWidget);
    expect(find.text('Problema no nome da fase · ofensa ou preconceito'), findsOneWidget);
    expect(find.text('"nome feio"'), findsOneWidget);
    expect(find.text('Trocar apelido'), findsNothing, reason: 'o problema não é o apelido');
    await tapOn(t, find.widgetWithText(TextButton, 'Abrir'));
    expect(find.text('Soluções'), findsOneWidget);
    await t.binding.handlePopRoute();
    await frames(t);

    await tapOn(t, 'Ocultar fase');
    await tapOn(t, 'Cancelar');
    expect(w.actions, isEmpty);
    w.refuse['hide'] = 'Sem permissão.';
    await tapOn(t, 'Ocultar fase');
    await tapOn(t, 'Ocultar');
    expect(find.text('Sem permissão.'), findsOneWidget);
    w.refuse.clear();
    w.reportList = [report(1, link: lv.code, hidden: true, status: 'resolvida')];
    await tapOn(t, 'Ocultar fase');
    await tapOn(t, 'Ocultar');
    expect(w.actions, ['x1 oculta']);
    expect(find.text('Sem permissão.'), findsNothing);
    expect(find.text('Fase: Rampa (oculta)'), findsOneWidget);
    expect(find.text('Resolvida'), findsNothing);
    await tapOn(t, 'Mostrar fase de novo');
    await tapOn(t, 'Mostrar de novo');
    expect(w.actions, ['x1 oculta', 'x1 mostra']);
    await tapOn(t, 'Marcar como vista');
    expect(w.actions.last, '1 vista');
    await close(t, w);
  });

  testWidgets('denúncia de perfil: abrir o perfil e trocar o apelido', (t) async {
    final w = _Admin();
    w.reportList = [report(2, target: 'perfil', targetId: biaId, place: 'apelido', label: 'Bia', link: 'bbbbbb')];
    await open(t, w);
    expect(find.text('Perfil: Bia'), findsOneWidget);
    await tapOn(t, find.widgetWithText(TextButton, 'Abrir'));
    expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'bbbbbb');
    await t.binding.handlePopRoute();
    await frames(t);
    await tapOn(t, 'Trocar apelido');
    await tapOn(t, 'Cancelar');
    expect(w.actions, isEmpty);
    await tapOn(t, 'Trocar apelido');
    await t.enterText(find.byType(TextField), '   ');
    await tapOn(t, 'Trocar');
    expect(find.text('Escreva um apelido.'), findsOneWidget);
    await tapOn(t, 'Trocar apelido');
    await t.enterText(find.byType(TextField), 'Jogadora');
    await tapOn(t, 'Trocar');
    expect(w.actions, ['$biaId Jogadora']);
    w.refuse['status'] = 'Caiu a conexão.';
    await tapOn(t, 'Resolvida');
    expect(find.text('Caiu a conexão.'), findsOneWidget);
    await close(t, w);
  });

  testWidgets('lista de denúncias que não carrega mostra o erro', (t) async {
    final w = _Admin()..refuse['reports'] = 'Sem servidor.';
    await open(t, w);
    expect(find.text('Sem servidor.'), findsOneWidget);
    expect(find.text('Nenhuma denúncia.'), findsNothing);
    await close(t, w);
  });

  testWidgets('quem jogou no dia: copiar os e-mails e ir ao perfil', (t) async {
    final w = _Admin();
    w.players = [
      {'apelido': 'Bia', 'codigo': 'bbbbbb', 'email': 'bia@x.com', 'nome': '', 'entrada': '', 'criada': '2026-11-01T10:00:00+00:00', 'ultimo_acesso': 'xxxxxxxxxxxxxxxxxxxx'},
      {'apelido': '', 'codigo': '', 'email': 'caio@x.com', 'nome': 'Caio', 'entrada': 'google', 'criada': null, 'vencidas': 3},
    ];
    screen(t, const Size(900, 5000));
    final copied = await show(t, MetricsPage(g: w.g));
    await tapOn(t, find.textContaining('14/11 · '));
    expect(find.text('Bia#bbbbbb'), findsOneWidget);
    expect(find.text('(sem apelido)'), findsOneWidget);
    expect(find.textContaining('Entrou com ? · conta criada 01/11/2026 07:00 · último acesso —'), findsOneWidget, reason: 'horário de Brasília');
    await tapOn(t, 'Copiar os 2 e-mails');
    expect(copied, ['bia@x.com, caio@x.com']);
    expect(find.text('E-mails copiados.'), findsOneWidget);
    await tapOn(t, find.byTooltip('Ver perfil'));
    expect(t.widget<ProfilePage>(find.byType(ProfilePage)).tag, 'bbbbbb');
    await t.binding.handlePopRoute();
    await frames(t);

    w.players = [];
    await tapOn(t, find.textContaining('14/11 · '));
    expect(find.text('Nenhuma conta neste dia.'), findsOneWidget);
    await t.binding.handlePopRoute();
    await frames(t);
    w.refuse['players'] = 'Falhou.';
    await tapOn(t, find.textContaining('14/11 · '));
    expect(find.text('Falhou.'), findsOneWidget);
    await close(t, w);
  });
}
