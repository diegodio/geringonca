import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter/services.dart';

import '../core/challenge.dart';
import '../core/daily.dart';
import '../core/i18n.dart';
import '../core/levels.dart';
import '../core/model.dart';
import '../core/version.dart';
import '../game/controller.dart';
import '../game/ink.dart';
import '../game/palette.dart';
import '../game/profile_stats.dart';
import '../game/progress.dart';
import '../net/backend.dart';
import 'game_page.dart';
import 'how_to_play.dart';
import 'account_sheet.dart';
import 'changelog_dialog.dart';
import 'level_thumb.dart';
import 'logo.dart';
import 'metrics_page.dart';
import 'options.dart';
import 'platform/link.dart';
import 'remix_credit.dart';
import 'seals.dart';
import 'widgets.dart';

part 'community_page.dart';
part 'oficina_page.dart';
part 'search_bar.dart';

/// Abre a bancada; [prepare] escolhe a fase ou abre o editor antes.
Future<void> _play(BuildContext context, GameController g, [VoidCallback? prepare]) async {
  prepare?.call();
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GamePage(g: g)));
}

void _openLevel(BuildContext context, GameController g, Level lv) {
  // sem conta, só as primeiras fases: abre a conta para entrar
  if (g.progress.needsAccount(lv.id!)) {
    showAccountSheet(context, g);
    return;
  }
  final blocker = g.progress.blocker(lv.id!);
  if (blocker != null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr('Conclua "{b}" para liberar "{lv}".', {'b': tr(blocker.name), 'lv': tr(lv.name)}))));
    return;
  }
  _play(context, g, () => g.chooseLevel(lv.id!));
}

/// Como o ListenableBuilder, mas uma tela coberta por outra (o menu embaixo da
/// bancada) não se reconstrói a cada mudança do jogo: espera voltar a aparecer
/// e aí se atualiza de uma vez.
class _WhileVisible extends StatefulWidget {
  final Listenable listenable;
  final WidgetBuilder builder;
  const _WhileVisible({required this.listenable, required this.builder});
  @override
  State<_WhileVisible> createState() => _WhileVisibleState();
}

class _WhileVisibleState extends State<_WhileVisible> {
  Widget? _last;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void didUpdateWidget(_WhileVisible old) {
    super.didUpdateWidget(old);
    old.listenable.removeListener(_changed);
    widget.listenable.addListener(_changed);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  // o Navigator desliga o TickerMode das telas cobertas e o liga quando elas
  // voltam; depender dele aqui já pede a reconstrução na volta
  @override
  Widget build(BuildContext context) {
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible || _last == null) _last = widget.builder(context);
    return _last!;
  }
}

const _gap = 10.0;

/// Quantas colunas de cartões cabem em [width], e a largura de cada cartão.
({int cols, double w}) _columns(double width, {double minW = 190, int maxCols = 5}) {
  final cols = ((width + _gap) / (minW + _gap)).floor().clamp(2, maxCols);
  return (cols: cols, w: (width - _gap * (cols - 1)) / cols);
}

/// A mesma grade de [_grid] em linhas soltas, para [_menuList]: só as linhas
/// perto da tela são montadas.
List<Widget> _gridRows(double width, List<Widget Function(double)> cards, {double minW = 190, int maxCols = 5}) {
  final (:cols, :w) = _columns(width, minW: minW, maxCols: maxCols);
  return [
    for (var i = 0; i < cards.length; i += cols)
      Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : _gap),
        child: Builder(
          builder: (_) => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: _gap, children: [for (final card in cards.skip(i).take(cols)) card(w)]),
        ),
      ),
  ];
}

/// Grade que divide a largura em colunas iguais: 2 no celular, até 5 no computador.
Widget _grid(List<Widget Function(double)> cards, {double minW = 190, int maxCols = 5}) => LayoutBuilder(builder: (context, box) {
      final (cols: _, :w) = _columns(box.maxWidth, minW: minW, maxCols: maxCols);
      return Wrap(spacing: _gap, runSpacing: _gap, children: [for (final card in cards) card(w)]);
    });

/// Como [_menuScaffold], mas em lista preguiçosa: só os blocos perto da tela
/// são montados e desenhados (a tela de fases tem mais de 100 cartões).
/// Os blocos recebem a largura que têm, para dividir cartões em linhas.
Widget _menuList(Palette c, GameController g, List<Widget> Function(BuildContext context, double width) items) => Scaffold(
      backgroundColor: c.bg,
      body: Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GraphPaper(c)))),
        SafeArea(
          child: LayoutBuilder(builder: (_, box) => _WhileVisible(listenable: Listenable.merge([g, g.account]), builder: (context) {
            final list = items(context, math.min(1040, box.maxWidth - 32));
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).size.height < 500 ? 12 : 24, 16, 40),
              itemCount: list.length,
              itemBuilder: (context, i) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [list[i]]),
                ),
              ),
            );
          })),
        ),
      ]),
    );

int _targetCount(Level l) => [l.targets.t, l.targets.n, l.targets.c].where((v) => v != null).length;

/// Fundo comum das telas do menu: papel milimetrado, rolagem e largura máxima.
Widget _menuScaffold(Palette c, GameController g, Widget Function(BuildContext context) body) => Scaffold(
      backgroundColor: c.bg,
      body: Stack(children: [
        // o menu inteiro é uma folha do caderno de laboratório, em papel milimetrado
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GraphPaper(c)))),
        SafeArea(
          child: _WhileVisible(
            listenable: Listenable.merge([g, g.account]),
            builder: (context) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).size.height < 500 ? 12 : 24, 16, 40),
              child: Center(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1040), child: body(context)),
              ),
            ),
          ),
        ),
      ]),
    );

/// Tela inicial: continuar, as fases, a comunidade, criar fase, tutorial e como jogar.
/// As fases ficam numa tela própria ([LevelsPage]), para a primeira tela não ser
/// uma parede de cadeados.
class MenuPage extends StatelessWidget {
  final GameController g;
  const MenuPage({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    return _menuScaffold(c, g, (context) {
      final pr = g.progress;
      final done = kBuiltin.where((l) => pr.isDone(l.id!)).length;
      final stars = kBuiltin.fold(0, (s, l) => s + pr.starsOf(l.id!));
      final maxStars = kBuiltin.fold(0, (s, l) => s + _targetCount(l));
      final started = done > 0 || pr.savedParts(g.level.id!) != null;
      final low = MediaQuery.of(context).size.height < 500; // celular deitado
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      // o nome montado com as peças; encolhe se a tela for estreita
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(fit: BoxFit.scaleDown, child: LogoWord(height: low ? 64 : 112)),
                          ),
                        ),
                        // avisos da conta: joinhas e tempos batidos, com quantos faltam ler
                        if (g.account?.signedIn ?? false)
                          IconButton(
                            tooltip: tr('Avisos'),
                            icon: Badge(
                              isLabelVisible: g.account!.unread > 0,
                              label: Text('${math.min(g.account!.unread, 99)}'),
                              child: Icon(g.account!.unread > 0 ? Icons.notifications : Icons.notifications_none, color: g.account!.unread > 0 ? c.cw : c.muted, size: 24),
                            ),
                            onPressed: () => showNotices(context, g),
                          ),
                        // conta: entrar, criar conta e sincronização (só quando o jogo tem servidor)
                        if (g.account?.enabled ?? false)
                          IconButton(
                            tooltip: tr(g.account!.signedIn ? 'Sua conta' : 'Entrar'),
                            icon: Icon(g.account!.signedIn ? Icons.account_circle : Icons.account_circle_outlined,
                                color: g.account!.signedIn ? c.zone : c.muted, size: 24),
                            onPressed: () => showAccountSheet(context, g),
                          ),
                        // painel de métricas: só para quem administra o jogo
                        if (g.account?.admin ?? false)
                          IconButton(
                            tooltip: 'Métricas',
                            icon: Icon(Icons.insights, color: c.accent, size: 22),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MetricsPage(g: g))),
                          ),
                        // opções num canto discreto: sons, vibração e posição do painel
                        IconButton(
                          tooltip: tr('Opções'),
                          icon: Icon(Icons.tune, color: c.muted, size: 22),
                          onPressed: () => showOptions(context, g),
                        ),
                      ]),
                      // a bancada: uma barra de madeira com juntas, como no jogo
                      SizedBox(height: 18, child: CustomPaint(painter: _BenchRule(c))),
                      SizedBox(height: low ? 8 : 12),
                      Text(tr('Monte engenhocas com barras, rodas e ímãs e leve a bola até a meta.'),
                          style: GameFonts.ibmPlexSans(fontSize: 16, color: c.ink.withValues(alpha: .75))),
                      SizedBox(height: low ? 10 : 18),
                      // o principal, grande: continuar de onde parou (ou começar, com o tutorial)
                      TB(
                        c: c,
                        primary: true,
                        label: started ? tr('▶ Continuar: {n}', {'n': tr(g.level.name)}) : tr('▶ Começar'),
                        // na primeira visita, Começar abre o tutorial guiado
                        onTap: () => _play(context, g, () => !started && !g.tutSeen ? g.startTutorial() : g.chooseLevel(g.level.id!)),
                      ),
                      const SizedBox(height: 12),
                      _DailyCard(c: c, g: g),
                      const SizedBox(height: 12),
                      _grid(minW: 150, maxCols: 4, [
                        (w) => _HomeCard(c: c, width: w, icon: Icons.grid_view_rounded, title: tr('Fases'), sub: tr('{d} de {n} concluídas', {'d': done, 'n': kBuiltin.length}),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LevelsPage(g: g)))),
                        if (g.account?.enabled ?? false)
                          (w) => _HomeCard(c: c, width: w, icon: Icons.public, title: tr('Comunidade'), sub: tr('Fases criadas pelos jogadores'),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CommunityPage(g: g)))),
                        (w) => _HomeCard(c: c, width: w, icon: Icons.architecture, title: tr('Criar fase'), sub: tr('Monte a sua no editor'), onTap: () => _play(context, g, () {
                          g.newLevel();
                          g.editFromMenu = true;
                        })),
                        (w) => _HomeCard(c: c, width: w, icon: Icons.handyman_outlined, title: tr('Oficina'), sub: tr('Suas fases, só você vê'),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OficinaPage(g: g)))),
                        (w) => _HomeCard(c: c, width: w, icon: Icons.school_outlined, title: tr('Tutorial'), sub: tr('O básico, passo a passo'), onTap: () => _play(context, g, g.startTutorial)),
                        (w) => _HomeCard(c: c, width: w, icon: Icons.menu_book_outlined, title: tr('Como jogar'), sub: tr('Peças, regras e medalhas'), onTap: () => _howTo(context, c)),
                      ]),
                      const SizedBox(height: 18),
                      _ProgressCard(c: c, g: g, done: done, stars: stars, maxStars: maxStars),
                      // sem conta: convite para entrar (só as primeiras fases ficam abertas)
                      if ((g.account?.enabled ?? false) && !g.account!.signedIn) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                          decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.accent)),
                          child: Row(children: [
                            Icon(Icons.lock_open, color: c.accent, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                  tr('Sem conta você joga as {n} primeiras fases. Entre para liberar todas e guardar o progresso na nuvem.', {'n': kGuestLevels}),
                                  style: GameFonts.ibmPlexSans(fontSize: 13.5, color: c.ink)),
                            ),
                            const SizedBox(width: 8),
                            TB(c: c, small: true, primary: true, label: 'Entrar', onTap: () => showAccountSheet(context, g)),
                          ]),
                        ),
                      ],
                      // pé da página: versão (abre o histórico de versões) e créditos do estúdio
                      const SizedBox(height: 28),
                      // só o número da versão é link; a fase e a data ficam em texto comum
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(4),
                          onTap: () => showChangelog(context, c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                            child: Text('v$kAppVersion',
                                style: GameFonts.ibmPlexMono(
                                    fontSize: 11.5, color: c.accent, decoration: TextDecoration.underline, decorationColor: c.accent)),
                          ),
                        ),
                        Text(versionLabel.substring('v$kAppVersion'.length), style: GameFonts.ibmPlexMono(fontSize: 11.5, color: c.muted)),
                      ]),
                      Text('© 2026 Aftershock Studios', textAlign: TextAlign.center, style: GameFonts.ibmPlexMono(fontSize: 11, color: c.muted)),
      ]);
    });
  }

  void _howTo(BuildContext context, Palette c) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: c.paper,
          title: Text(tr('Como jogar'), style: GameFonts.chakraPetch(fontWeight: FontWeight.w700, color: c.ink)),
          content: SingleChildScrollView(child: HowToPlay(c: c)),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('Fechar')))],
        ),
      );
}

/// As fases: uma prancha por capítulo, em ordem de dificuldade, e as fases próprias.
/// Filtros da tela de Fases.
enum _LevelFilter { all, todo, done, medals }

class LevelsPage extends StatefulWidget {
  final GameController g;
  const LevelsPage({super.key, required this.g});
  @override
  State<LevelsPage> createState() => _LevelsPageState();
}

class _LevelsPageState extends State<LevelsPage> {
  GameController get g => widget.g;
  final _search = TextEditingController();
  String _q = '';
  _LevelFilter _filter = _LevelFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// A fase aparece com a busca e o filtro atuais?
  bool _shows(Level lv) {
    final pr = g.progress, id = lv.id!;
    if (!nameMatches(_q, [tr(lv.name), lv.name])) return false;
    return switch (_filter) {
      _LevelFilter.all => true,
      _LevelFilter.todo => !pr.isDone(id),
      _LevelFilter.done => pr.isDone(id),
      _LevelFilter.medals => pr.isDone(id) && pr.starsOf(id) < _targetCount(lv),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final ink = Ink(g, c, mono: GameFonts.ibmPlexMono().fontFamily!, display: GameFonts.chakraPetch().fontFamily!);
    return _menuList(c, g, (context, _) {
      final pr = g.progress;
      var shown = 0; // as fases próprias ficam na Oficina
      final chapters = <Widget>[];
      for (final (ci, (title, sub, count)) in kChapters.indexed) {
        final first = kChapters.take(ci).fold(0, (a, ch) => a + ch.$3);
        final levels = kBuiltin.skip(first).take(count).toList();
        // o número da fase continua o da ordem do jogo, mesmo filtrando
        final visible = [for (final (i, lv) in levels.indexed) if (_shows(lv)) (first + i + 1, lv)];
        if (visible.isEmpty) continue;
        shown += visible.length;
        if (chapters.isNotEmpty) chapters.add(const SizedBox(height: 22));
        // uma prancha por capítulo, em ordem de dificuldade
        chapters.add(_Sheet(
          c: c,
          number: ci + 1,
          title: tr(title),
          sub: tr(sub),
          done: levels.where((l) => pr.isDone(l.id!)).length,
          count: count,
          child: _grid([
            for (final (n, lv) in visible) (w) => _LevelCard(c: c, g: g, ink: ink, lv: lv, number: n, width: w, onTap: () => _openLevel(context, g, lv)),
          ]),
        ));
      }
      return [
        Row(children: [
          IconButton(tooltip: tr('Voltar'), icon: Icon(Icons.arrow_back, color: c.ink), onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 4),
          Text(tr('Fases'), style: GameFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink)),
        ]),
        const SizedBox(height: 12),
        _SearchFilters<_LevelFilter>(
          c: c,
          ctl: _search,
          hint: 'Procurar fase pelo nome',
          onSearch: (v) => setState(() => _q = v),
          filters: const [
            (_LevelFilter.all, 'Todas'),
            (_LevelFilter.todo, 'A vencer'),
            (_LevelFilter.done, 'Vencidas'),
            (_LevelFilter.medals, 'Faltam medalhas'),
          ],
          filter: _filter,
          onFilter: (f) => setState(() => _filter = f),
        ),
        const SizedBox(height: 22),
        ...chapters,
        if (shown == 0) Text(tr('Nenhuma fase encontrada.'), style: GameFonts.ibmPlexSans(fontSize: 14.5, color: c.muted)),
      ];
    });
  }
}

/// Desafio do dia: a mesma fase para todo mundo, aberta mesmo sem conta.
/// Com conta, vencer põe o resultado no ranking do dia.
class _DailyCard extends StatelessWidget {
  final Palette c;
  final GameController g;
  const _DailyCard({required this.c, required this.g});

  @override
  Widget build(BuildContext context) {
    final day = g.today, base = g.dailyLevel, localId = dailyLocalId(day);
    final ink = Ink(g, c, mono: GameFonts.ibmPlexMono().fontFamily!, display: GameFonts.chakraPetch().fontFamily!);
    final done = g.progress.isDone(localId);
    final rec = g.progress.recordOf(localId);
    final small = GameFonts.ibmPlexSans(fontSize: 13, color: c.muted);
    final date = '${day.substring(8, 10)}/${day.substring(5, 7)}';
    final online = g.account?.enabled ?? false;
    void ranking() => showRanking(context, g, rankKey: dailyKey(day), base: base, localId: localId, title: tr('Desafio do dia: {lv}', {'lv': tr(base.name)}));
    return Container(
      decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.ball, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, box) {
        final thumb = SizedBox(width: box.maxWidth < 520 ? 120 : 170, child: LevelThumb(lv: base, ink: ink));
        final info = Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('DESAFIO DO DIA · {d}', {'d': date}), style: GameFonts.ibmPlexMono(fontSize: 11.5, letterSpacing: 1, color: c.cw)),
              Text(tr(base.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: GameFonts.chakraPetch(fontSize: 19, fontWeight: FontWeight.w700, color: c.ink)),
              Text(
                done
                    ? tr('Vencido hoje: {t} s.', {'t': fmt(((rec['t'] as num?) ?? 0).toDouble())})
                    : tr(online ? 'A mesma fase para todos. Com a conta, o seu resultado entra no ranking do dia.' : 'A mesma fase para todos, um desafio novo por dia.'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: small,
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                TB(c: c, small: true, primary: !done, icon: Icons.play_arrow, label: done ? 'Jogar de novo' : 'Jogar', onTap: () => _play(context, g, g.playDaily)),
                if (online) TB(c: c, small: true, icon: Icons.leaderboard_outlined, label: 'Ranking do dia', onTap: ranking),
              ]),
            ]),
          ),
        );
        return InkWell(onTap: () => _play(context, g, g.playDaily), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [thumb, info]));
      }),
    );
  }
}

/// Cartão de uma ação da tela inicial: ícone, título e uma linha de explicação.
class _HomeCard extends StatelessWidget {
  final Palette c;
  final double width;
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  const _HomeCard({required this.c, required this.width, required this.icon, required this.title, required this.sub, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = GameFonts.ibmPlexSans(fontSize: 12.5, color: c.muted);
    return SizedBox(
        width: width,
        child: Material(
          color: c.paper,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: c.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: c.accent, size: 26),
                const SizedBox(height: 8),
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: GameFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink)),
                const SizedBox(height: 2),
                // duas linhas sempre reservadas: todos os cartões têm a mesma altura
                Stack(children: [
                  ExcludeSemantics(child: Opacity(opacity: 0, child: Text(' \n ', maxLines: 2, style: style))),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: style),
                ]),
              ]),
            ),
          ),
        ),
      );
  }
}

/// Cartão de uma fase: miniatura da bancada, número, nome, medalhas e situação
/// (concluída, nova ou bloqueada).
class _LevelCard extends StatelessWidget {
  final Palette c;
  final GameController g;
  final Ink ink;
  final Level lv;
  final int? number;
  final double width;
  final VoidCallback onTap;
  const _LevelCard({required this.c, required this.g, required this.ink, required this.lv, this.number, required this.width, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pr = g.progress, id = lv.id!, open = pr.isUnlocked(id), done = pr.isDone(id);
    final m = pr.medalsOf(id), tg = lv.targets;
    final medals = [if (tg.t != null) m['t'] == true, if (tg.n != null) m['n'] == true, if (tg.c != null) m['c'] == true];
    final current = g.level.id == id && open;
    // bloqueada: aponta pelo número (que cabe no cartão) a fase que falta concluir
    final account = pr.needsAccount(id); // sem conta, depois das primeiras fases
    final need = open || account ? 0 : kBuiltin.indexOf(pr.blocker(id)!) + 1;
    final status = account
        ? tr('Só com conta')
        : !open
            ? tr('Conclua a {n}', {'n': need.toString().padLeft(2, '0')})
            : tr(done ? 'Concluída' : 'Nova');
    return SizedBox(
      width: width,
      child: Material(
        color: c.paper,
        elevation: current ? 2 : 0,
        shadowColor: c.ink.withValues(alpha: .25),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: current ? c.ink : c.line, width: current ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Stack(children: [
              LevelThumb(lv: lv, ink: ink, locked: !open),
              if (!open)
                Positioned.fill(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: c.paper.withValues(alpha: .9), shape: BoxShape.circle, border: Border.all(color: c.line)),
                      child: Icon(Icons.lock_outline, size: 18, color: c.muted),
                    ),
                  ),
                ),
              // número da fase como etiqueta presa no canto da prancha
              if (number != null)
                Positioned(
                  left: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(7, 2, 8, 3),
                    decoration: BoxDecoration(
                      color: done ? c.zone : c.ink,
                      borderRadius: const BorderRadius.only(bottomRight: Radius.circular(8)),
                    ),
                    child: Text(number!.toString().padLeft(2, '0'),
                        style: GameFonts.chakraPetch(fontSize: 15, height: 1.1, fontWeight: FontWeight.w700, color: c.paper)),
                  ),
                ),
              if (pr.isNew(id))
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 3, 7, 3),
                    decoration: BoxDecoration(color: c.zone, borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(8))),
                    child: Text(tr('NOVA'), style: GameFonts.chakraPetch(fontSize: 12, height: 1.1, fontWeight: FontWeight.w700, color: c.paper)),
                  ),
                ),
              if (done)
                Positioned(
                  right: 6,
                  top: 5,
                  child: Transform.rotate(angle: -.18, child: _Stamp(c: c, text: tr('OK'))),
                ),
            ]),
            Container(height: 1, color: c.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(lv.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GameFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: open ? c.ink : c.muted)),
                const SizedBox(height: 4),
                Row(children: [
                  for (final on in medals) Icon(on ? Icons.star : Icons.star_border, size: 17, color: on ? c.medal : c.muted),
                  // desafios extras ganhos nesta fase
                  if (pr.badgesOf(id).isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Tooltip(
                      message: tr('Desafios extras ganhos'),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.verified, size: 15, color: c.zone),
                        Text('${pr.badgesOf(id).length}', style: GameFonts.ibmPlexMono(fontSize: 11, color: c.zoneText)),
                      ]),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: GameFonts.ibmPlexMono(fontSize: 11, color: current ? c.ink : c.muted)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Carimbo de "fase concluída" sobre a miniatura.
class _Stamp extends StatelessWidget {
  final Palette c;
  final String text;
  const _Stamp({required this.c, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: c.paper.withValues(alpha: .85),
          border: Border.all(color: c.zone, width: 2),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(text, style: GameFonts.chakraPetch(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: c.zoneText)),
      );
}

/// Prancha de um capítulo: cabeçalho com o número numa roda, título, subtítulo,
/// quantas fases foram concluídas (numa barra de madeira) e as fases embaixo.
class _Sheet extends StatelessWidget {
  final Palette c;
  final int? number;
  final String title, sub;
  final int done, count;
  final Widget child;
  const _Sheet({required this.c, this.number, required this.title, required this.sub, this.done = 0, this.count = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    // cada capítulo tem a cor de uma peça
    final colors = [c.cw, c.rod, c.water, c.free, c.lift, c.mN, c.ccw];
    final col = number == null ? c.ball : colors[(number! - 1) % colors.length];
    return Container(
      decoration: BoxDecoration(
        color: c.paper.withValues(alpha: .93),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.line),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox.square(dimension: 46, child: CustomPaint(painter: _ChapterWheel(c, col, number))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (number != null)
                Text(tr('CAPÍTULO {n}', {'n': number}), style: GameFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1.2, color: c.muted)),
              Text(title, style: GameFonts.chakraPetch(fontSize: 22, height: 1.1, fontWeight: FontWeight.w700, color: c.ink)),
              const SizedBox(height: 2),
              Text(sub, style: GameFonts.ibmPlexSans(fontSize: 13.5, color: c.muted)),
            ]),
          ),
          if (count > 0) ...[
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$done/$count', style: GameFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: done == count ? c.zone : c.ink)),
              const SizedBox(height: 4),
              SizedBox(width: 74, height: 12, child: CustomPaint(painter: _RodGauge(c, done / count))),
            ]),
          ],
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

/// Ficha de progresso: um cartão de anotações com fita nos cantos, as contas
/// gerais e uma barra de madeira com uma junta por capítulo.
class _ProgressCard extends StatelessWidget {
  final Palette c;
  final GameController g;
  final int done, stars, maxStars;
  const _ProgressCard({required this.c, required this.g, required this.done, required this.stars, required this.maxStars});

  @override
  Widget build(BuildContext context) {
    final pr = g.progress;
    final parts = <double>[];
    var first = 0;
    for (final (_, _, n) in kChapters) {
      parts.add(kBuiltin.skip(first).take(n).where((l) => pr.isDone(l.id!)).length / n);
      first += n;
    }
    TextStyle big(Color col) => GameFonts.chakraPetch(fontSize: 24, height: 1, fontWeight: FontWeight.w700, color: col);
    final small = GameFonts.ibmPlexMono(fontSize: 11.5, color: c.muted);
    return CustomPaint(
      foregroundPainter: _Tape(c),
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        decoration: BoxDecoration(color: c.paper, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // margem vermelha de caderno
            const SizedBox(width: 18),
            Container(width: 1.5, color: c.goal.withValues(alpha: .45)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('FICHA DE PROGRESSO'), style: GameFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1.2, color: c.muted)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 22, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.end, children: [
                    Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('$done', style: big(c.ink)),
                      Text(' / ${kBuiltin.length} ', style: small),
                      Text(tr('fases'), style: small),
                    ]),
                    Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Icon(Icons.star, size: 22, color: c.medal),
                      Text(' $stars', style: big(c.ink)),
                      Text(' / $maxStars ', style: small),
                      Text(tr('medalhas'), style: small),
                    ]),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, height: 22, child: CustomPaint(painter: _ChapterRod(c, parts))),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Fundo do menu: papel milimetrado, como a bancada.
class _GraphPaper extends CustomPainter {
  final Palette c;
  _GraphPaper(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = c.bg);
    final minor = Paint()
      ..color = c.grid.withValues(alpha: .55)
      ..strokeWidth = 1;
    final major = Paint()
      ..color = c.gridMajor.withValues(alpha: .55)
      ..strokeWidth = 1;
    for (var x = 0.0, i = 0; x <= size.width; x += 20, i++) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), i % 5 == 0 ? major : minor);
    }
    for (var y = 0.0, i = 0; y <= size.height; y += 20, i++) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), i % 5 == 0 ? major : minor);
    }
  }

  @override
  bool shouldRepaint(_GraphPaper old) => old.c != c;
}

/// Barra de madeira com juntas nas pontas e uma roda no fim, sob o logotipo.
class _BenchRule extends CustomPainter {
  final Palette c;
  _BenchRule(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, end = size.width - 12;
    final wood = Paint()
      ..color = c.rod
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(6, y), Offset(end - 14, y), wood);
    final joint = Paint()..color = c.paper;
    final ring = Paint()
      ..color = c.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final x in [6.0, end - 14]) {
      canvas.drawCircle(Offset(x, y), 3.2, joint);
      canvas.drawCircle(Offset(x, y), 3.2, ring);
    }
    // roda com motor na ponta
    canvas.drawCircle(Offset(end, y), 8, Paint()..color = c.cw);
    canvas.drawCircle(Offset(end, y), 8, ring);
    canvas.drawLine(Offset(end - 5, y), Offset(end + 5, y), ring);
    canvas.drawLine(Offset(end, y - 5), Offset(end, y + 5), ring);
  }

  @override
  bool shouldRepaint(_BenchRule old) => old.c != c;
}

/// Número do capítulo dentro de uma roda, com raios, na cor do capítulo.
class _ChapterWheel extends CustomPainter {
  final Palette c;
  final Color col;
  final int? n;
  _ChapterWheel(this.c, this.col, this.n);
  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.shortestSide / 2 - 1.5;
    final ink = Paint()
      ..color = c.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(o, r, Paint()..color = col);
    canvas.drawCircle(o, r, ink);
    // raios a cada 45°
    final spoke = Paint()
      ..color = c.paper.withValues(alpha: .8)
      ..strokeWidth = 2;
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4 + math.pi / 8;
      canvas.drawLine(o + Offset(math.cos(a), math.sin(a)) * (r * .55), o + Offset(math.cos(a), math.sin(a)) * (r - 3), spoke);
    }
    canvas.drawCircle(o, r * .52, Paint()..color = c.paper);
    canvas.drawCircle(o, r * .52, ink..strokeWidth = 1.5);
    final tp = TextPainter(
      text: TextSpan(text: n == null ? '★' : '$n', style: GameFonts.chakraPetch(fontSize: r * .7, fontWeight: FontWeight.w700, color: c.ink)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_ChapterWheel old) => old.c != c || old.col != col || old.n != n;
}

/// Medidor em forma de barra: a parte feita é madeira; o resto, tracejado.
class _RodGauge extends CustomPainter {
  final Palette c;
  final double f;
  _RodGauge(this.c, this.f);
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, x0 = 4.0, x1 = size.width - 4;
    final dash = Paint()
      ..color = c.muted.withValues(alpha: .6)
      ..strokeWidth = 1.5;
    for (var x = x0; x < x1; x += 7) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, x1), y), dash);
    }
    if (f > 0) {
      canvas.drawLine(
          Offset(x0, y),
          Offset(x0 + (x1 - x0) * f, y),
          Paint()
            ..color = c.rod
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round);
    }
    final ring = Paint()
      ..color = c.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final x in [x0, x1]) {
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = c.paper);
      canvas.drawCircle(Offset(x, y), 3, ring);
    }
  }

  @override
  bool shouldRepaint(_RodGauge old) => old.c != c || old.f != f;
}

/// Barra do progresso geral: um trecho de madeira por capítulo, ligados por juntas;
/// cada trecho se enche conforme as fases do capítulo são concluídas.
class _ChapterRod extends CustomPainter {
  final Palette c;
  final List<double> parts;
  _ChapterRod(this.c, this.parts);
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, x0 = 6.0, x1 = size.width - 6;
    final seg = (x1 - x0) / parts.length;
    final empty = Paint()
      ..color = c.line
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final wood = Paint()
      ..color = c.rod
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x0, y), Offset(x1, y), empty);
    for (var i = 0; i < parts.length; i++) {
      if (parts[i] > 0) canvas.drawLine(Offset(x0 + seg * i, y), Offset(x0 + seg * (i + parts[i]), y), wood);
    }
    final ring = Paint()
      ..color = c.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i <= parts.length; i++) {
      final o = Offset(x0 + seg * i, y);
      canvas.drawCircle(o, 4.5, Paint()..color = i > 0 && parts[i - 1] >= 1 ? c.zone : c.paper);
      canvas.drawCircle(o, 4.5, ring);
    }
  }

  @override
  bool shouldRepaint(_ChapterRod old) => old.c != c || old.parts.join() != parts.join();
}

/// Duas tiras de fita adesiva prendendo a ficha no caderno.
class _Tape extends CustomPainter {
  final Palette c;
  _Tape(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    final tape = Paint()..color = c.medal.withValues(alpha: .32);
    for (final (x, ang) in [(34.0, -.12), (size.width - 34, .1)]) {
      canvas.save();
      canvas.translate(x, 8);
      canvas.rotate(ang);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 58, height: 16), tape);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Tape old) => old.c != c;
}
