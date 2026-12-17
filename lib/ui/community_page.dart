part of 'menu_page.dart';

// Comunidade: fases publicadas pelos jogadores, abertas a qualquer um (sem
// conta também). Cada fase mostra quem criou (apelido#código, que leva ao
// perfil público) e as soluções de quem venceu, as melhores primeiro.

/// Abre o perfil público de alguém pelo código.
Future<void> openProfile(BuildContext context, GameController g, String tag) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfilePage(g: g, tag: tag)));

/// Endereço da pasta do jogo (sem o index.html).
String _siteBase() {
  final u = pageUrl();
  return u.endsWith('index.html') ? u.substring(0, u.length - 'index.html'.length) : (u.endsWith('/') ? u : '$u/');
}

/// Link do perfil público (quem abre vê as fases publicadas da pessoa). A
/// página `u/<código>/` tem a prévia (título e imagem) e leva a #u=código.
String profileLink(String tag) => '${_siteBase()}u/$tag/';

/// Link de uma fase da comunidade pelo código (abre a página da fase). A
/// página `f/<código>/` tem a prévia com a miniatura da fase e leva a #f=código.
String levelLink(String code) => '${_siteBase()}f/$code/';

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

/// Aceita um desafio "Bata meu tempo": fase pronta abre direto na bancada; fase
/// da comunidade abre a página dela (o desafio vale quando a pessoa jogar).
Future<void> startChallenge(BuildContext context, GameController g, Challenge ch) async {
  g.acceptChallenge(ch);
  if (ch.community) return openLevelByCode(context, g, ch.code!);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GamePage(g: g)));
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
  String? _seal; // só as fases com este selo, as mais marcadas primeiro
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

  int _sealCount(CommunityLevel lv) => _seal == null ? 0 : (g.account?.sealsOf(lv)[_seal] ?? 0);

  bool _shows(CommunityLevel lv) {
    final done = g.progress.isDone('p${lv.id}');
    if (_seal != null && _sealCount(lv) == 0) return false;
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
      if (_seal != null) shown.sort((a, b) => _sealCount(b).compareTo(_sealCount(a)));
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
        Text(tr('Fases criadas pelos jogadores, com as soluções de quem já venceu. Para publicar a sua, vença-a uma vez e use Publicar na Oficina.'),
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
        const SizedBox(height: 8),
        // selos: só as fases marcadas com o selo escolhido
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          label(c, 'Selos'),
          for (final (id, name, icon) in kSeals)
            FilterChip(
              visualDensity: VisualDensity.compact,
              showCheckmark: false,
              avatar: Icon(icon, size: 16, color: _seal == id ? c.accent : c.muted),
              label: Text(tr(name), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, color: c.ink))),
              selected: _seal == id,
              backgroundColor: c.bg,
              selectedColor: c.accent.withValues(alpha: .16),
              side: BorderSide(color: _seal == id ? c.accent : c.line),
              onSelected: (on) => setState(() => _seal = on ? id : null),
            ),
        ]),
        const SizedBox(height: 12),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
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
        // as que a pessoa acabou de tirar da comunidade somem na hora
        for (final lv in levels)
          if (!(g.account?.removedFromCommunity.contains(lv.id) ?? false))
          (w) => _CommunityCard(
                c: c,
                ink: ink,
                lv: lv,
                width: w,
                liked: g.account?.liked.contains(lv.id) ?? false,
                likes: g.account?.likesOf(lv) ?? lv.likes,
                seal: topSeal(g.account?.sealsOf(lv) ?? lv.seals),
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

  /// O selo mais marcado (nulo se nenhum).
  final String? seal;
  final VoidCallback onLike, onTap, onAuthor;
  const _CommunityCard({
    required this.likes,
    this.seal,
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
              // remix: uma etiqueta discreta (o crédito completo fica na página da fase)
              if (level.basedOnCode != null)
                Positioned(
                  left: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                        color: c.paper.withValues(alpha: .9), border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.call_split, size: 13, color: c.muted),
                      const SizedBox(width: 3),
                      Text(tr('Remix'), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: c.muted))),
                    ]),
                  ),
                ),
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
                    if (seal != null)
                      Row(children: [
                        Icon(sealIcon(seal!), size: 13, color: c.accent),
                        const SizedBox(width: 3),
                        Flexible(child: Text(sealName(seal!), maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: c.accent))),
                      ]),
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
  List<CommunityLevel> _remixes = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadRemixes();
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

  Future<void> _loadRemixes() async {
    if (lv.code.isEmpty) return;
    final r = await g.account?.remixes(lv.code);
    if (!mounted || r == null) return;
    setState(() => _remixes = r.levels.where((l) => l.id != lv.id).toList());
  }

  /// Abre a página de um remix desta fase.
  void _openRemix(CommunityLevel r) {
    _close();
    final outer = widget.outer;
    if (outer.mounted) showCommunityLevel(outer, g, r);
  }

  /// Selos: só quem venceu a fase com a conta, e não na própria fase.
  bool get _canSeal => g.account?.signedIn == true && !_mine && g.progress.isDone('p${lv.id}');

  Future<void> _toggleSeal(String seal, bool on) async {
    final err = await g.account!.seal(lv.id, seal, on);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(err))));
      return;
    }
    setState(() {
      lv = withSeals(lv, Map.of(g.account!.sealsOf(lv)));
      _changed = true;
    });
  }

  void _close() => Navigator.of(context).pop(_changed ? lv : null);

  /// Os replays das soluções só abrem para quem já venceu a fase (ou a criou).
  bool get _canWatch => g.progress.isDone('p${lv.id}') || (lv.author.id.isNotEmpty && lv.author.id == g.account?.me?.id);

  void _playLevel() {
    _close();
    final outer = widget.outer;
    if (outer.mounted) _play(outer, g, () => g.playCommunity(lv));
  }

  void _watch(Solution s) {
    _close();
    final outer = widget.outer;
    if (widget.inGame) return g.watchSolution(lv, s);
    if (!outer.mounted) return;
    // ao sair do replay, volta para a página da fase (com as soluções), não para a lista
    _play(outer, g, () => g.watchSolution(lv, s)).then((_) {
      if (outer.mounted) showCommunityLevel(outer, g, lv);
    });
  }

  void _author() => _openAuthor(lv.author);

  /// Fecha a folha e abre o perfil de alguém (quem criou a fase ou fez uma solução).
  void _openAuthor(PublicProfile p) {
    _close();
    final outer = widget.outer;
    if (outer.mounted && p.tag.isNotEmpty) openProfile(outer, g, p.tag);
  }

  void _remix() {
    _close();
    final outer = widget.outer;
    if (outer.mounted) {
      _play(outer, g, () {
        g.remixCommunity(lv);
        g.editFromMenu = true;
      });
    }
  }

  bool get _mine => lv.author.id.isNotEmpty && g.account?.signedIn == true && lv.author.id == g.account?.me?.id;

  /// Tira a fase própria da comunidade, depois de confirmar.
  Future<void> _unpublish() async {
    final ok = await confirmUnpublish(context, c);
    if (!ok || !mounted) return;
    final err = await g.account!.unpublishRemote(lv.id);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(err))));
      return;
    }
    g.track('despublicar');
    final outer = widget.outer;
    _close();
    if (outer.mounted) ScaffoldMessenger.of(outer).showSnackBar(SnackBar(content: Text(tr('A fase saiu da comunidade.'))));
  }

  /// Remix: abre a página da fase original.
  void _openOriginal(String code) {
    _close();
    final outer = widget.outer;
    if (outer.mounted) openLevelByCode(outer, g, code);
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
              // remix: de qual fase e de quem (os dois levam até lá)
              if (Level.fromJson(lv.data) case final src when src.basedOnCode != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 8, 2),
                  child: RemixCredit(
                    c: c,
                    lv: src,
                    onOriginal: () => _openOriginal(src.basedOnCode!),
                    onAuthor: () => _openAuthor((id: '', nickname: src.basedOnAuthor ?? '', tag: src.basedOnTag ?? '')),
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
                if (!widget.inGame) TB(c: c, icon: Icons.call_split, label: 'Remixar', tooltip: tr('Abrir uma cópia no editor para criar a sua versão'), onTap: _remix),
                if (lv.author.id != g.account?.me?.id) TB(c: c, icon: Icons.flag_outlined, label: 'Denunciar', onTap: () => showReport(context, g, target: 'fase', targetId: lv.id)),
                // quem criou pode tirar a fase da comunidade (ela continua na Oficina)
                if (_mine) TB(c: c, icon: Icons.public_off_outlined, label: 'Tirar da comunidade', onTap: _unpublish),
              ]),
              const SizedBox(height: 18),
              Text(tr('Selos'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink))),
              Text(
                  tr(_canSeal
                      ? 'Você venceu esta fase: marque o que achou dela.'
                      : _mine
                      ? 'O que quem venceu a sua fase achou dela.'
                      : 'Quem vence a fase com a conta marca selos.'),
                  style: muted),
              const SizedBox(height: 6),
              if (!_canSeal && (g.account?.sealsOf(lv) ?? lv.seals).isEmpty)
                Text(tr('Nenhum selo ainda.'), style: muted)
              else
                SealBar(
                  c: c,
                  counts: g.account?.sealsOf(lv) ?? lv.seals,
                  mine: g.account?.sealed[lv.id] ?? const {},
                  onToggle: _canSeal ? _toggleSeal : null,
                ),
              const SizedBox(height: 18),
              Text(tr('Soluções'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink))),
              Text(tr('As melhores primeiro: menor tempo, depois menor custo e menos peças. Vença a fase com a conta para a sua entrar aqui.'), style: muted),
              if (!_canWatch) ...[
                const SizedBox(height: 4),
                Text(tr('Os replays abrem depois que você vencer a fase.'), style: muted.copyWith(color: c.accent)),
              ],
              const SizedBox(height: 8),
              if (_loading) const LinearProgressIndicator(),
              if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
              if (!_loading && _error == null && _list.isEmpty) Text(tr('Ninguém venceu esta fase ainda.'), style: muted),
              for (final (i, s) in _list.indexed) _SolutionRow(
                  c: c,
                  rank: i + 1,
                  s: s,
                  mine: s.author.id == g.account?.me?.id,
                  onWatch: _canWatch ? () => _watch(s) : null,
                  onAuthor: s.author.tag.isEmpty ? null : () => _openAuthor(s.author),
                ),
              if (lv.code.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(tr('Remixes desta fase'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink))),
                if (_remixes.isEmpty)
                  Text(tr(widget.inGame ? 'Ninguém remixou esta fase ainda.' : 'Ninguém remixou esta fase ainda. Toque em Remixar para criar a sua versão.'), style: muted)
                else
                  for (final r in _remixes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.call_split, color: c.accent),
                      title: Text(r.name.isEmpty ? tr('Sem nome') : r.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink))),
                      subtitle: Text(tr('por {a}', {'a': handleOf(r.author)}), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11.5, color: c.muted))),
                      trailing: Icon(Icons.chevron_right, color: c.muted),
                      onTap: () => _openRemix(r),
                    ),
              ],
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
  /// Nulo: o replay fica travado até a pessoa vencer a fase.
  final VoidCallback? onWatch;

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
          width: 30,
          child: rank <= 3
              // medalha para os três primeiros
              ? Text(const ['🥇', '🥈', '🥉'][rank - 1], style: withSymbols(const TextStyle(fontSize: 20)))
              : Text('$rank', style: withSymbols(GoogleFonts.chakraPetch(fontSize: 18, fontWeight: FontWeight.w700, color: c.muted))),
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
        Tooltip(
          message: onWatch == null ? tr('Vença a fase para assistir.') : '',
          child: TB(c: c, small: true, icon: onWatch == null ? Icons.lock_outline : Icons.play_circle_outline, label: 'Assistir', onTap: onWatch),
        ),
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
          if (p != null && !mine)
            IconButton(tooltip: tr('Denunciar perfil'), icon: Icon(Icons.flag_outlined, color: c.muted), onPressed: () => showReport(context, g, target: 'perfil', targetId: p.id)),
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
        if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
        if (p != null && !_loading) ...[
          // no próprio perfil, o progresso deste aparelho (sempre o mais atual)
          _ProfileStatsCard(c: c, stats: mine ? ProfileStats.from(g.progress.syncData()) : _stats),
          const SizedBox(height: 22),
          Text(tr('Fases publicadas na comunidade'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 20, fontWeight: FontWeight.w700, color: c.ink))),
          const SizedBox(height: 2),
          // as que a pessoa acabou de tirar da comunidade já não contam
          if ([for (final l in _levels) if (!(g.account?.removedFromCommunity.contains(l.id) ?? false)) l].length case final n)
            Text(
              n == 0
                  ? tr(mine ? 'Você ainda não publicou fases. Vença uma fase sua e publique pela Oficina.' : 'Nenhuma fase publicada ainda.')
                  : trN(n, '1 fase publicada', '{n} fases publicadas'),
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

/// Ranking de uma fase pronta ou do desafio do dia: os melhores resultados de
/// quem venceu com a conta. Os replays só abrem para quem já venceu a fase.
/// [inGame]: aberto da bancada (o replay abre nela mesma).
Future<void> showRanking(BuildContext context, GameController g,
    {required String rankKey, required Level base, required String localId, required String title, bool inGame = false}) {
  final c = Palette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.paper,
    showDragHandle: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .86,
      child: _RankingSheet(g: g, c: c, rankKey: rankKey, base: base, localId: localId, title: title, inGame: inGame, outer: context),
    ),
  );
}

class _RankingSheet extends StatefulWidget {
  final GameController g;
  final Palette c;
  final String rankKey, localId, title;
  final Level base;
  final bool inGame;
  final BuildContext outer;
  const _RankingSheet(
      {required this.g, required this.c, required this.rankKey, required this.base, required this.localId, required this.title, required this.inGame, required this.outer});
  @override
  State<_RankingSheet> createState() => _RankingSheetState();
}

class _RankingSheetState extends State<_RankingSheet> {
  GameController get g => widget.g;
  Palette get c => widget.c;
  bool _loading = true;
  List<Solution> _list = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await g.account?.ranking(widget.rankKey);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _list = r?.list ?? [];
      _error = r?.error;
    });
  }

  bool get _canWatch => g.progress.isDone(widget.localId);

  void _watch(Solution s) {
    Navigator.of(context).pop();
    final outer = widget.outer;
    if (widget.inGame) return g.watchRanked(widget.base, s);
    if (!outer.mounted) return;
    // ao sair do replay, volta para o ranking
    _play(outer, g, () => g.watchRanked(widget.base, s)).then((_) {
      if (outer.mounted) showRanking(outer, g, rankKey: widget.rankKey, base: widget.base, localId: widget.localId, title: widget.title);
    });
  }

  void _author(PublicProfile p) {
    Navigator.of(context).pop();
    final outer = widget.outer;
    if (outer.mounted && p.tag.isNotEmpty) openProfile(outer, g, p.tag);
  }

  @override
  Widget build(BuildContext context) {
    final muted = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted));
    final signedIn = g.account?.signedIn ?? false;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('Ranking'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 22, fontWeight: FontWeight.w700, color: c.ink))),
            Text(widget.title, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink))),
            const SizedBox(height: 4),
            Text(tr('Os melhores primeiro: menor tempo, depois menor custo e menos peças.'), style: muted),
            Text(tr(signedIn ? 'Ao vencer a fase, o seu resultado entra aqui (fica o melhor).' : 'Entre na sua conta para o seu resultado entrar aqui.'), style: muted),
            if (!_canWatch) ...[
              const SizedBox(height: 4),
              Text(tr('Os replays abrem depois que você vencer a fase.'), style: muted.copyWith(color: c.accent)),
            ],
            const SizedBox(height: 10),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) Text(tr(_error!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
            if (!_loading && _error == null && _list.isEmpty) Text(tr('Ninguém entrou no ranking ainda. Seja a primeira pessoa!'), style: muted),
            for (final (i, s) in _list.indexed)
              _SolutionRow(
                c: c,
                rank: i + 1,
                s: s,
                mine: s.author.id == g.account?.me?.id,
                onWatch: _canWatch ? () => _watch(s) : null,
                onAuthor: s.author.tag.isEmpty ? null : () => _author(s.author),
              ),
          ]),
        ),
      ),
    ]);
  }
}

/// Avisos da conta: joinhas nas suas fases (juntos por fase) e tempos batidos.
/// Abrir a lista marca tudo como lido.
Future<void> showNotices(BuildContext context, GameController g) {
  final c = Palette.of(context);
  final a = g.account;
  if (a == null) return Future.value();
  unawaited(a.loadNotices().then((_) => a.readNotices()));
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.paper,
    showDragHandle: true,
    builder: (ctx) => FractionallySizedBox(heightFactor: .75, child: _NoticesSheet(g: g, c: c, outer: context)),
  );
}

/// Uma linha da lista de avisos, já pronta para mostrar.
typedef _NoticeRow = ({IconData icon, Color color, String text, String? tag, DateTime at, bool fresh, VoidCallback? open, VoidCallback? rematch});

class _NoticesSheet extends StatelessWidget {
  final GameController g;
  final Palette c;
  final BuildContext outer;
  const _NoticesSheet({required this.g, required this.c, required this.outer});

  /// Nome da fase de um aviso de tempo: fase pronta, desafio do dia ou da comunidade.
  static String _levelName(Map<String, dynamic> d) {
    final key = d['key'] as String?;
    if (key != null && key.startsWith('d') && key.length >= 11) {
      return tr('Desafio do dia de {d}', {'d': '${key.substring(9, 11)}/${key.substring(6, 8)}'});
    }
    if (key != null) {
      final lv = kBuiltin.where((l) => l.id == key).firstOrNull;
      return lv == null ? key : tr(lv.name);
    }
    final n = (d['name'] as String?) ?? '';
    return n.isEmpty ? tr('Sem nome') : n;
  }

  List<_NoticeRow> _rows(BuildContext context, List<Notice> list) {
    final out = <_NoticeRow>[];
    // joinhas: um aviso por fase, com o total
    final likes = <String, List<Notice>>{};
    for (final n in list.where((n) => n.kind == 'joinha')) {
      likes.putIfAbsent((n.data['level'] as String?) ?? '', () => []).add(n);
    }
    for (final group in likes.values) {
      final d = group.first.data, code = d['code'] as String?;
      out.add((
        icon: Icons.thumb_up,
        color: c.accent,
        text: trN(group.length, 'Sua fase "{f}" ganhou 1 joinha.', 'Sua fase "{f}" ganhou {n} joinhas.', {'f': _levelName(d)}),
        tag: null,
        at: group.first.at,
        fresh: group.any((n) => !n.read),
        open: code == null ? null : () => _go(context, () => openLevelByCode(outer, g, code)),
        rematch: null,
      ));
    }
    for (final n in list.where((n) => n.kind == 'tempo')) {
      final d = n.data, code = d['code'] as String?, key = d['key'] as String?;
      final t = (d['t'] as num?)?.toDouble() ?? 0, mine = (d['mine'] as num?)?.toDouble() ?? 0;
      // revanche: a mesma fase, com o tempo de quem bateu como meta (o desafio do dia já passou)
      final target = code != null ? 'f:$code' : (key != null && isBuiltin(key) ? key : null);
      final by = (d['by'] as String?) ?? '';
      out.add((
        icon: Icons.timer_outlined,
        color: c.cw,
        text: tr('{p} bateu o seu tempo em "{f}": {t} s (o seu: {m} s).', {'p': (d['by'] as String?) ?? '?', 'f': _levelName(d), 't': fmt(t), 'm': fmt(mine)}),
        tag: d['tag'] as String?,
        at: n.at,
        fresh: !n.read,
        open: code != null
            ? () => _go(context, () => openLevelByCode(outer, g, code))
            : key != null && isBuiltin(key)
            ? () => _go(context, () {
                final lv = kBuiltin.firstWhere((l) => l.id == key);
                showRanking(outer, g, rankKey: key, base: lv, localId: key, title: tr(lv.name));
              })
            : null,
        rematch: target == null || t <= 0 ? null : () => _go(context, () => startChallenge(outer, g, Challenge(target, t, by))),
      ));
    }
    // remix: alguém publicou uma versão de uma fase sua
    for (final n in list.where((n) => n.kind == 'remix')) {
      final d = n.data, remix = d['remix'] as String?;
      final rname = (d['remix_name'] as String?) ?? '';
      out.add((
        icon: Icons.call_split,
        color: c.accent,
        text: tr('{p} remixou sua fase "{f}": "{r}".', {'p': (d['by'] as String?) ?? '?', 'f': _levelName(d), 'r': rname.isEmpty ? tr('Sem nome') : rname}),
        tag: d['tag'] as String?,
        at: n.at,
        fresh: !n.read,
        open: remix == null ? null : () => _go(context, () => openLevelByCode(outer, g, remix)),
        rematch: null,
      ));
    }
    // moderação: fase ocultada ou liberada, apelido trocado
    for (final n in list.where((n) => n.kind == 'moderacao')) {
      final d = n.data, acao = d['acao'] as String?;
      final text = switch (acao) {
        'fase_oculta' => tr('Sua fase "{f}" foi tirada da comunidade pela moderação, por conteúdo impróprio.', {'f': _levelName(d)}),
        'fase_liberada' => tr('Sua fase "{f}" foi liberada pela moderação: você pode publicar de novo.', {'f': _levelName(d)}),
        'apelido' => tr('Seu apelido foi trocado pela moderação para "{n}". Você pode escolher outro na sua conta.', {'n': (d['novo'] as String?) ?? ''}),
        _ => null,
      };
      if (text == null) continue;
      out.add((icon: Icons.gavel, color: c.goal, text: text, tag: null, at: n.at, fresh: !n.read, open: null, rematch: null));
    }
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  void _go(BuildContext context, VoidCallback f) {
    Navigator.of(context).pop();
    if (outer.mounted) f();
  }

  @override
  Widget build(BuildContext context) {
    final a = g.account!;
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) {
        final rows = _rows(context, a.notices);
        final muted = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted));
        return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('Avisos'), style: withSymbols(GoogleFonts.chakraPetch(fontSize: 22, fontWeight: FontWeight.w700, color: c.ink))),
                Text(tr('Joinhas e remixes das suas fases, e quando alguém bate o seu tempo.'), style: muted),
                const SizedBox(height: 10),
                if (rows.isEmpty) Text(tr('Nenhum aviso por enquanto.'), style: muted),
                for (final r in rows)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(6), border: Border.all(color: r.fresh ? r.color : c.line)),
                    child: ListTile(
                      dense: true,
                      leading: Icon(r.icon, color: r.color),
                      title: Text(r.text, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.ink, fontWeight: r.fresh ? FontWeight.w600 : FontWeight.w400))),
                      subtitle: Text(_ago(r.at), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11.5, color: c.muted))),
                      onTap: r.open,
                      trailing: r.tag == null && r.rematch == null
                          ? null
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              if (r.rematch != null)
                                IconButton(tooltip: tr('Revanche: tentar bater esse tempo'), icon: Icon(Icons.sports_score, color: c.accent), onPressed: r.rematch),
                              if (r.tag != null)
                                IconButton(
                                  tooltip: tr('Ver perfil'),
                                  icon: Icon(Icons.person_outline, color: c.accent),
                                  onPressed: () => _go(context, () => openProfile(outer, g, r.tag!)),
                                ),
                            ]),
                    ),
                  ),
              ]),
            ),
          ),
        ]);
      },
    );
  }

  /// Há quanto tempo, curto: "agora", "5 min", "3 h", "2 dias".
  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at.toLocal());
    if (d.inMinutes < 1) return tr('agora');
    if (d.inHours < 1) return tr('{n} min', {'n': d.inMinutes});
    if (d.inDays < 1) return tr('{n} h', {'n': d.inHours});
    return trN(d.inDays, '1 dia', '{n} dias');
  }
}

/// Denuncia uma fase da comunidade ([target] "fase") ou um perfil ("perfil"),
/// com perguntas de alternativa para entender o que é impróprio: onde está o
/// problema e o que ele é, e um comentário opcional. Pede para entrar na conta.
Future<void> showReport(BuildContext context, GameController g, {required String target, required String targetId}) async {
  final a = g.account;
  if (a == null) return;
  if (!a.signedIn) return showAccountSheet(context, g);
  final c = Palette.of(context);
  final sent = await showDialog<bool>(context: context, builder: (_) => _ReportDialog(g: g, c: c, target: target, targetId: targetId));
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Denúncia enviada. Obrigado por ajudar a cuidar da comunidade!'))));
  }
}

class _ReportDialog extends StatefulWidget {
  final GameController g;
  final Palette c;
  final String target, targetId;
  const _ReportDialog({required this.g, required this.c, required this.target, required this.targetId});
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String? _place, _reason, _error;
  bool _busy = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  List<(String, String)> get _places => widget.target == 'fase'
      ? const [
          ('nome', 'No nome da fase'),
          ('montagem', 'No que está montado ou escrito na fase (blocos, peças, desenhos)'),
          ('apelido', 'No apelido de quem criou'),
          ('outro', 'Outra coisa'),
        ]
      : const [
          ('apelido', 'No apelido'),
          ('nome', 'No nome de uma fase publicada'),
          ('montagem', 'No que está montado ou escrito numa fase publicada'),
          ('outro', 'Outra coisa'),
        ];

  static const _reasons = [
    ('ofensivo', 'Ofensa, xingamento ou preconceito'),
    ('sexual', 'Conteúdo sexual'),
    ('violencia', 'Violência ou ameaça'),
    ('spam', 'Propaganda ou spam'),
    ('outro', 'Outra coisa'),
  ];

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await widget.g.account!.report(widget.target, widget.targetId, _place!, _reason!, _note.text);
    if (!mounted) return;
    if (err == null) return Navigator.of(context).pop(true);
    setState(() {
      _busy = false;
      _error = tr(err);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final q = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink));
    final opt = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.ink));
    Widget choices(List<(String, String)> list, String? value, ValueChanged<String?> on) => RadioGroup<String>(
          groupValue: value,
          onChanged: on,
          child: Column(children: [
            for (final (id, label) in list)
              RadioListTile<String>(value: id, dense: true, contentPadding: EdgeInsets.zero, title: Text(tr(label), style: opt)),
          ]),
        );
    return AlertDialog(
      backgroundColor: c.paper,
      title: Text(tr(widget.target == 'fase' ? 'Denunciar fase' : 'Denunciar perfil'),
          style: withSymbols(GoogleFonts.chakraPetch(fontSize: 21, fontWeight: FontWeight.w700, color: c.ink))),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('Algumas perguntas rápidas para entendermos o problema. Ninguém vê quem denunciou.'),
                style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted))),
            const SizedBox(height: 12),
            Text(tr('1. Onde está o problema?'), style: q),
            choices(_places, _place, (v) => setState(() => _place = v)),
            const SizedBox(height: 8),
            Text(tr('2. O que tem de impróprio?'), style: q),
            choices(_reasons, _reason, (v) => setState(() => _reason = v)),
            const SizedBox(height: 8),
            Text(tr('3. Quer contar mais? (opcional)'), style: q),
            const SizedBox(height: 6),
            TextField(
              controller: _note,
              maxLength: 300,
              maxLines: 3,
              minLines: 2,
              style: opt,
              decoration: InputDecoration(
                isDense: true,
                hintText: tr('Ex.: as barras formam uma palavra ofensiva'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            if (_error != null) Text(_error!, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.goalText))),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: _busy || _place == null || _reason == null ? null : _send, child: Text(tr('Enviar denúncia'))),
      ],
    );
  }
}
