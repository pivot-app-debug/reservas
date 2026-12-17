import 'package:coach/pivots/categorias_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Textos de reglas que dicen lo que hace el código (Victor, 2026-12-17).
void main() {
  test('puntos por asistencia con unidad y coma decimal', () {
    expect(textoPuntosVersion({'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': true}), 'suma 1 punto a tiempo y 0,5 puntos si llegas tarde');
    expect(textoPuntosVersion({'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': false}), 'suma 1 punto a tiempo; llegar tarde no suma');
    expect(textoPuntosVersion({'aTiempo': 0, 'tarde': 0, 'tardeCuenta': true}), 'no suma puntos por asistencia');
  });

  test('el corte automático no promete un día fijo y la revisión respeta autoAprobar', () {
    final auto = textoCorteExplicacion('auto', 1, 7);
    expect(auto, contains('cuando la liga recalcula'));
    expect(auto, isNot(contains('día 1')));
    expect(auto, contains('Las asistencias y los puntos que ya contaron no se recalculan'));
    expect(auto, isNot(contains('Lo ya cobrado')));

    final revisarAuto = textoCorteExplicacion('revisar', 1, 7, true);
    expect(revisarAuto, contains('se aplican los cambios que no se revisaron'));
    expect(revisarAuto, contains('Las asistencias y los puntos que ya contaron no se recalculan'));

    final revisarManual = textoCorteExplicacion('revisar', 1, 7, false);
    expect(revisarManual, contains('hasta que un Pivot lo apruebe'));
    expect(revisarManual, isNot(contains('se aplican los cambios que no se revisaron')));
  });
}
