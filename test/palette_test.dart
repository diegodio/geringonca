// Contraste dos textos: cores que levam informação em texto precisam de pelo
// menos 4,5:1 contra o fundo e o papel, nos dois temas (WCAG 2.2, 1.4.3).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/game/palette.dart';

double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  for (final (name, p) in [
    ('claro', Palette.light),
    ('escuro', Palette.dark),
  ]) {
    test('tema $name: textos com contraste de pelo menos 4,5:1', () {
      final texts = {
        'ink': p.ink,
        'muted': p.muted,
        'accent': p.accent,
        'goalText': p.goalText,
        'zoneText': p.zoneText,
      };
      for (final MapEntry(:key, :value) in texts.entries) {
        for (final (bgName, bg) in [('bg', p.bg), ('paper', p.paper)]) {
          expect(
            contrast(value, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$key sobre $bgName',
          );
        }
      }
    });
  }
}
