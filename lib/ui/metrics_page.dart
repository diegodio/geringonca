// Painel de métricas: só para quem administra o jogo (o banco confere de novo,
// na função "metricas"). Texto só em português: ninguém mais vê esta tela.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/levels.dart';
import '../game/controller.dart';
import '../game/palette.dart';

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
                if (_loading) const LinearProgressIndicator(),
                if (_error != null) Text(_error!, style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.goal))),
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
                  const SizedBox(height: 22),
                  Text('Fases', style: h2),
                  Text('Quantos aparelhos rodaram e venceram cada fase. Onde muitos rodam e poucos vencem, a fase pode estar difícil demais.',
                      style: _sub(c)),
                  const SizedBox(height: 8),
                  _LevelTable(c: c, rows: _list(d['fases'])),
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
