part of 'game_page.dart';

/// Painel do editor de fases: abas Desenhar, Regras e Fase, propriedades do selecionado e ações.
extension _Editor on _GamePageState {
  // ---------- editor de fases ----------
  Widget _num(Palette c, String k, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(tr(text), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted))),
        const SizedBox(width: 6),
        SizedBox(
          width: 70,
          child: TextField(
            controller: _tg[k],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => g.setTarget(k, v),
            style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.ink)),
            decoration: InputDecoration(hintText: '—', isDense: true, border: OutlineInputBorder(borderSide: BorderSide(color: c.line))),
          ),
        ),
      ]);

  /// Fase nova: escolhe o modelo e abre o editor.
  /// Fase nova: sempre em branco, com chão (o chão liga e desliga no editor).
  void _newLevel(Palette c) => g.newLevel();

  /// Editor em três abas (Desenhar, Regras e Fase), com os passos da fase
  /// (desenhar, testar e vencer, salvar) no topo e Testar, Cancelar e Salvar
  /// sempre à vista.
  Widget _editorPanel(Palette c) {
    final lv = g.editLevel!;
    const tabs = ['Desenhar', 'Regras', 'Fase'];
    return Panel(c: c, accent: true, children: [
      _edSteps(c, lv),
      SegmentedButton<int>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap, padding: const EdgeInsets.symmetric(horizontal: 6)),
        segments: [
          for (final (i, t) in tabs.indexed) ButtonSegment(value: i, tooltip: tr(t), label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr(t), maxLines: 1))),
        ],
        selected: {_edTab},
        onSelectionChanged: (v) => _rebuild(() => _edTab = v.first),
      ),
      ...switch (_edTab) {
        0 => _edDraw(c, lv),
        1 => _edRules(c, lv),
        _ => _edLevel(c, lv),
      },
    ]);
  }

  /// Os três passos de uma fase nova, marcados conforme a pessoa avança:
  /// desenhar o cenário, testar e vencer (a fase fica verificada) e salvar.
  Widget _edSteps(Palette c, Level lv) {
    final drawn = lv.blocks.isNotEmpty ||
        lv.plats.isNotEmpty ||
        lv.hills.isNotEmpty ||
        lv.crates.isNotEmpty ||
        lv.lifts.isNotEmpty ||
        lv.seesaws.isNotEmpty ||
        lv.doors.isNotEmpty ||
        lv.magnets.isNotEmpty ||
        g.canEditUndo;
    final steps = [('Desenhar', drawn), ('Vencer', lv.verified), ('Salvar', false)];
    final next = steps.indexWhere((s) => !s.$2);
    return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, (name, done)) in steps.indexed) ...[
        if (i > 0) Icon(Icons.chevron_right, size: 16, color: c.muted),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(done ? Icons.check_circle : (i == next ? Icons.radio_button_checked : Icons.radio_button_unchecked),
              size: 16, color: done ? c.zone : (i == next ? c.accent : c.muted)),
          const SizedBox(width: 4),
          Text(tr(name),
              style: withSymbols(GoogleFonts.ibmPlexSans(
                  fontSize: 12.5, fontWeight: i == next ? FontWeight.w700 : FontWeight.w400, color: done ? c.zone : (i == next ? c.ink : c.muted)))),
        ]),
      ],
    ]));
  }

  /// Testar, Cancelar e Salvar: fora da rolagem, sempre à vista.
  Widget _editorActions(Palette c) => Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
        TB(c: c, small: true, label: 'Cancelar', onTap: _cancelEdit),
        TB(c: c, small: true, icon: Icons.play_arrow_rounded, label: 'Testar', tooltip: 'Jogar a fase como está, sem sair do editor', onTap: g.testEdit),
        TB(c: c, small: true, primary: true, icon: Icons.save_outlined, label: 'Salvar fase', onTap: g.saveEdit),
      ]);

  List<Widget> _edDraw(Palette c, Level lv) {
    Widget et(String id, String text, Widget sw) => TB(c: c, small: true, label: text, leading: sw, pressed: g.etool == id, onTap: () => g.setETool(id));
    Widget group(String title, List<Widget> tools) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          label(c, title),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: tools),
        ]);
    final hint = kEHints[g.etool];
    return [
      // ferramentas de mexer no que já existe, sempre no topo
      LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 250; // no celular deitado, sem os ícones
        return Row(children: [
        Expanded(child: TB(c: c, small: true, icon: wide ? Icons.ads_click : null, label: 'Ajustar', tooltip: 'Selecionar, mover e mudar o tamanho', pressed: g.etool == 'eselect', onTap: () => g.setETool('eselect'))),
        const SizedBox(width: 6),
        Expanded(child: TB(c: c, small: true, icon: wide ? Icons.delete_outline : null, label: 'Apagar', pressed: g.etool == 'edel', onTap: () => g.setETool('edel'))),
        IconBtn(c: c, icon: Icons.undo, tooltip: 'Desfazer', size: 32, onTap: g.canEditUndo ? g.editUndo : null),
        IconBtn(c: c, icon: Icons.redo, tooltip: 'Refazer', size: 32, onTap: g.canEditRedo ? g.editRedo : null),
      ]);
      }),
      // o que a ferramenta escolhida faz, inteiro (na barra de baixo ele pode ser cortado)
      if (hint != null)
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lightbulb_outline, size: 16, color: c.accent),
            const SizedBox(width: 6),
            Expanded(child: Text(tr(hint), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, color: c.ink)))),
          ]),
        ),
      if (g.selected != null) _selPanel(c),
      group('O essencial', [
        et('zone', 'Área de construção', Sw.sq(c.zone.withValues(alpha: .5))),
        et('goal', 'Meta', Sw.sq(c.goal.withValues(alpha: .5))),
        et('ball', 'Bola', Sw.dot(c.ball, c.ink)),
      ]),
      group('Terreno', [
        et('block', 'Bloco', Sw.sq(c.ground)),
        et('plat', 'Plataforma', Sw.bar(c.ground)),
        et('hill', 'Morro', const Icon(Icons.landscape_outlined, size: 18)),
      ]),
      group('Coisas que se mexem', [
        et('crate', 'Caixa solta', Sw.sq(c.crate)),
        et('lift', 'Elevador', Sw.bar(c.lift)),
        et('seesaw', 'Gangorra', Transform.rotate(angle: -.35, child: Sw.bar(c.lift))),
      ]),
      group('Portas e ímãs', [
        et('door', 'Porta', Sw.sq(c.door)),
        et('button', 'Botão', Sw.bar(c.door)),
        et('magN', 'Ímã fixo N', Sw.mag(c.mN, c.ink, 'N')),
        et('magS', 'Ímã fixo S', Sw.mag(c.mS, c.ink, 'S')),
      ]),
      // como as bordas de uma célula: cada botão fecha ou abre um lado
      group('Bordas da fase', [
        for (final (side, icon, label) in const [
          ('top', Icons.border_top, 'Em cima'),
          ('bottom', Icons.border_bottom, 'Embaixo'),
          ('left', Icons.border_left, 'Esquerda'),
          ('right', Icons.border_right, 'Direita'),
        ])
          TB(
            c: c,
            small: true,
            icon: icon,
            label: label,
            tooltip: g.sideClosed(side) ? 'Fechado: nada sai por aqui. Toque para abrir' : 'Aberto: a bola pode sair por aqui. Toque para fechar',
            pressed: g.sideClosed(side),
            onTap: () => g.toggleSide(side),
          ),
        for (final (icon, label, v) in const [
          (Icons.border_outer, 'Tudo fechado', {'top': true, 'bottom': true, 'left': true, 'right': true}),
          (Icons.border_clear, 'Tudo aberto', {'top': false, 'bottom': false, 'left': false, 'right': false}),
          (Icons.horizontal_rule, 'Só o chão', {'top': false, 'bottom': true, 'left': false, 'right': false}),
        ])
          TB(c: c, small: true, icon: icon, label: label, onTap: () => g.setSides(v)),
      ]),
      group('Bancada', [
        TB(c: c, small: true, icon: Icons.grid_4x4, label: 'Grade', tooltip: 'Encaixar de 20 em 20 cm (desligada: de 5 em 5)', pressed: g.egrid, onTap: g.toggleGrid),
        TB(c: c, small: true, icon: Icons.flip, label: 'Espelhar', tooltip: 'Inverter a fase da esquerda para a direita', onTap: g.mirrorLevel),
      ]),
    ];
  }

  /// Propriedades do elemento selecionado com a ferramenta Ajustar.
  Widget _selPanel(Palette c) {
    final s = g.esel!, o = g.selected!;
    const names = {
      'block': 'Bloco',
      'hill': 'Morro',
      'crate': 'Caixa solta',
      'door': 'Porta',
      'plat': 'Plataforma',
      'seesaw': 'Gangorra',
      'lift': 'Elevador',
      'magnet': 'Ímã fixo',
      'button': 'Botão',
      'zone': 'Área de construção',
      'goal': 'Meta',
      'ball': 'Bola',
    };
    final step = g.gridStep, single = const ['zone', 'goal', 'ball'].contains(s.kind);
    String m(double v) => '${fmt(v / 100)} m';
    Widget stepper(String name, String value, String prop, double d) => Row(children: [
          Expanded(child: Text(tr(name), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted)))),
          IconBtn(c: c, icon: Icons.remove, tooltip: 'Diminuir', size: 36, onTap: () => g.eAdjust(prop, -d)),
          SizedBox(width: 74, child: Text(value, textAlign: TextAlign.center, style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 13, color: c.ink)))),
          IconBtn(c: c, icon: Icons.add, tooltip: 'Aumentar', size: 36, onTap: () => g.eAdjust(prop, d)),
        ]);
    final rows = <Widget>[
      ...switch (o) {
        R r => [
            stepper('Posição x', m(r.x), 'x', step),
            stepper('Posição y', m(r.y), 'y', step),
            stepper('Largura', m(r.w), 'w', step),
            stepper('Altura', m(r.h), 'h', step),
          ],
        Lift l => [
            stepper('Largura', m(l.w), 'width', 20),
            stepper('Velocidade', '${fmt(l.speed / 100)} m/s', 'speed', 15),
            stepper('Atraso', '${fmt(l.delay, 1)} s', 'delay', .5),
            stepper('Posição x', m(math.min(l.a.x, l.b.x)), 'x', step),
            stepper('Posição y', m(math.min(l.a.y, l.b.y)), 'y', step),
            if (l.hasShaft)
              Text(tr('Vertical e no nível do chão: abre um poço embaixo.'), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 12.5, color: c.muted))),
          ],
        Seg sg => [
            Text('${fmt(dist(sg.a, sg.b) / 100)} m · ${(math.atan2(sg.a.y - sg.b.y, sg.b.x - sg.a.x) * 180 / math.pi).round()}°',
                style: withSymbols(GoogleFonts.ibmPlexMono(fontSize: 13, color: c.ink))),
            stepper('Posição x', m(math.min(sg.a.x, sg.b.x)), 'x', step),
            stepper('Posição y', m(math.min(sg.a.y, sg.b.y)), 'y', step),
            Align(
              alignment: Alignment.centerLeft,
              child: TB(c: c, small: true, icon: Icons.horizontal_rule, label: 'Deixar reto', onTap: () => g.eAdjust('level')),
            ),
          ],
        FixedMag mg => [
            Align(
              alignment: Alignment.centerLeft,
              child: TB(c: c, small: true, icon: Icons.swap_horiz, label: mg.pole == 'N' ? 'Polo: norte' : 'Polo: sul', onTap: () => g.eAdjust('pole')),
            ),
            stepper('Posição x', m(mg.x), 'x', step),
            stepper('Posição y', m(mg.y), 'y', step),
          ],
        Pt pt => [stepper('Posição x', m(pt.x), 'x', step), stepper('Posição y', m(pt.y), 'y', step)],
        _ => <Widget>[],
      },
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.accent.withValues(alpha: .5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(names[s.kind]!), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink)))),
          if (!single) IconBtn(c: c, icon: Icons.copy_all_outlined, tooltip: 'Duplicar', size: 36, onTap: g.eDuplicate),
          if (!single) IconBtn(c: c, icon: Icons.delete_outline, tooltip: 'Apagar', size: 36, onTap: g.eDelete),
        ]),
        ...rows,
      ]),
    );
  }

  List<Widget> _edRules(Palette c, Level lv) => [
        label(c, 'Peças permitidas'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (id, name, _, sw) in _pieces(c))
            FilterChip(
              avatar: sw,
              label: Text(tr(name), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.ink))),
              selected: g.editAllows(id),
              selectedColor: c.zone.withValues(alpha: .18),
              checkmarkColor: c.zone,
              backgroundColor: c.bg,
              side: BorderSide(color: c.line),
              onSelected: (_) => g.toggleAllowed(id),
            ),
        ]),
        label(c, 'Regras'),
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FilterChip(
            avatar: Icon(Icons.sports_baseball_outlined, size: 18, color: c.ink),
            label: Text(tr('Bola solta'), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.ink))),
            tooltip: tr('Nada pode ser preso à bola, e ela não liga motor de roda'),
            selected: lv.looseBall,
            selectedColor: c.zone.withValues(alpha: .18),
            checkmarkColor: c.zone,
            backgroundColor: c.bg,
            side: BorderSide(color: c.line),
            onSelected: (_) => g.toggleLooseBall(),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Orçamento (\$)'), style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: c.muted))),
            const SizedBox(width: 6),
            SizedBox(
              width: 80,
              child: TextField(
                controller: _budget,
                keyboardType: TextInputType.number,
                onChanged: g.setBudget,
                style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.ink)),
                decoration: InputDecoration(hintText: tr('sem'), isDense: true, border: OutlineInputBorder(borderSide: BorderSide(color: c.line))),
              ),
            ),
          ]),
        ]),
      ];

  List<Widget> _edLevel(Palette c, Level lv) {
    final armed = DateTime.now().difference(_delArmed).inMilliseconds < 3000;
    final ok = lv.verified;
    return [
      if (lv.basedOnCode != null) RemixCredit(c: c, lv: lv),
      TextField(
        controller: _name,
        maxLength: 40,
        onChanged: g.setEditName,
        style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 15, color: c.ink)),
        decoration: InputDecoration(labelText: tr('Nome da fase'), counterText: '', isDense: true, border: OutlineInputBorder(borderSide: BorderSide(color: c.line))),
      ),
      TextField(
        controller: _tip,
        maxLength: 160,
        minLines: 1,
        maxLines: 3,
        onChanged: g.setEditTip,
        style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 14, color: c.ink)),
        decoration: InputDecoration(
            labelText: tr('Dica para quem joga'), counterText: '', isDense: true, border: OutlineInputBorder(borderSide: BorderSide(color: c.line))),
      ),
      Row(children: [
        Icon(ok ? Icons.verified : Icons.help_outline, size: 20, color: ok ? c.zone : c.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(tr(ok ? 'Verificada: você venceu a fase do jeito que ela está.' : 'Não verificada: toque em Testar e vença uma vez.'),
              style: withSymbols(GoogleFonts.ibmPlexSans(fontSize: 13, color: ok ? c.zone : c.muted))),
        ),
      ]),
      label(c, 'Metas das medalhas'),
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _num(c, 't', 'Tempo (s)'),
        _num(c, 'n', 'Peças'),
        _num(c, 'c', 'Custo'),
        TB(
            c: c,
            small: true,
            icon: Icons.auto_awesome,
            label: 'Sugerir metas',
            tooltip: 'Pela sua melhor vitória no teste',
            onTap: g.bestForTargets == null ? null : g.suggestTargets),
      ]),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (g.canDeleteEdited) TB(c: c, small: true, icon: Icons.copy_outlined, label: 'Salvar como cópia', onTap: () => g.saveEdit(asCopy: true)),
        if (g.canDeleteEdited)
          TB(
              c: c,
              small: true,
              icon: Icons.delete_forever_outlined,
              label: armed ? (lv.id != null && g.progress.isPublished(lv.id!) ? 'Toque de novo: sai também da comunidade' : 'Toque de novo para excluir') : 'Excluir fase',
              onTap: () {
                if (!armed) {
                  _rebuild(() => _delArmed = DateTime.now());
                  Future.delayed(const Duration(seconds: 3), () => mounted ? _rebuild(() {}) : null);
                  return;
                }
                _delArmed = DateTime(0);
                // aberta pela Oficina ou pelo menu: volta para lá, não para a fase 1
                final fromMenu = g.editFromMenu;
                g.deleteEdited();
                if (fromMenu) {
                  // pop direto, como no Cancelar (o PopScope ainda vê o modo do editor)
                  final nav = Navigator.of(context);
                  if (nav.canPop()) nav.pop();
                }
              }),
      ]),
    ];
  }
}
