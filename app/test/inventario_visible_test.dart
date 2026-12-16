import 'package:coach/core/api.dart';
import 'package:coach/equipo/inventario_modelos.dart';
import 'package:coach/liga/buscador_liga.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter_test/flutter_test.dart';

/// Inventario para quien no es Pivot (Victor, 2026-12-15): se ve solo si tiene
/// un préstamo activo propio o si su equipo presta equipamiento.
void main() {
  test('Visible para quien no es Pivot solo con préstamo activo o si se presta', () {
    final s = Sesion(Api())..nombre = 'ana';
    final repo = InventarioRepo(s);
    expect(repo.visible, isTrue); // sin reglas, se presta en casos excepcionales.
    repo.reglaPrestamo = 'no';
    expect(repo.visible, isFalse);
    repo.prestamos = [
      Prestamo({'estado': 'activo', 'mio': true}),
    ];
    expect(repo.visible, isTrue);
    repo.prestamos = [
      Prestamo({'estado': 'activo', 'mio': false}),
    ];
    expect(repo.visible, isFalse);
    s.adminToken = 'T';
    s.esAdmin = true;
    expect(repo.visible, isTrue); // los Pivots siguen como están.
  });

  test('El buscador de Liga oculta Inventario cuando la sección no se muestra', () {
    expect(const PermisosBuscador(inventario: false).permite(AccesoLiga.inventario), isFalse);
    expect(const PermisosBuscador(inventario: false).permite(AccesoLiga.emergencia), isFalse);
    expect(const PermisosBuscador().permite(AccesoLiga.inventario), isTrue);
  });
}
