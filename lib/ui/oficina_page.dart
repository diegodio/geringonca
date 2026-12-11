part of 'menu_page.dart';

/// Confirma antes de tirar uma fase da comunidade.
Future<bool> confirmUnpublish(BuildContext context, Palette c) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.paper,
        title: Text(tr('Tirar da comunidade?')),
        content: Text(
          tr(
            'A fase some da comunidade e do seu perfil, e ninguém mais consegue jogá-la pelo link. Ela continua na sua Oficina, e você pode publicar de novo quando quiser.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancelar'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('Tirar da comunidade'))),
        ],
      ),
    ) ??
    false;

/// Oficina: as fases que a pessoa criou (ou recebeu por código). Só ela vê;
/// daqui joga, edita, publica na comunidade ou tira de lá.
class OficinaPage extends StatelessWidget {
  final GameController g;
  const OficinaPage({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final ink = Ink(g, c, mono: withSymbols(GoogleFonts.ibmPlexMono()).fontFamily!, display: withSymbols(GoogleFonts.chakraPetch()).fontFamily!);
    return _menuList(c, g, (context) {
      final mine = g.progress.custom;
      final small = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.muted));
      return [
        Row(
          children: [
            IconButton(
              tooltip: tr('Voltar'),
              icon: Icon(Icons.arrow_back, color: c.ink),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Text(
              tr('Oficina'),
              style: withSymbols(GoogleFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink)),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
          child: Text(tr('As fases que você criou ou recebeu por código. Só você vê; elas só vão para a comunidade se você publicar.'), style: small),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TB(
            c: c,
            primary: true,
            icon: Icons.add_box_outlined,
            label: 'Criar fase nova',
            onTap: () => _play(context, g, () {
              g.newLevel();
              g.editFromMenu = true;
            }),
          ),
        ),
        const SizedBox(height: 16),
        if (mine.isEmpty)
          Text(tr('Nenhuma fase ainda. Crie a primeira no editor.'), style: small)
        else
          _grid(minW: 230, maxCols: 4, [for (final lv in mine) (w) => _OficinaCard(c: c, g: g, ink: ink, lv: lv, width: w)]),
      ];
    });
  }
}

/// Cartão de uma fase da Oficina: miniatura, nome, situação e as ações.
class _OficinaCard extends StatelessWidget {
  final Palette c;
  final GameController g;
  final Ink ink;
  final Level lv;
  final double width;
  const _OficinaCard({required this.c, required this.g, required this.ink, required this.lv, required this.width});

  Future<void> _togglePublish(BuildContext context) async {
    final a = g.account, id = lv.id!;
    void say(String s) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s)));
    if (a == null) return;
    if (!a.signedIn) {
      say(tr('Entre na sua conta para publicar.'));
      return showAccountSheet(context, g);
    }
    final on = !g.progress.isPublished(id);
    if (on && !lv.verified) return say(tr('Vença a sua fase uma vez, do jeito que ela está, antes de publicar.'));
    if (!on && !await confirmUnpublish(context, c)) return;
    final err = await a.publish(id, on);
    if (err == null) g.track(on ? 'publicar' : 'despublicar');
    if (!context.mounted) return;
    say(
      err != null
          ? tr(err)
          : on
          ? tr('Fase publicada! Ela aparece na comunidade e no seu perfil, para qualquer um jogar.')
          : tr('A fase saiu da comunidade.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = lv.id!, pr = g.progress;
    final published = pr.isPublished(id);
    final online = g.account?.enabled ?? false;
    final (icon, status, color) = published
        ? (Icons.public, tr('Na comunidade'), c.zone)
        : lv.verified
        ? (Icons.lock_outline, tr('Só sua'), c.muted)
        : (Icons.help_outline, tr('Só sua · ainda não vencida'), c.muted);
    return SizedBox(
      width: width,
      child: Material(
        color: c.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => _play(context, g, () => g.chooseLevel(id)),
              child: LevelThumb(lv: lv, ink: ink),
            ),
            Container(height: 1, color: c.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lv.name.isEmpty ? tr('Sem nome') : lv.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(icon, size: 15, color: color),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11.5, color: color)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      TB(c: c, small: true, primary: true, icon: Icons.play_arrow, label: 'Jogar', onTap: () => _play(context, g, () => g.chooseLevel(id))),
                      TB(
                        c: c,
                        small: true,
                        icon: Icons.edit_outlined,
                        label: 'Editar',
                        onTap: () => _play(context, g, () {
                          g.chooseLevel(id);
                          g.editCurrent();
                          g.editFromMenu = true;
                        }),
                      ),
                      if (online)
                        TB(
                          c: c,
                          small: true,
                          icon: published ? Icons.public_off_outlined : Icons.public,
                          label: published ? 'Tirar da comunidade' : 'Publicar',
                          onTap: () => _togglePublish(context),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
