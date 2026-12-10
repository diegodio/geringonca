part of 'menu_page.dart';

// Comunidade: fases publicadas pelos jogadores, abertas a qualquer um (sem
// conta também). Cada fase mostra quem criou (apelido#código, que leva ao
// perfil público) e as soluções de quem venceu, as melhores primeiro.

/// Abre o perfil público de alguém pelo código.
Future<void> openProfile(BuildContext context, GameController g, String tag) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfilePage(g: g, tag: tag)));

/// Link do perfil público (quem abre vê as fases publicadas da pessoa).
String profileLink(String tag) => '${pageUrl()}#u=$tag';

/// Link de uma fase da comunidade pelo código (abre a página da fase).
String levelLink(String code) => '${pageUrl()}#f=$code';

/// Abre a página de uma fase da comunidade pelo código (link #f=código).
Future<void> openLevelByCode(BuildContext context, GameController g, String code) async {
  final a = g.account;
  if (a == null) return;
  final r = await a.levelByCode(code);
  if (!context.mounted) return;
  final lv = r.level;
  if (lv == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(r.error ?? 'Fase não encontrada. Ela pode ter saído da comunidade.'))));
    return;
  }
  await showCommunityLevel(context, g, lv);
}

Ink _inkOf(GameController g, Palette c) =>
    Ink(g, c, mono: withSymbols(GoogleFonts.ibmPlexMono()).fontFamily!, display: withSymbols(GoogleFonts.chakraPetch()).fontFamily!);

/// Joinha numa fase da comunidade; sem conta, abre a conta. Devolve a fase com a contagem nova.
Future<CommunityLevel?> _toggleLike(BuildContext context, GameController g, CommunityLevel lv) async {
  final a = g.account;
  if (a == null) return null;
  if (!a.signedIn) {
    await showAccountSheet(context, g);
    return null;
  }
  final on = !a.liked.contains(lv.id);
  final err = await a.like(lv.id, on);
  if (!context.mounted) return null;
  if (err != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(err))));
    return null;
  }
  return withLikes(lv, a.likesOf(lv));
}

/// Lista de fases da comunidade (página da comunidade e perfil).
class CommunityPage extends StatefulWidget {
  final GameController g;
  const CommunityPage({super.key, required this.g});
  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

/// Filtros da comunidade (sobre a lista que veio do servidor).
enum _CommunityFilter { all, todo, done, unsolved }

class _CommunityPageState extends State<CommunityPage> {
  GameController get g => widget.g;
  bool _recent = false, _loading = false;
  List<CommunityLevel> _levels = [];
  String? _error;
  final _search = TextEditingController();
  Timer? _typing;
  _CommunityFilter _filter = _CommunityFilter.all;
  int _ask = 0; // só a última busca conta (as respostas podem chegar fora de ordem)

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Busca pelo nome no servidor, esperando a pessoa parar de digitar.
  void _searchChanged(String _) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 400), _load);
  }

  bool _shows(CommunityLevel lv) {
    final done = g.progress.isDone('p${lv.id}');
    return switch (_filter) {
      _CommunityFilter.all => true,
      _CommunityFilter.todo => !done,
      _CommunityFilter.done => done,
      _CommunityFilter.unsolved => lv.solutions == 0,
    };
  }

  Future<void> _load() async {
    final a = g.account;
    if (a == null) return;
    final ask = ++_ask;
    setState(() => _loading = true);
    final r = await a.community(recent: _recent, search: _search.text);
    if (!mounted || ask != _ask) return;
    setState(() {
      _loading = false;
      _levels = r.levels;
      _error = r.error;
    });
  }

  void _replace(CommunityLevel lv) => setState(() => _levels = [for (final l in _levels) l.id == lv.id ? lv : l]);

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final ink = _inkOf(g, c);
    final text = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, color: c.ink));
    return _menuScaffold(c, g, (context) {
      final me = g.account?.me;
      final shown = _levels.where(_shows).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(tooltip: tr('Voltar'), icon: Icon(Icons.arrow_back, color: c.ink), onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 4),
          Expanded(child: Text(tr('Comunidade'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink)))),
          if (me != null && me.tag.isNotEmpty)
            IconButton(tooltip: tr('Meu perfil'), icon: Icon(Icons.person_outline, color: c.muted), onPressed: () => openProfile(context, g, me.tag)),
          IconButton(tooltip: tr('Atualizar'), icon: Icon(Icons.refresh, color: c.muted), onPressed: _loading ? null : _load),
        ]),
        const SizedBox(height: 6),
        Text(tr('Fases criadas pelos jogadores, com as soluções de quem já venceu. Para publicar a sua, vença-a uma vez e use o menu ⋮ dela: "Publicar na comunidade".'),
            style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted))),
        const SizedBox(height: 14),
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
        _SearchFilters<_CommunityFilter>(
          c: c,
          ctl: _search,
          hint: 'Procurar fase pelo nome',
          onSearch: _searchChanged,
          filters: const [
            (_CommunityFilter.all, 'Todas'),
            (_CommunityFilter.todo, 'A vencer'),
            (_CommunityFilter.done, 'Vencidas'),
            (_CommunityFilter.unsolved, 'Sem soluções ainda'),
          ],
          filter: _filter,
          onFilter: (f) => setState(() => _filter = f),
        ),
        const SizedBox(height: 12),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goal))),
        if (!_loading && _error == null && shown.isEmpty)
          Text(
            tr(_levels.isEmpty && _search.text.trim().isEmpty ? 'Ainda não há fases publicadas. Seja a primeira pessoa a publicar!' : 'Nenhuma fase encontrada.'),
            style: text,
          ),
        _CommunityGrid(g: g, c: c, ink: ink, levels: shown, onChanged: _replace),
      ]);
    });
  }
}

/// Grade de cartões de fases da comunidade; tocar abre a folha da fase.
class _CommunityGrid extends StatelessWidget {
  final GameController g;
  final Palette c;
  final Ink ink;
  final List<CommunityLevel> levels;
  final ValueChanged<CommunityLevel> onChanged;

  /// No perfil, o autor é o dono da página: o cartão não leva a ele de novo.
  final bool showAuthor;
  const _CommunityGrid({required this.g, required this.c, required this.ink, required this.levels, required this.onChanged, this.showAuthor = true});

  @override
  Widget build(BuildContext context) => _grid([
        for (final lv in levels)
          (w) => _CommunityCard(
                c: c,
                ink: ink,
                lv: lv,
                width: w,
                liked: g.account?.liked.contains(lv.id) ?? false,
                likes: g.account?.likesOf(lv) ?? lv.likes,
                done: g.progress.isDone('p${lv.id}'),
                showAuthor: showAuthor,
                onAuthor: () => openProfile(context, g, lv.author.tag),
                onLike: () async {
                  final n = await _toggleLike(context, g, lv);
                  if (n != null) onChanged(n);
                },
                onTap: () async {
                  final n = await showCommunityLevel(context, g, lv);
                  if (n != null) onChanged(n);
                },
              ),
      ]);
}

/// Cartão de uma fase da comunidade: miniatura, nome, autor, joinhas e soluções.
class _CommunityCard extends StatelessWidget {
  final Palette c;
  final Ink ink;
  final CommunityLevel lv;
  final double width;
  final bool liked, done, showAuthor;
  final int likes;
  final VoidCallback onLike, onTap, onAuthor;
  const _CommunityCard({
    required this.likes,
    required this.c,
    required this.ink,
    required this.lv,
    required this.width,
    required this.liked,
    required this.done,
    required this.showAuthor,
    required this.onLike,
    required this.onTap,
    required this.onAuthor,
  });

  @override
  Widget build(BuildContext context) {
    final level = Level.fromJson(lv.data);
    final small = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: c.muted));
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
                    if (showAuthor)
                      InkWell(
                        onTap: lv.author.tag.isEmpty ? null : onAuthor,
                        child: Text(tr('por {a}', {'a': handleOf(lv.author)}), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                      )
                    // no perfil (sem o autor, que é o dono da página), o código da fase
                    else if (lv.code.isNotEmpty)
                      Text('#${lv.code}', maxLines: 1, style: small),
                    Text(trN(lv.solutions, '1 solução', '{n} soluções'), maxLines: 1, style: small),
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
                      Text('$likes', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: liked ? c.accent : c.muted))),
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

/// Folha de uma fase da comunidade: quem criou, jogar, joinha e as soluções
/// (as melhores primeiro), cada uma para assistir. [inGame]: aberta da bancada,
/// com a fase já aberta (sem o botão Jogar). Devolve a fase se o joinha mudou.
Future<CommunityLevel?> showCommunityLevel(BuildContext context, GameController g, CommunityLevel lv, {bool inGame = false}) {
  final c = Palette.of(context);
  return showModalBottomSheet<CommunityLevel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.paper,
    showDragHandle: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .86,
      child: _LevelSheet(g: g, c: c, lv: lv, inGame: inGame, outer: context),
    ),
  );
}

class _LevelSheet extends StatefulWidget {
  final GameController g;
  final Palette c;
  final CommunityLevel lv;
  final bool inGame;

  /// Contexto de quem abriu a folha (para abrir a bancada ou o perfil depois de fechar).
  final BuildContext outer;
  const _LevelSheet({required this.g, required this.c, required this.lv, required this.inGame, required this.outer});
  @override
  State<_LevelSheet> createState() => _LevelSheetState();
}

class _LevelSheetState extends State<_LevelSheet> {
  GameController get g => widget.g;
  Palette get c => widget.c;
  late CommunityLevel lv = widget.lv;
  bool _changed = false, _loading = true;
  List<Solution> _list = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await g.account?.solutions(lv.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _list = r?.list ?? [];
      _error = r?.error;
    });
  }

  void _close() => Navigator.of(context).pop(_changed ? lv : null);

  void _playLevel() {
    _close();
    final outer = widget.outer;
    if (outer.mounted) _play(outer, g, () => g.playCommunity(lv));
  }

  void _watch(Solution s) {
    _close();
    final outer = widget.outer;
    if (widget.inGame) return g.watchSolution(lv, s);
    if (outer.mounted) _play(outer, g, () => g.watchSolution(lv, s));
  }

  void _author() => _openAuthor(lv.author);

  /// Fecha a folha e abre o perfil de alguém (quem criou a fase ou fez uma solução).
  void _openAuthor(PublicProfile p) {
    _close();
    final outer = widget.outer;
    if (outer.mounted && p.tag.isNotEmpty) openProfile(outer, g, p.tag);
  }

  Future<void> _shareLevel() async {
    final url = levelLink(lv.code);
    if (await systemShare(url, lv.name.isEmpty ? tr('Sem nome') : lv.name)) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Link da fase copiado.'))));
  }

  @override
  Widget build(BuildContext context) {
    final ink = _inkOf(g, c);
    final liked = g.account?.liked.contains(lv.id) ?? false;
    final muted = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(borderRadius: BorderRadius.circular(6), child: LevelThumb(lv: Level.fromJson(lv.data), ink: ink)),
              const SizedBox(height: 10),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: lv.name.isEmpty ? tr('Sem nome') : lv.name),
                  if (lv.code.isNotEmpty) TextSpan(text: ' #${lv.code}', style: TextStyle(color: c.muted, fontWeight: FontWeight.w400)),
                ]),
                style: withSymbols(GoogleFonts.chakraPetch(fontSize: 22, fontWeight: FontWeight.w700, color: c.ink)),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: lv.author.tag.isEmpty ? null : _author,
                  icon: const Icon(Icons.person_outline, size: 18),
                  label: Text(tr('por {a}', {'a': handleOf(lv.author)})),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (!widget.inGame) TB(c: c, primary: true, icon: Icons.play_arrow, label: 'Jogar', onTap: _playLevel),
                TB(
                  c: c,
                  icon: liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                  label: '${g.account?.likesOf(lv) ?? lv.likes}',
                  tooltip: tr(liked ? 'Tirar o joinha' : 'Dar joinha'),
                  pressed: liked,
                  onTap: () async {
                    final n = await _toggleLike(context, g, lv);
                    if (n != null && mounted) {
                      setState(() {
                        lv = n;
                        _changed = true;
                      });
                    }
                  },
                ),
                if (lv.code.isNotEmpty) TB(c: c, icon: Icons.ios_share, label: 'Compartilhar fase', onTap: _shareLevel),
              ]),
              const SizedBox(height: 18),
              Text(tr('Soluções'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink))),
              Text(tr('As melhores primeiro: menor tempo, depois menor custo e menos peças. Vença a fase com a conta para a sua entrar aqui.'), style: muted),
              const SizedBox(height: 8),
              if (_loading) const LinearProgressIndicator(),
              if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goal))),
              if (!_loading && _error == null && _list.isEmpty) Text(tr('Ninguém venceu esta fase ainda.'), style: muted),
              for (final (i, s) in _list.indexed) _SolutionRow(
                  c: c,
                  rank: i + 1,
                  s: s,
                  mine: s.author.id == g.account?.me?.id,
                  onWatch: () => _watch(s),
                  onAuthor: s.author.tag.isEmpty ? null : () => _openAuthor(s.author),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Uma linha da lista de soluções: posição, quem, tempo, peças e custo, e Assistir.
class _SolutionRow extends StatelessWidget {
  final Palette c;
  final int rank;
  final Solution s;
  final bool mine;
  final VoidCallback onWatch;

  /// Tocar no nome abre o perfil de quem fez a solução.
  final VoidCallback? onAuthor;
  const _SolutionRow({required this.c, required this.rank, required this.s, required this.mine, required this.onWatch, this.onAuthor});

  @override
  Widget build(BuildContext context) {
    final mono = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12, color: c.muted));
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: mine ? c.accent : c.line),
      ),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: Text('$rank', style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: rank <= 3 ? c.accent : c.muted))),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InkWell(
              onTap: onAuthor,
              child: Text(handleOf(s.author),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: withSymbols(GoogleFonts.ibmPlexSans(
                      fontSize: 14, fontWeight: FontWeight.w600, color: onAuthor == null ? c.ink : c.accent, decoration: onAuthor == null ? null : TextDecoration.underline, decorationColor: c.accent))),
            ),
            Text('${fmt(s.t)} s · ${trN(s.n, '1 peça', '{n} peças')} · \$${s.c}', style: mono),
          ]),
        ),
        TB(c: c, small: true, icon: Icons.play_circle_outline, label: 'Assistir', onTap: onWatch),
      ]),
    );
  }
}

/// Perfil público: apelido#código e as fases publicadas da pessoa. Aberto a
/// qualquer um, pelo nome do autor numa fase ou por link (#u=código).
class ProfilePage extends StatefulWidget {
  final GameController g;
  final String tag;
  const ProfilePage({super.key, required this.g, required this.tag});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  GameController get g => widget.g;
  bool _loading = true;
  PublicProfile? _p;
  List<CommunityLevel> _levels = [];
  String? _error;
  ProfileStats? _stats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = g.account;
    if (a == null) return setState(() => _loading = false);
    setState(() => _loading = true);
    final r = await a.profile(widget.tag);
    final p = r.data?.profile;
    final stats = p == null ? null : await a.achievements(p.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _p = p;
      _levels = r.data?.levels ?? [];
      _error = r.error;
      _stats = stats;
    });
  }

  Future<void> _share(BuildContext context, PublicProfile p) async {
    final url = profileLink(p.tag);
    if (await systemShare(url, handleOf(p))) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Link do perfil copiado.'))));
  }

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final ink = _inkOf(g, c);
    final muted = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.muted));
    return _menuScaffold(c, g, (context) {
      final p = _p;
      final mine = p != null && p.id == g.account?.me?.id;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(tooltip: tr('Voltar'), icon: Icon(Icons.arrow_back, color: c.ink), onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 4),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: p == null ? tr('Perfil') : (p.nickname.isEmpty ? '?' : p.nickname)),
                if (p != null) TextSpan(text: '#${p.tag}', style: TextStyle(color: c.muted, fontWeight: FontWeight.w400)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: withSymbols(GoogleFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink)),
            ),
          ),
          if (p != null) IconButton(tooltip: tr('Compartilhar perfil'), icon: Icon(Icons.ios_share, color: c.muted), onPressed: () => _share(context, p)),
        ]),
        const SizedBox(height: 6),
        if (mine) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TB(c: c, small: true, icon: Icons.edit_outlined, label: 'Mudar apelido', onTap: () async {
              await askNickname(context, g.account!);
              _load();
            }),
          ),
        ],
        const SizedBox(height: 12),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goal))),
        if (p != null && !_loading) ...[
          // no próprio perfil, o progresso deste aparelho (sempre o mais atual)
          _ProfileStatsCard(c: c, stats: mine ? ProfileStats.from(g.progress.syncData()) : _stats),
          const SizedBox(height: 22),
          Text(tr('Fases publicadas na comunidade'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 20, fontWeight: FontWeight.w700, color: c.ink))),
          const SizedBox(height: 2),
          Text(
            _levels.isEmpty
                ? tr(mine ? 'Você ainda não publicou fases. Vença uma fase sua e use o menu ⋮ dela: "Publicar na comunidade".' : 'Nenhuma fase publicada ainda.')
                : trN(_levels.length, '1 fase publicada', '{n} fases publicadas'),
            style: muted,
          ),
          const SizedBox(height: 10),
        ],
        _CommunityGrid(
          g: g,
          c: c,
          ink: ink,
          levels: _levels,
          showAuthor: false,
          onChanged: (lv) => setState(() => _levels = [for (final l in _levels) l.id == lv.id ? lv : l]),
        ),
      ]);
    });
  }
}

/// Conquistas e medalhas no perfil: fases vencidas, medalhas por tipo, desafios
/// extras e capítulos completos (com todas as medalhas, uma estrela).
class _ProfileStatsCard extends StatelessWidget {
  final Palette c;
  final ProfileStats? stats;
  const _ProfileStatsCard({required this.c, required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final title = withSymbols(GoogleFonts.chakraPetch(fontSize: 20, fontWeight: FontWeight.w700, color: c.ink));
    final small = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted));
    final mono = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: c.ink));
    Widget big(IconData icon, Color color, String value, String label) => Padding(
          padding: const EdgeInsets.only(right: 22, bottom: 6),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(width: 6),
            Text(value, style: withSymbols(GoogleFonts.chakraPetch(fontSize: 24, fontWeight: FontWeight.w700, color: c.ink))),
            const SizedBox(width: 6),
            Text(tr(label), style: small),
          ]),
        );
    return Container(
      decoration: BoxDecoration(color: c.paper.withValues(alpha: .93), borderRadius: BorderRadius.circular(10), border: Border.all(color: c.line)),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('Conquistas e medalhas'), style: title),
        const SizedBox(height: 8),
        if (s == null)
          Text(tr('Ainda sem conquistas para mostrar.'), style: small)
        else ...[
          Wrap(children: [
            big(Icons.flag_outlined, c.zone, '${s.done}/${s.levels}', 'fases vencidas'),
            big(Icons.star, c.medal, '${s.medalsTotal}/${s.medalsTotalMax}', 'medalhas'),
            big(Icons.verified, c.zone, '${s.badges.values.fold(0, (a, b) => a + b)}', 'desafios extras'),
          ]),
          const SizedBox(height: 4),
          // medalhas por tipo
          Wrap(spacing: 16, runSpacing: 4, children: [
            for (final (k, label) in [('t', 'Tempo'), ('n', 'Peças'), ('c', 'Custo')])
              Text('${tr(label)}: ${s.medals[k]}/${s.medalsMax[k]}', style: mono),
          ]),
          const SizedBox(height: 12),
          Text(tr('Desafios extras'), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink))),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (id, name, desc) in kChallenges)
              Tooltip(
                message: tr(desc),
                child: Chip(
                  avatar: Icon(s.badges[id]! > 0 ? Icons.verified : Icons.verified_outlined, size: 18, color: s.badges[id]! > 0 ? c.zone : c.muted),
                  label: Text('${tr(name)} · ${trN(s.badges[id]!, '1 fase', '{n} fases')}'),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          Text(tr('Capítulos completos'), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink))),
          const SizedBox(height: 4),
          if (s.chapters.isEmpty)
            Text(tr('Nenhum capítulo completo ainda.'), style: small)
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final i in s.chapters)
                Tooltip(
                  message: tr(s.chaptersGold.contains(i) ? 'Todas as fases e todas as medalhas' : 'Todas as fases vencidas'),
                  child: Chip(
                    avatar: Icon(s.chaptersGold.contains(i) ? Icons.star : Icons.check_circle_outline, size: 18, color: s.chaptersGold.contains(i) ? c.medal : c.zone),
                    label: Text('${i + 1}. ${tr(kChapters[i].$1)}'),
                  ),
                ),
            ]),
        ],
      ]),
    );
  }
}
