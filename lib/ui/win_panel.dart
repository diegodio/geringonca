import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/i18n.dart';
import '../game/controller.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import 'seals.dart';
import 'widgets.dart';

/// Tela de vitória: resultado, medalhas com o quanto faltou, desafios extras e
/// o que fazer em seguida. Aparece no lugar do dock, embaixo da bancada.
class WinPanel extends StatelessWidget {
  final GameController g;
  final Palette c;
  final VoidCallback onMenu;

  /// Compartilha o replay desta vitória (nulo: sem o botão).
  final VoidCallback? onShareReplay;

  /// Fase própria vencida: publicar na comunidade (nulo: sem o botão).
  final VoidCallback? onPublish;

  /// Fase da comunidade: ver as soluções dos outros (nulo: sem o botão).
  final VoidCallback? onSolutions;

  /// Fase pronta ou desafio do dia: abre o ranking.
  final VoidCallback? onRanking;

  /// Sem conta, depois da última fase aberta: entrar na conta para continuar.
  final VoidCallback? onSignIn;

  /// "Bata meu tempo": manda um link de desafio com o tempo da pessoa (nulo: sem o botão).
  final VoidCallback? onChallenge;

  /// Imagem da vitória para compartilhar (nulo: sem o botão).
  final VoidCallback? onWinImage;

  /// Entrar na conta (o resultado de um desafio só vai para o ranking com conta).
  final VoidCallback? onAccount;
  const WinPanel(
      {super.key,
      required this.g,
      required this.c,
      required this.onMenu,
      this.onShareReplay,
      this.onPublish,
      this.onSolutions,
      this.onRanking,
      this.onSignIn,
      this.onChallenge,
      this.onWinImage,
      this.onAccount});

  @override
  Widget build(BuildContext context) {
    final i = g.winInfo!;
    final rows = <Widget>[];
    if (!i.replay) {
      void row(String name, bool have, double? goal, double got, String unit, {int d = 0}) {
        if (goal == null) return;
        String f(double v) => d == 0 ? v.round().toString() : fmt(v, d);
        final ok = got <= goal + 1e-9;
        String v(double x) => '${unit == '\$' ? '\$' : ''}${f(x)}${unit == 's' ? ' s' : ''}';
        final detail = ok ? tr('meta ≤ {v}', {'v': v(goal)}) : tr('faltou {v}', {'v': v(got - goal)});
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Icon(have ? Icons.star : Icons.star_border, size: 18, color: have ? c.medal : c.muted),
            const SizedBox(width: 8),
            SizedBox(width: 64, child: Text(tr(name), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink)))),
            Text('${unit == '\$' ? '\$' : ''}${f(got)}${unit == 's' ? ' s' : ''}', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 13, color: c.ink))),
            const SizedBox(width: 8),
            Expanded(
              // no painel estreito (celular deitado) quebra a linha em vez de cortar o número
              child: Text(detail, style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12, color: ok ? c.zone : c.goal))),
            ),
          ]),
        ));
      }

      row('Tempo', i.m['t'] == true, i.tg.t, i.t, 's', d: 2);
      row('Peças', i.m['n'] == true, i.tg.n?.toDouble(), i.n.toDouble(), '');
      row('Custo', i.m['c'] == true, i.tg.c?.toDouble(), i.c.toDouble(), '\$');
    }

    return Panel(c: c, accent: true, children: [
      Row(children: [
        Icon(Icons.emoji_events_outlined, color: c.goal, size: 26),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(i.replay ? 'Replay concluído' : 'Fase concluída!'),
                style: withSymbols(GoogleFonts.chakraPetch(fontSize: 22, fontWeight: FontWeight.w700, color: c.goalText))),
            Text('${fmt(i.t)} s · ${trN(i.n, '1 peça', '{n} peças')} · \$${i.c}', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: c.muted))),
          ]),
        ),
      ]),
      if (rows.isNotEmpty) Column(children: rows),
      if (i.badges.isNotEmpty)
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          label(c, 'Desafios'),
          for (final b in kChallenges.where((b) => i.badges.contains(b.$1)))
            Tooltip(
              message: b.$3,
              child: Chip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(Icons.verified_outlined, size: 16, color: c.zone),
                label: Text(i.freshBadges.contains(b.$1) ? tr('{c} · novo!', {'c': tr(b.$2)}) : tr(b.$2),
                    style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, color: c.ink))),
                backgroundColor: c.bg,
                side: BorderSide(color: c.line),
              ),
            ),
        ]),
      if (i.unlocked != null)
        Row(children: [
          Icon(Icons.lock_open, size: 18, color: c.zone),
          const SizedBox(width: 6),
          Text(tr('Fase liberada: {lv}', {'lv': tr(i.unlocked!)}), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w600, color: c.zoneText))),
        ]),
      if (!i.replay && !g.watching && !g.testing && g.activeChallenge != null) _challengePanel(i),
      if (_choice(i) case final ch?) _choicePanel(ch),
      if (_canSeal(i)) _sealPanel(context),
      if (onSignIn != null && !i.replay && !g.watching) _signInPanel(),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (i.next != null && !i.replay) TB(c: c, primary: true, icon: Icons.arrow_forward, label: 'Próxima fase', onTap: g.goNext),
        TB(c: c, icon: Icons.replay, label: i.replay ? 'Ver de novo' : 'Tentar de novo', onTap: g.retry),
        if (!g.watching) TB(c: c, icon: Icons.build_outlined, label: 'Melhorar', onTap: g.improve),
        if (onChallenge != null && !i.replay && !g.testing) TB(c: c, icon: Icons.sports_score, label: 'Bata meu tempo', tooltip: 'Mandar um link para alguém tentar bater o seu tempo nesta fase', onTap: onChallenge),
        if (onWinImage != null && !i.replay && !g.testing) TB(c: c, icon: Icons.image_outlined, label: 'Imagem da vitória', tooltip: 'Uma imagem com a fase, o seu tempo e as medalhas, para postar', onTap: onWinImage),
        if (onShareReplay != null && !i.replay && !g.testing) TB(c: c, icon: Icons.movie_outlined, label: 'Compartilhar replay', onTap: onShareReplay),
        // fase da comunidade: o joinha fica à mão logo depois de vencer
        if (g.communityId != null && !i.replay)
          TB(
              c: c,
              icon: g.account!.liked.contains(g.communityId) ? Icons.thumb_up : Icons.thumb_up_outlined,
              label: g.account!.liked.contains(g.communityId) ? 'Joinha dado' : 'Dar joinha',
              pressed: g.account!.liked.contains(g.communityId),
              onTap: () => g.account!.like(g.communityId!, !g.account!.liked.contains(g.communityId))),
        if (onSolutions != null && !i.replay) TB(c: c, icon: Icons.format_list_numbered, label: 'Ver soluções', onTap: onSolutions),
        if (onRanking != null && !i.replay) TB(c: c, icon: Icons.leaderboard_outlined, label: 'Ranking', onTap: onRanking),
        if (onPublish != null && !i.replay) TB(c: c, icon: Icons.public, label: 'Publicar na comunidade', onTap: onPublish),
        if (g.watching)
          TB(c: c, icon: Icons.logout, label: 'Sair do replay', onTap: g.endWatch)
        else
          TB(c: c, icon: g.testing ? Icons.edit_outlined : Icons.grid_view, label: g.testing ? 'Voltar ao editor' : 'Menu', onTap: onMenu),
      ]),
    ]);
  }

  /// Fim das fases sem conta: convida a entrar para continuar (o progresso vai junto).
  Widget _signInPanel() {
    final n = g.nextNeedsAccount;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.accent, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(tr('Para continuar jogando, entre na sua conta'),
            style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink))),
        const SizedBox(height: 2),
        Text(
            tr('Sem conta, o jogo vai até a fase {n}. Com a conta (é grátis), você joga todas as fases, a partir de "{lv}", e o seu progresso vai junto.',
                {'n': kGuestLevels, 'lv': n == null ? '' : tr(n.name)}),
            style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted))),
        const SizedBox(height: 8),
        TB(c: c, primary: true, icon: Icons.login, label: 'Entrar na conta', onTap: onSignIn),
      ]),
    );
  }

  /// Fase da comunidade vencida com a conta, de outra pessoa: dá para marcar selos.
  bool _canSeal(WinInfo i) {
    final a = g.account, lv = g.community;
    return !i.replay && !g.watching && g.communityId != null && lv != null && lv.id == g.communityId && a != null && a.signedIn && lv.author.id != a.me?.id;
  }

  /// Selos: o que a pessoa achou da fase, logo depois de vencer.
  Widget _sealPanel(BuildContext context) {
    final a = g.account!, lv = g.community!;
    return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      label(c, 'Selos'),
      SealBar(
        c: c,
        counts: a.sealsOf(lv),
        mine: a.sealed[lv.id] ?? const {},
        onToggle: (s, on) async {
          final err = await a.seal(lv.id, s, on);
          if (err != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(err))));
        },
      ),
    ]);
  }

  /// Resultado do desafio aceito: bateu ou quanto faltou.
  Widget _challengePanel(WinInfo i) {
    final ch = g.activeChallenge!;
    final won = i.t < ch.t;
    final who = ch.by.isEmpty ? tr('quem desafiou') : ch.by;
    final signedIn = g.account?.signedIn == true;
    final txt = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: won ? c.zone : c.line, width: won ? 1.5 : 1)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.sports_score, size: 20, color: won ? c.zone : c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                won
                    ? tr('Você bateu o tempo de {p}: {t} s contra {m} s!', {'p': who, 't': fmt(i.t), 'm': fmt(ch.t)})
                    : tr('Faltou {d} s para bater o tempo de {p} ({m} s).', {'d': fmt(i.t - ch.t), 'p': who, 'm': fmt(ch.t)}),
                style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w700, color: won ? c.zoneText : c.ink))),
          ),
        ]),
        if (won && ch.by.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
              signedIn
                  ? tr('Com a sua conta, o seu tempo vai para o ranking e {p} recebe um aviso.', {'p': ch.by})
                  : tr('Entre na sua conta para o seu tempo ir para o ranking e {p} receber um aviso.', {'p': ch.by}),
              style: txt),
          if (!signedIn && onAccount != null) ...[
            const SizedBox(height: 8),
            TB(c: c, small: true, icon: Icons.login, label: 'Entrar na conta', onTap: onAccount),
          ],
        ],
        if (won) ...[
          const SizedBox(height: 2),
          Text(tr('Desafie de volta: toque em "Bata meu tempo".'), style: txt),
        ],
      ]),
    );
  }

  /// A oferta de "Usar como minha solução", só para esta vitória numa fase da comunidade.
  SolutionChoice? _choice(WinInfo i) {
    final ch = g.solutionChoice;
    return ch != null && !i.replay && ch.levelId == g.communityId && ch.t == i.t ? ch : null;
  }

  /// A vitória não entrou na lista de soluções porque a guardada é melhor:
  /// mostra os números dela e deixa trocar mesmo assim.
  Widget _choicePanel(SolutionChoice ch) {
    final cur = ch.current;
    final txt = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.ink));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(tr('Esta vitória não entrou na lista de soluções: a sua solução guardada é melhor.'), style: txt),
        const SizedBox(height: 2),
        Text(
            trN(cur.n, 'A sua solução guardada: {t} s, custo \${c}, 1 peça.', 'A sua solução guardada: {t} s, custo \${c}, {n} peças.',
                {'t': fmt(cur.t), 'c': cur.c}),
            style: txt.copyWith(color: c.muted)),
        const SizedBox(height: 8),
        TB(c: c, small: true, icon: Icons.swap_horiz, label: 'Usar como minha solução', tooltip: 'Trocar a solução guardada por esta, mesmo que fique mais abaixo na lista', onTap: g.useThisSolution),
      ]),
    );
  }
}
