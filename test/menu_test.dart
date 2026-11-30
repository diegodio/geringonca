// Tela inicial com as opções; as fases ficam numa tela própria.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:geringonca/game/controller.dart';
import 'package:geringonca/game/storage.dart';
import 'package:geringonca/ui/menu_page.dart';

Future<void> _frames(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(() async => initializeForge2D());

  for (final (name, size) in [('em pé', const Size(412, 915)), ('deitado', const Size(915, 412))]) {
    testWidgets('celular $name: a tela inicial mostra as opções, não as fases', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final g = GameController(Store(null));
      await t.pumpWidget(MaterialApp(home: MenuPage(g: g)));
      await _frames(t, 5);
      for (final s in ['Fases', 'Criar fase', 'Tutorial', 'Como jogar']) {
        expect(find.text(s), findsWidgets, reason: s);
      }
      expect(find.textContaining('CAPÍTULO'), findsNothing, reason: 'sem parede de fases na primeira tela');
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      await t.tap(find.text('Fases'));
      await _frames(t, 30);
      expect(find.byType(LevelsPage), findsOneWidget);
      expect(find.textContaining('CAPÍTULO'), findsWidgets);
      await t.tap(find.byTooltip('Voltar'));
      await _frames(t, 30);
      expect(find.byType(LevelsPage), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
