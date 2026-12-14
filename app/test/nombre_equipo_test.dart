import 'package:coach/core/nombre_equipo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('El mismo nombre de equipo no cambia por mayúsculas, tildes ni espacios', () {
    final base = normalizarNombreEquipo('Equipo Mes');
    expect(normalizarNombreEquipo('equipo mes'), base);
    expect(normalizarNombreEquipo('Equipo  Mes '), base);
    expect(normalizarNombreEquipo('  EQUIPO   MES  '), base);
    expect(normalizarNombreEquipo('Equipo Més'), base);
  });

  test('Dos nombres distintos de equipo no se consideran el mismo', () {
    expect(normalizarNombreEquipo('Equipo Mes'), isNot(normalizarNombreEquipo('Equipo Mes 2')));
  });
}
