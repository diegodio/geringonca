part of 'menu_page.dart';

// Busca pelo nome e filtros, usados na tela de Fases e na Comunidade.

/// Texto sem acento e em minúsculas, para comparar nomes ("Ímãs" acha "imas").
String foldText(String s) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ', to = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

/// O nome bate com a busca? Vale o nome traduzido e o original, sem acento.
bool nameMatches(String query, Iterable<String> names) {
  final q = foldText(query.trim());
  return q.isEmpty || names.any((n) => foldText(n).contains(q));
}

/// Campo de busca pelo nome e uma fileira de filtros (um escolhido por vez).
class _SearchFilters<T> extends StatelessWidget {
  final Palette c;
  final TextEditingController ctl;
  final String hint;
  final ValueChanged<String> onSearch;
  final List<(T, String)> filters;
  final T filter;
  final ValueChanged<T> onFilter;
  const _SearchFilters({
    super.key,
    required this.c,
    required this.ctl,
    required this.hint,
    required this.onSearch,
    required this.filters,
    required this.filter,
    required this.onFilter,
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: ctl,
          builder: (context, v, _) => TextField(
            controller: ctl,
            onChanged: onSearch,
            textInputAction: TextInputAction.search,
            style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 15, color: c.ink)),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: c.paper,
              hintText: tr(hint),
              prefixIcon: Icon(Icons.search, color: c.muted),
              suffixIcon: v.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Limpar busca'),
                      icon: Icon(Icons.close, color: c.muted),
                      onPressed: () {
                        ctl.clear();
                        onSearch('');
                      },
                    ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.line)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.line)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (value, label) in filters)
            ChoiceChip(
              label: Text(tr(label)),
              selected: value == filter,
              onSelected: (_) => onFilter(value),
            ),
        ]),
      ]);
}
