import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/i18n.dart';
import '../core/model.dart';
import '../game/palette.dart';

/// Crédito de remix: «Remixada de "nome da fase" por autor#código».
/// Com [onOriginal]/[onAuthor], o nome e o autor viram links; remixes feitos
/// antes de a fase guardar o autor mostram só a fase de origem.
class RemixCredit extends StatelessWidget {
  final Palette c;
  final Level lv;
  final VoidCallback? onOriginal, onAuthor;
  const RemixCredit({super.key, required this.c, required this.lv, this.onOriginal, this.onAuthor});

  @override
  Widget build(BuildContext context) {
    final text = withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13.5, color: c.muted));
    Widget link(String s, VoidCallback? onTap) {
      final style = withSymbols(
        GoogleFonts.ibmPlexSans(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: onTap == null ? c.ink : c.accent,
          decoration: onTap == null ? null : TextDecoration.underline,
          decorationColor: c.accent,
        ),
      );
      final t = Text(s, style: style);
      return onTap == null
          ? t
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(4),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: t),
            );
    }

    final name = (lv.basedOnName ?? '').trim();
    final author = lv.basedOnAuthor;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      runSpacing: 2,
      children: [
        Icon(Icons.call_split, size: 18, color: c.muted),
        Text(tr('Remixada de'), style: text),
        link('"${name.isEmpty ? tr('Sem nome') : name}"', onOriginal),
        if (author != null) ...[Text(tr('por'), style: text), link(author, (lv.basedOnTag ?? '').isEmpty ? null : onAuthor)],
      ],
    );
  }
}
