// Painel de métricas: só para quem administra o jogo (o banco confere de novo,
// na função "metricas"). Texto só em português: ninguém mais vê esta tela.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/levels.dart';
import '../game/account.dart';
import '../game/controller.dart';
import '../game/palette.dart';
import '../net/backend.dart';
import 'menu_page.dart' show openLevelByCode, openProfile;

class MetricsPage extends StatefulWidget {
  final GameController g;
  const MetricsPage({super.key, required this.g});
  @override
  State<MetricsPage> createState() => _MetricsPageState();
}

class _MetricsPageState extends State<MetricsPage> {
  int _days = 14;
  bool _loading = false;
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = widget.g.account;
    if (a == null) return;
    setState(() => _loading = true);
    final r = await a.metrics(_days);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _data = r.data;
      _error = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context);
    final h2 = withSymbols(GoogleFonts.chakraPetch(fontSize: 19, fontWeight: FontWeight.w700, color: c.ink));
    final d = _data;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  IconButton(tooltip: 'Voltar', icon: Icon(Icons.arrow_back, color: c.ink), onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 4),
                  Expanded(child: Text('Métricas', style: withSymbols(GoogleFonts.chakraPetch(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink)))),
                  IconButton(tooltip: 'Atualizar', icon: Icon(Icons.refresh, color: c.muted), onPressed: _loading ? null : _load),
                ]),
                Text('Só você vê esta tela. Dados anônimos dos últimos dias, de quem deixou as estatísticas ligadas.', style: _sub(c)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  for (final n in [7, 14, 30])
                    ChoiceChip(
                      label: Text('$n dias'),
                      selected: _days == n,
                      onSelected: _loading
                          ? null
                          : (_) {
                              _days = n;
                              _load();
                            },
                    ),
                ]),
                const SizedBox(height: 10),
                const SizedBox(height: 14),
                Text('Denúncias', style: h2),
                Text('O que os jogadores denunciaram. Ocultar a fase ou trocar o apelido avisa a pessoa e dá a denúncia por resolvida.', style: _sub(c)),
                const SizedBox(height: 8),
                _Reports(g: widget.g, c: c),
                const SizedBox(height: 22),
                if (_loading) const LinearProgressIndicator(),
                if (_error != null) Text(_error!, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
                if (d != null) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    _Stat(c: c, label: 'Jogadores', value: d['aparelhos'], hint: 'aparelhos diferentes'),
                    _Stat(c: c, label: 'Aberturas', value: d['aberturas'], hint: 'vezes que o jogo abriu'),
                    _Stat(c: c, label: 'Vitórias', value: d['vitorias'], hint: 'fases vencidas'),
                    _Stat(c: c, label: 'Contas', value: d['contas'], hint: 'total, desde o início'),
                    _Stat(c: c, label: 'Publicadas', value: d['publicadas'], hint: 'fases na comunidade'),
                    _Stat(c: c, label: 'Joinhas', value: d['joinhas'], hint: 'total, desde o início'),
                  ]),
                  const SizedBox(height: 22),
                  Text('Jogadores por dia', style: h2),
                  const SizedBox(height: 8),
                  _DailyBars(c: c, rows: _list(d['por_dia'])),
                  const SizedBox(height: 10),
                  Text('Toque num dia para ver quem jogou com a conta (apelido, e-mail, nome). Quem joga sem conta não aparece: as estatísticas são anônimas.',
                      style: _sub(c)),
                  const SizedBox(height: 6),
                  _DayList(g: widget.g, c: c, devices: _list(d['por_dia']), accounts: _list(d['contas_por_dia'])),
                  const SizedBox(height: 22),
                  Text('Fases', style: h2),
                  Text('Quantos aparelhos rodaram e venceram cada fase. Onde muitos rodam e poucos vencem, a fase pode estar difícil demais.',
                      style: _sub(c)),
                  const SizedBox(height: 8),
                  _LevelTable(c: c, rows: _list(d['fases'])),
                  const SizedBox(height: 22),
                  Text('Onde mais desistem', style: h2),
                  Text('Fases do jogo em que mais aparelhos rodaram e não venceram no período, e quantas vezes tentaram antes de parar.',
                      style: _sub(c)),
                  const SizedBox(height: 8),
                  _GiveUps(c: c, rows: _list(d['desistencia'])),
                  const SizedBox(height: 22),
                  Text('Desafio do dia', style: h2),
                  Text('Por dia: aparelhos que abriram o desafio, que venceram e contas que entraram no ranking do dia.', style: _sub(c)),
                  const SizedBox(height: 8),
                  _DailyChallenge(c: c, rows: _list(d['desafio'])),
                  const SizedBox(height: 22),
                  Text('Tutorial', style: h2),
                  const SizedBox(height: 8),
                  _Tutorial(c: c, rows: _list(d['tutorial']), done: _int(d['tutorial_fim']), skipped: _int(d['tutorial_pulado'])),
                  const SizedBox(height: 22),
                  Text('Eventos', style: h2),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in (Map<String, dynamic>.from(d['eventos'] as Map? ?? {}).entries.toList()..sort((a, b) => _int(b.value).compareTo(_int(a.value)))))
                      Chip(label: Text('${e.key}: ${e.value}', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: c.ink)))),
                  ]),
                  const SizedBox(height: 22),
                  Text('Erros', style: h2),
                  const SizedBox(height: 8),
                  _Errors(c: c, rows: _list(d['erros'])),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _sub(Palette c) => withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted));
List<Map<String, dynamic>> _list(dynamic v) => v is List ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)] : [];
int _int(dynamic v) => v is num ? v.toInt() : 0;

/// Denúncias mais recentes: o que foi denunciado, onde, por quê e o comentário,
/// com botões para abrir e marcar como vista ou resolvida.
class _Reports extends StatefulWidget {
  final GameController g;
  final Palette c;
  const _Reports({required this.g, required this.c});
  @override
  State<_Reports> createState() => _ReportsState();
}

class _ReportsState extends State<_Reports> {
  List<Report> _list = [];
  String? _error;
  bool _loading = true;

  static const _places = {'nome': 'no nome da fase', 'montagem': 'no que está montado na fase', 'apelido': 'no apelido', 'outro': 'outra coisa'};
  static const _reasons = {'ofensivo': 'ofensa ou preconceito', 'sexual': 'conteúdo sexual', 'violencia': 'violência ou ameaça', 'spam': 'propaganda ou spam', 'outro': 'outro motivo'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.g.account?.reports();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _list = r?.list ?? [];
      _error = r?.error;
    });
  }

  Future<void> _mark(Report r, String status) async {
    final err = await widget.g.account?.setReportStatus(r.id, status);
    if (!mounted) return;
    if (err != null) return setState(() => _error = err);
    _load();
  }

  Future<void> _done(String? err) async {
    if (!mounted) return;
    if (err != null) return setState(() => _error = err);
    _error = null;
    _load();
  }

  /// Ocultar tira a fase da comunidade e avisa o dono; mostrar de novo só libera.
  Future<void> _hide(Report r, bool hide) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(hide ? 'Ocultar a fase "${r.label}"?' : 'Mostrar a fase "${r.label}" de novo?'),
        content: Text(hide
            ? 'Ela sai da comunidade na hora e o dono não consegue publicar de novo. O dono recebe um aviso, e as denúncias desta fase ficam resolvidas.'
            : 'O dono volta a poder publicar a fase (ela não volta sozinha para a comunidade) e recebe um aviso.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(hide ? 'Ocultar' : 'Mostrar de novo')),
        ],
      ),
    );
    if (ok != true) return;
    await _done(await widget.g.account?.moderateLevel(r.targetId, hide));
  }

  /// Troca o apelido de quem foi denunciado (ou de quem criou a fase); o código fica.
  Future<void> _rename(Report r) async {
    final ctl = TextEditingController(text: 'Jogador');
    final nick = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Trocar o apelido "${r.ownerNick}"'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('O código depois do # continua o mesmo. A pessoa recebe um aviso e pode escolher outro apelido depois.'),
          const SizedBox(height: 10),
          TextField(controller: ctl, autofocus: true, maxLength: Account.nicknameMax, decoration: const InputDecoration(labelText: 'Novo apelido')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Trocar')),
        ],
      ),
    );
    ctl.dispose();
    if (nick == null) return;
    await _done(await widget.g.account?.moderateNickname(r.ownerId, nick));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final text = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.ink));
    if (_loading) return const LinearProgressIndicator();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_error != null) Text(_error!, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
      if (_list.isEmpty && _error == null) Text('Nenhuma denúncia.', style: _sub(c)),
      for (final r in _list)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: r.status == 'nova' ? c.goal : c.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r.target == 'fase' ? 'Fase' : 'Perfil'}: ${r.label}${r.hidden ? ' (oculta)' : ''}', style: text.copyWith(fontWeight: FontWeight.w600)),
            if (r.target == 'fase' && r.ownerNick.isNotEmpty) Text('Criada por ${r.ownerNick}', style: _sub(c)),
            Text('Problema ${_places[r.place] ?? r.place} · ${_reasons[r.reason] ?? r.reason}', style: text),
            if (r.note.isNotEmpty) Text('"${r.note}"', style: text.copyWith(fontStyle: FontStyle.italic)),
            Text('${r.at.toLocal().toString().substring(0, 16)} · ${r.status}', style: _sub(c)),
            Wrap(spacing: 4, children: [
              if (r.link.isNotEmpty)
                TextButton(
                  onPressed: () => r.target == 'fase' ? openLevelByCode(context, widget.g, r.link) : openProfile(context, widget.g, r.link),
                  child: const Text('Abrir'),
                ),
              if (r.target == 'fase' && r.label != '(não encontrado)')
                TextButton(onPressed: () => _hide(r, !r.hidden), child: Text(r.hidden ? 'Mostrar fase de novo' : 'Ocultar fase')),
              if (r.ownerId.isNotEmpty && (r.target == 'perfil' || r.place == 'apelido'))
                TextButton(onPressed: () => _rename(r), child: const Text('Trocar apelido')),
              if (r.status != 'vista') TextButton(onPressed: () => _mark(r, 'vista'), child: const Text('Marcar como vista')),
              if (r.status != 'resolvida') TextButton(onPressed: () => _mark(r, 'resolvida'), child: const Text('Resolvida')),
            ]),
          ]),
        ),
    ]);
  }
}

/// Número grande com rótulo (os totais do período).
class _Stat extends StatelessWidget {
  final Palette c;
  final String label, hint;
  final dynamic value;
  const _Stat({required this.c, required this.label, required this.value, required this.hint});

  @override
  Widget build(BuildContext context) => Container(
        width: 150,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(), style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1, color: c.muted))),
          Text('${_int(value)}', style: withSymbols(GoogleFonts.chakraPetch(fontSize: 30, fontWeight: FontWeight.w700, color: c.ink))),
          Text(hint, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 11.5, color: c.muted))),
        ]),
      );
}

/// Os dias do período, o mais recente primeiro: aparelhos e contas que jogaram.
/// Tocar abre quem jogou com a conta naquele dia.
class _DayList extends StatelessWidget {
  final GameController g;
  final Palette c;
  final List<Map<String, dynamic>> devices, accounts;
  const _DayList({required this.g, required this.c, required this.devices, required this.accounts});

  @override
  Widget build(BuildContext context) {
    final dev = {for (final r in devices) r['dia'] as String? ?? '': _int(r['aparelhos'])};
    final acc = {for (final r in accounts) r['dia'] as String? ?? '': _int(r['contas'])};
    final days = {...dev.keys, ...acc.keys}.where((d) => d.length >= 10).toList()..sort((a, b) => b.compareTo(a));
    if (days.isEmpty) return const SizedBox.shrink();
    final mono = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 13, color: c.ink));
    return Material(
      color: c.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: c.line)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (final (i, d) in days.indexed) ...[
          if (i > 0) Container(height: 1, color: c.line),
          ListTile(
            dense: true,
            title: Text('${_DailyBars._day(d)} · ${dev[d] ?? 0} aparelhos · ${acc[d] ?? 0} com conta', style: mono),
            trailing: Icon(Icons.chevron_right, color: (acc[d] ?? 0) > 0 ? c.accent : c.muted),
            onTap: (acc[d] ?? 0) > 0 ? () => _showPlayers(context, g, c, d) : null,
          ),
        ],
      ]),
    );
  }
}

/// Folha com quem jogou com a conta num dia.
Future<void> _showPlayers(BuildContext context, GameController g, Palette c, String day) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.paper,
      showDragHandle: true,
      builder: (ctx) => FractionallySizedBox(heightFactor: .8, child: _PlayersSheet(g: g, c: c, day: day, outer: context)),
    );

class _PlayersSheet extends StatefulWidget {
  final GameController g;
  final Palette c;
  final String day;
  final BuildContext outer;
  const _PlayersSheet({required this.g, required this.c, required this.day, required this.outer});
  @override
  State<_PlayersSheet> createState() => _PlayersSheetState();
}

class _PlayersSheetState extends State<_PlayersSheet> {
  bool _loading = true;
  List<Map<String, dynamic>> _list = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.g.account!.playersOfDay(widget.day);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _list = r.list;
      _error = r.error;
    });
  }

  static String _when(Object? iso) {
    if (iso is! String || iso.length < 16) return '—';
    final t = DateTime.tryParse(iso);
    if (t == null) return '—';
    final b = t.toUtc().subtract(const Duration(hours: 3)); // Brasília
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(b.day)}/${two(b.month)}/${b.year} ${two(b.hour)}:${two(b.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final emails = [for (final p in _list) if ((p['email'] as String? ?? '').isNotEmpty) p['email'] as String];
    return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
      Text('Quem jogou com a conta em ${_DailyBars._day(widget.day)}',
          style: withSymbols(GoogleFonts.chakraPetch(fontSize: 22, fontWeight: FontWeight.w700, color: c.ink))),
      Text('Contas que abriram o jogo, entraram, sincronizaram o progresso ou mandaram soluções neste dia (horário de Brasília). Dias antes de 29/12 podem estar incompletos.',
          style: _sub(c)),
      const SizedBox(height: 8),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) Text(_error!, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goalText))),
      if (!_loading && _error == null && _list.isEmpty) Text('Nenhuma conta neste dia.', style: _sub(c)),
      if (emails.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.copy, size: 18),
            label: Text('Copiar os ${emails.length} e-mails'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: emails.join(', ')));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('E-mails copiados.')));
            },
          ),
        ),
      for (final p in _list)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(
                    (p['apelido'] as String? ?? '').isEmpty ? '(sem apelido)' : '${p['apelido']}#${p['codigo']}',
                    style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink))),
              ),
              if ((p['codigo'] as String? ?? '').isNotEmpty)
                IconButton(
                  tooltip: 'Ver perfil',
                  icon: Icon(Icons.person_outline, color: c.accent),
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (widget.outer.mounted) openProfile(widget.outer, widget.g, p['codigo'] as String);
                  },
                ),
            ]),
            SelectableText(p['email'] as String? ?? '', style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 13, color: c.ink))),
            if ((p['nome'] as String? ?? '').isNotEmpty) Text(p['nome'] as String, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.ink))),
            const SizedBox(height: 4),
            Text(
                'Entrou com ${(p['entrada'] as String? ?? '').isEmpty ? '?' : p['entrada']} · conta criada ${_when(p['criada'])} · '
                'último acesso ${_when(p['ultimo_acesso'])} · ${_int(p['vencidas'])} fases do jogo vencidas',
                style: _sub(c)),
          ]),
        ),
    ]);
  }
}

/// Barras de jogadores por dia (uma cor só); tocar ou passar o mouse mostra o dia.
class _DailyBars extends StatelessWidget {
  final Palette c;
  final List<Map<String, dynamic>> rows;
  const _DailyBars({required this.c, required this.rows});

  static String _day(String iso) => iso.length >= 10 ? '${iso.substring(8, 10)}/${iso.substring(5, 7)}' : iso;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Ainda sem dados neste período.', style: _sub(c));
    final top = rows.map((r) => _int(r['aparelhos'])).fold(1, (a, b) => a > b ? a : b);
    final mono = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, color: c.muted));
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('máximo: $top', style: mono),
        const SizedBox(height: 6),
        SizedBox(
          height: 140,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final r in rows)
              Expanded(
                child: Tooltip(
                  message: '${_day(r['dia'] as String? ?? '')}: ${_int(r['aparelhos'])} jogadores · ${_int(r['aberturas'])} aberturas · ${_int(r['vitorias'])} vitórias',
                  triggerMode: TooltipTriggerMode.tap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1), // 2px entre as barras
                    child: Container(
                      height: 140 * _int(r['aparelhos']) / top,
                      decoration: BoxDecoration(color: c.accent, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        Container(height: 1, color: c.line),
        const SizedBox(height: 4),
        Row(children: [
          Text(_day(rows.first['dia'] as String? ?? ''), style: mono),
          const Spacer(),
          if (rows.length > 1) Text(_day(rows.last['dia'] as String? ?? ''), style: mono),
        ]),
      ]),
    );
  }
}

/// Tabela das fases: número e nome, rodaram, venceram, %, tentativas e tempo médios.
class _LevelTable extends StatelessWidget {
  final Palette c;
  final List<Map<String, dynamic>> rows;
  const _LevelTable({required this.c, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Ainda sem dados neste período.', style: _sub(c));
    int order(String? id) {
      final i = kBuiltin.indexWhere((l) => l.id == id);
      return i < 0 ? 100000 : i;
    }

    String name(String? id) {
      final i = kBuiltin.indexWhere((l) => l.id == id);
      if (i >= 0) return '${(i + 1).toString().padLeft(2, '0')} ${kBuiltin[i].name}';
      if (id != null && id.startsWith('p')) return 'Comunidade';
      return 'Fase própria';
    }

    final sorted = [...rows]..sort((a, b) => order(a['fase'] as String?).compareTo(order(b['fase'] as String?)));
    final head = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: .5, color: c.muted));
    final cell = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: c.ink));
    Widget num(String s, TextStyle st) => SizedBox(width: 62, child: Text(s, textAlign: TextAlign.end, style: st));
    return Container(
      decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(width: 220, child: Text('FASE', style: head)),
            num('RODARAM', head),
            num('VENCERAM', head),
            num('%', head),
            num('TENTAT.', head),
            num('TEMPO', head),
          ]),
          const SizedBox(height: 4),
          for (final r in sorted)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(width: 220, child: Text(name(r['fase'] as String?), overflow: TextOverflow.ellipsis, style: cell)),
                num('${_int(r['rodaram'])}', cell),
                num('${_int(r['venceram'])}', cell),
                num(_int(r['rodaram']) == 0 ? '—' : '${(100 * _int(r['venceram']) / _int(r['rodaram'])).round()}%', cell),
                num(r['tentativas'] == null ? '—' : '${r['tentativas']}', cell),
                num(r['tempo'] == null ? '—' : '${r['tempo']} s', cell),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Funil do tutorial: quantos aparelhos chegaram a cada passo.
class _Tutorial extends StatelessWidget {
  final Palette c;
  final List<Map<String, dynamic>> rows;
  final int done, skipped;
  const _Tutorial({required this.c, required this.rows, required this.done, required this.skipped});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Ainda sem dados neste período.', style: _sub(c));
    final top = rows.map((r) => _int(r['aparelhos'])).fold(1, (a, b) => a > b ? a : b);
    final mono = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: c.ink));
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              SizedBox(width: 70, child: Text('passo ${_int(r['passo']) + 1}', style: mono)),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: box.maxWidth * _int(r['aparelhos']) / top,
                      height: 12,
                      decoration: BoxDecoration(color: c.accent, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4))),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 44, child: Text('${_int(r['aparelhos'])}', textAlign: TextAlign.end, style: mono)),
            ]),
          ),
        const SizedBox(height: 6),
        Text('Concluíram: $done · Pularam: $skipped', style: _sub(c)),
      ]),
    );
  }
}

/// Erros mais recentes, agrupados pela mensagem.
class _Errors extends StatelessWidget {
  final Palette c;
  final List<Map<String, dynamic>> rows;
  const _Errors({required this.c, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Nenhum erro registrado neste período.', style: _sub(c));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in rows)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(r['msg'] as String? ?? '', maxLines: 4, style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12, color: c.ink))),
            const SizedBox(height: 4),
            Text(
                '${_int(r['vezes'])} vezes · ${_int(r['aparelhos'])} aparelhos · versão ${r['versao'] ?? '?'} · último ${(r['ultimo'] as String? ?? '').replaceFirst('T', ' ').split('.').first}',
                style: _sub(c)),
          ]),
        ),
    ]);
  }
}

/// Nome de uma fase do jogo com o número ("08 Basquete").
String _builtinName(String? id) {
  final i = kBuiltin.indexWhere((l) => l.id == id);
  return i < 0 ? (id ?? '?') : '${(i + 1).toString().padLeft(2, '0')} ${kBuiltin[i].name}';
}

/// Tabela simples com cabeçalho e colunas de números à direita.
Widget _table(Palette c, List<String> heads, List<List<String>> rows, {double first = 220}) {
  final head = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: .5, color: c.muted));
  final cell = withSymbols(GoogleFonts.ibmPlexMono(fontSize: 12.5, color: c.ink));
  Widget col(int i, String s, TextStyle st) => i == 0
      ? SizedBox(width: first, child: Text(s, overflow: TextOverflow.ellipsis, style: st))
      : SizedBox(width: 84, child: Text(s, textAlign: TextAlign.end, style: st));
  return Container(
    decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [for (final (i, h) in heads.indexed) col(i, h, head)]),
        const SizedBox(height: 4),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [for (final (i, v) in r.indexed) col(i, v, cell)]),
          ),
      ]),
    ),
  );
}

/// Onde mais desistem: aparelhos que rodaram a fase e não venceram no período.
class _GiveUps extends StatelessWidget {
  final Palette c;
  final List<Map<String, dynamic>> rows;
  const _GiveUps({required this.c, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Ninguém desistiu de uma fase do jogo neste período.', style: _sub(c));
    return _table(c, [
      'FASE',
      'RODARAM',
      'DESISTIRAM',
      '%',
      'TENTATIVAS',
    ], [
      for (final r in rows)
        [
          _builtinName(r['fase'] as String?),
          '${_int(r['rodaram'])}',
          '${_int(r['desistiram'])}',
          _int(r['rodaram']) == 0 ? '—' : '${(100 * _int(r['desistiram']) / _int(r['rodaram'])).round()}%',
          r['tentativas'] == null ? '—' : '${r['tentativas']}',
        ],
    ]);
  }
}

/// Desafio do dia, um dia por linha (o mais recente primeiro).
class _DailyChallenge extends StatelessWidget {
  final Palette c;
  final List<Map<String, dynamic>> rows;
  const _DailyChallenge({required this.c, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Ninguém abriu o desafio do dia neste período.', style: _sub(c));
    String day(String? d) => d == null || d.length < 10 ? '?' : '${d.substring(8, 10)}/${d.substring(5, 7)}';
    return _table(c, [
      'DIA E FASE',
      'ABRIRAM',
      'VENCERAM',
      '%',
      'RANKING',
    ], [
      for (final r in rows)
        [
          '${day(r['dia'] as String?)} · ${_builtinName(r['fase'] as String?)}',
          '${_int(r['abriram'])}',
          '${_int(r['venceram'])}',
          _int(r['abriram']) == 0 ? '—' : '${(100 * _int(r['venceram']) / _int(r['abriram'])).round()}%',
          '${_int(r['ranking'])}',
        ],
    ], first: 260);
  }
}
