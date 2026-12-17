// Selos das fases da comunidade: um retorno pronto, sem texto livre (nada para
// moderar). Quem venceu a fase marca os que quiser; cada selo conta uma vez por pessoa.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/i18n.dart';
import '../game/palette.dart';

/// (código no banco, nome, ícone)
const kSeals = <(String, String, IconData)>[
  ('criativa', 'Criativa', Icons.lightbulb_outline),
  ('dificil', 'Difícil', Icons.fitness_center),
  ('engracada', 'Engraçada', Icons.sentiment_very_satisfied_outlined),
  ('caprichada', 'Caprichada', Icons.auto_awesome_outlined),
];

/// Nome de um selo (já traduzido).
String sealName(String seal) => tr(kSeals.firstWhere((s) => s.$1 == seal, orElse: () => (seal, seal, Icons.label_outline)).$2);

IconData sealIcon(String seal) => kSeals.firstWhere((s) => s.$1 == seal, orElse: () => (seal, seal, Icons.label_outline)).$3;

/// O selo mais marcado de uma fase (nulo se nenhum).
String? topSeal(Map<String, int> counts) {
  String? best;
  for (final (s, _, _) in kSeals) {
    if ((counts[s] ?? 0) > (counts[best] ?? 0)) best = s;
  }
  return best;
}

/// Os selos de uma fase com as contagens. Com [onToggle], a pessoa marca e
/// desmarca os seus ([mine]); sem ele, mostra só os que já foram marcados.
class SealBar extends StatelessWidget {
  final Palette c;
  final Map<String, int> counts;
  final Set<String> mine;
  final void Function(String seal, bool on)? onToggle;
  const SealBar({super.key, required this.c, required this.counts, this.mine = const {}, this.onToggle});

  @override
  Widget build(BuildContext context) {
    final shown = onToggle != null ? kSeals : kSeals.where((s) => (counts[s.$1] ?? 0) > 0).toList();
    String text(String id, String name) => (counts[id] ?? 0) > 0 ? '${tr(name)} · ${counts[id]}' : tr(name);
    if (onToggle == null) {
      return Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (id, name, icon) in shown)
          Chip(
            visualDensity: VisualDensity.compact,
            avatar: Icon(icon, size: 16, color: c.accent),
            label: Text(text(id, name), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, color: c.ink))),
            backgroundColor: c.bg,
            side: BorderSide(color: c.line),
          ),
      ]);
    }
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final (id, name, icon) in shown)
        FilterChip(
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
          selected: mine.contains(id),
          avatar: Icon(icon, size: 16, color: mine.contains(id) ? c.accent : c.muted),
          label: Text(text(id, name),
              style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, fontWeight: mine.contains(id) ? FontWeight.w700 : FontWeight.w400, color: c.ink))),
          tooltip: tr(mine.contains(id) ? 'Tirar o selo' : 'Marcar o selo'),
          backgroundColor: c.bg,
          selectedColor: c.accent.withValues(alpha: .16),
          side: BorderSide(color: mine.contains(id) ? c.accent : c.line),
          onSelected: (on) => onToggle!(id, on),
        ),
    ]);
  }
}
