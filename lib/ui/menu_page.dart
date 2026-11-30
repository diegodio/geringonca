import 'dart:math' as math;

import 'package:flutter/material.dart' hide Ink;
import 'package:google_fonts/google_fonts.dart';

import '../core/i18n.dart';
import '../core/levels.dart';
import '../core/model.dart';
import '../core/version.dart';
import '../game/controller.dart';
import '../game/ink.dart';
import '../game/palette.dart';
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
import 'widgets.dart';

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

/// Grade que divide a largura em colunas iguais: 2 no celular, até 5 no computador.
Widget _grid(List<Widget Function(double)> cards, {double minW = 190, int maxCols = 5}) => LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final cols = ((box.maxWidth + gap) / (minW + gap)).floor().clamp(2, maxCols);
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final card in cards) card(w)]);
    });

int _targetCount(Level l) => [l.targets.t, l.targets.n, l.targets.c].where((v) => v != null).length;

/// Fundo comum das telas do menu: papel milimetrado, rolagem e largura máxima.
Widget _menuScaffold(Palette c, GameController g, Widget Function(BuildContext context) body) => Scaffold(
      backgroundColor: c.bg,
      body: Stack(children: [
        // o menu inteiro é uma folha do caderno de laboratório, em papel milimetrado
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GraphPaper(c)))),
        SafeArea(
          child: ListenableBuilder(
            listenable: g,
            builder: (context, _) => SingleChildScrollView(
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
                          style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 16, color: c.ink.withValues(alpha: .75)))),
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
                      _grid(minW: 150, maxCols: 4, [
                        (w) => _HomeCard(c: c, width: w, icon: Icons.grid_view_rounded, title: tr('Fases'), sub: tr('{d} de {n} concluídas', {'d': done, 'n': kBuiltin.length}),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LevelsPage(g: g)))),
                        if (g.account?.enabled ?? false)
                          (w) => _HomeCard(c: c, width: w, icon: Icons.public, title: tr('Comunidade'), sub: tr('Fases criadas pelos jogadores'),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CommunityPage(g: g)))),
                        (w) => _HomeCard(c: c, width: w, icon: Icons.architecture, title: tr('Criar fase'), sub: tr('Monte a sua no editor'), onTap: () => _play(context, g, g.newLevel)),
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
                                  style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.ink))),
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
                                style: withSymbols(GoogleFonts.ibmPlexMono(
                                    fontSize: 11.5, color: c.accent, decoration: TextDecoration.underline, decorationColor: c.accent))),
                          ),
                        ),
                        Text(versionLabel.substring('v$kAppVersion'.length), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11.5, color: c.muted))),
                      ]),
                      Text('© 2026 Aftershock Studios', textAlign: TextAlign.center, style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: c.muted))),
      ]);
    });
  }

  void _howTo(BuildContext context, Palette c) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: c.paper,
          title: Text(tr('Como jogar'), style: withSymbols(GoogleFonts.chakraPetch(fontWeight: FontWeight.w700, color: c.ink))),
          content: SingleChildScrollView(child: HowToPlay(c: c)),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('Fechar')))],
        ),
      );
}

/// As fases: uma prancha por capítulo, em ordem de dificuldade, e as fases próprias.
class LevelsPage extends StatelessWidget {
  final GameController g;
  const LevelsPage({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final ink = Ink(g, c, mono: withSymbols(GoogleFonts.ibmPlexMono()).fontFamily!, display: withSymbols(GoogleFonts.chakraPetch()).fontFamily!);
    return _menuScaffold(c, g, (context) {
      final pr = g.progress;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(tooltip: tr('Voltar'), icon: Icon(Icons.arrow_back, color: c.ink), onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 4),
          Text(tr('Fases'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink))),
        ]),
                      const SizedBox(height: 26),
                      // uma prancha por capítulo, em ordem de dificuldade
                      for (final (ci, (title, sub, count)) in kChapters.indexed) ...[
                        if (ci > 0) const SizedBox(height: 22),
                        Builder(builder: (context) {
                          final first = kChapters.take(ci).fold(0, (a, ch) => a + ch.$3);
                          final levels = kBuiltin.skip(first).take(count).toList();
                          final doneHere = levels.where((l) => pr.isDone(l.id!)).length;
                          return _Sheet(
                            c: c,
                            number: ci + 1,
                            title: tr(title),
                            sub: tr(sub),
                            done: doneHere,
                            count: count,
                            child: _grid([
                              for (final (i, lv) in levels.indexed)
                                (w) => _LevelCard(c: c, g: g, ink: ink, lv: lv, number: first + i + 1, width: w, onTap: () => _openLevel(context, g, lv)),
                            ]),
                          );
                        }),
                      ],
                      if (pr.custom.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        _Sheet(
                          c: c,
                          title: tr('Minhas fases'),
                          sub: tr('Criadas no editor ou recebidas por código. Estão sempre liberadas.'),
                          child: _grid([
                            for (final lv in pr.custom) (w) => _LevelCard(c: c, g: g, ink: ink, lv: lv, width: w, onTap: () => _openLevel(context, g, lv)),
                          ]),
                        ),
                      ],
      ]);
    });
  }
}

/// Fases da comunidade: publicadas pelos jogadores, para quem entrou na conta.
/// Em ordem de joinhas ou das mais recentes; tocar abre a fase para jogar.
class CommunityPage extends StatefulWidget {
  final GameController g;
  const CommunityPage({super.key, required this.g});
  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  GameController get g => widget.g;
  bool _recent = false, _loading = false, _loaded = false;
  List<CommunityLevel> _levels = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = g.account;
    if (a == null || !a.signedIn) return;
    setState(() => _loading = true);
    final r = await a.community(recent: _recent);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loaded = true;
      _levels = r.levels;
      _error = r.error;
    });
  }

  Future<void> _like(CommunityLevel lv) async {
    final a = g.account!, on = !a.liked.contains(lv.id);
    final err = await a.like(lv.id, on);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(err))));
      return;
    }
    // atualiza a contagem na hora, sem recarregar a lista
    setState(() => _levels = [
          for (final l in _levels) l.id == lv.id ? (id: l.id, name: l.name, author: l.author, likes: l.likes + (on ? 1 : -1), data: l.data) : l,
        ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final ink = Ink(g, c, mono: withSymbols(GoogleFonts.ibmPlexMono()).fontFamily!, display: withSymbols(GoogleFonts.chakraPetch()).fontFamily!);
    final text = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, color: c.ink));
    return _menuScaffold(c, g, (context) {
      final a = g.account;
      final signedIn = a?.signedIn ?? false;
      // entrou agora pela folha da conta: carrega a lista
      if (signedIn && !_loaded && !_loading) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(tooltip: tr('Voltar'), icon: Icon(Icons.arrow_back, color: c.ink), onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 4),
          Expanded(child: Text(tr('Comunidade'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink)))),
          if (signedIn) IconButton(tooltip: tr('Atualizar'), icon: Icon(Icons.refresh, color: c.muted), onPressed: _loading ? null : _load),
        ]),
        const SizedBox(height: 6),
        Text(tr('Fases criadas pelos jogadores. Para publicar a sua, vença-a uma vez e use o menu ⋮ dela: "Publicar na comunidade".'),
            style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted))),
        const SizedBox(height: 14),
        if (!signedIn) ...[
          Text(tr('Entre na sua conta para jogar as fases da comunidade e dar joinha.'), style: text),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: TB(c: c, primary: true, label: 'Entrar', onTap: () => showAccountSheet(context, g))),
        ] else ...[
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.thumb_up_outlined, size: 18), label: Text(tr('Mais joinhas'))),
              ButtonSegment(value: true, icon: const Icon(Icons.schedule, size: 18), label: Text(tr('Recentes'))),
            ],
            selected: {_recent},
            onSelectionChanged: _loading
                ? null
                : (v) {
                    _recent = v.first;
                    _load();
                  },
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goal))),
          if (!_loading && _error == null && _levels.isEmpty) Text(tr('Ainda não há fases publicadas. Seja a primeira pessoa a publicar!'), style: text),
          _grid([
            for (final lv in _levels)
              (w) => _CommunityCard(
                    c: c,
                    ink: ink,
                    lv: lv,
                    width: w,
                    liked: a!.liked.contains(lv.id),
                    done: g.progress.isDone('p${lv.id}'),
                    onLike: () => _like(lv),
                    onTap: () => _play(context, g, () => g.playCommunity(lv)),
                  ),
          ]),
        ],
      ]);
    });
  }
}

/// Cartão de uma fase da comunidade: miniatura, nome, autor e joinhas.
class _CommunityCard extends StatelessWidget {
  final Palette c;
  final Ink ink;
  final CommunityLevel lv;
  final double width;
  final bool liked, done;
  final VoidCallback onLike, onTap;
  const _CommunityCard(
      {required this.c, required this.ink, required this.lv, required this.width, required this.liked, required this.done, required this.onLike, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final level = Level.fromJson(lv.data);
    return SizedBox(
      width: width,
      child: Material(
        color: c.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: c.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Stack(children: [
              LevelThumb(lv: level, ink: ink),
              if (done) Positioned(right: 6, top: 5, child: Transform.rotate(angle: -.18, child: _Stamp(c: c, text: tr('OK')))),
            ]),
            Container(height: 1, color: c.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 6, 2, 4),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(lv.name.isEmpty ? tr('Sem nome') : lv.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink))),
                    Text(tr('por {a}', {'a': lv.author.isEmpty ? tr('Anônimo') : lv.author}),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: c.muted))),
                  ]),
                ),
                // joinha: o polegar e a contagem
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onLike,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined, size: 18, color: liked ? c.accent : c.muted),
                      const SizedBox(width: 4),
                      Text('${lv.likes}', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: liked ? c.accent : c.muted))),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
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
  Widget build(BuildContext context) => SizedBox(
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
                Text(title, style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink))),
                const SizedBox(height: 2),
                Text(sub, maxLines: 2, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, color: c.muted))),
              ]),
            ),
          ),
        ),
      );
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
                        style: withSymbols(GoogleFonts.chakraPetch(fontSize: 15, height: 1.1, fontWeight: FontWeight.w700, color: c.paper))),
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
                    style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: open ? c.ink : c.muted))),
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
                        Text('${pr.badgesOf(id).length}', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: c.zone))),
                      ]),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: current ? c.ink : c.muted))),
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
        child: Text(text, style: withSymbols(GoogleFonts.chakraPetch(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: c.zone))),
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
                Text(tr('CAPÍTULO {n}', {'n': number}), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1.2, color: c.muted))),
              Text(title, style: withSymbols(GoogleFonts.chakraPetch(fontSize: 22, height: 1.1, fontWeight: FontWeight.w700, color: c.ink))),
              const SizedBox(height: 2),
              Text(sub, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted))),
            ]),
          ),
          if (count > 0) ...[
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$done/$count', style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: done == count ? c.zone : c.ink))),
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
    TextStyle big(Color col) => withSymbols(GoogleFonts.chakraPetch(fontSize: 24, height: 1, fontWeight: FontWeight.w700, color: col));
    final small = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11.5, color: c.muted));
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
                  Text(tr('FICHA DE PROGRESSO'), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1.2, color: c.muted))),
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
      text: TextSpan(text: n == null ? '★' : '$n', style: withSymbols(GoogleFonts.chakraPetch(fontSize: r * .7, fontWeight: FontWeight.w700, color: c.ink))),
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
