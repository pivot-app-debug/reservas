import 'package:coach/pivots/categorias_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Textos de reglas que dicen lo que hace el código (Victor, 2026-12-17).
void main() {
  test('puntos por asistencia con unidad y coma decimal', () {
    expect(textoPuntosVersion({'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': true}), 'suma 1 punto a tiempo y 0,5 puntos si llegas tarde');
    expect(textoPuntosVersion({'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': false}), 'suma 1 punto a tiempo; llegar tarde no suma');
    expect(textoPuntosVersion({'aTiempo': 0, 'tarde': 0, 'tardeCuenta': true}), 'no suma puntos por asistencia');
  });

  // Sin repetir el modo ni lo que no se recalcula (Victor, 18-12-2026).
  test('el corte automático no agrega texto y la revisión respeta autoAprobar', () {
    expect(textoCorteExplicacion('auto', 1, 7), isEmpty);

    final revisarAuto = textoCorteExplicacion('revisar', 1, 7, true);
    expect(revisarAuto, contains('se aplica lo que no se revisó'));
    expect(revisarAuto, isNot(contains('no se recalculan')));

    final revisarManual = textoCorteExplicacion('revisar', 1, 7, false);
    expect(revisarManual, contains('hasta que un Pivot lo apruebe'));
    expect(revisarManual, isNot(contains('se aplica lo que no se revisó')));
  });
}
