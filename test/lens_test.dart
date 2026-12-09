import 'package:flutter_test/flutter_test.dart';
import 'package:geringonca/core/model.dart';
import 'package:geringonca/game/oficina_game.dart';

void main() {
  test('lupa: o campo cobre um pouco mais que a maior roda, e sempre amplia', () {
    // u: unidades da bancada por pixel (1 no computador, ~2,5 no celular deitado)
    for (final u in [1.0, 1.6, 2.5]) {
      for (final z in [1.0, 1.5, 2.0]) {
        final l = lensSize(z, u);
        final field = l.r / l.scale; // raio do que aparece dentro da lupa, na bancada
        expect(field, greaterThan(kWheelMaxR * 1.1), reason: 'u=$u z=$z');
        expect(field, lessThanOrEqualTo(kWheelMaxR * 1.2 + 1e-9), reason: 'u=$u z=$z');
        expect(l.scale, greaterThan(z), reason: 'amplia além da câmera (u=$u z=$z)');
        expect(l.r, lessThanOrEqualTo(kH * .3 + 54 * u), reason: 'cabe na bancada');
      }
    }
    // com a câmera no zoom máximo, a lupa ainda amplia
    expect(lensSize(4, 1).scale, greaterThan(4));
  });
}
