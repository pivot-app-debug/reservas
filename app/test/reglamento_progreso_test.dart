import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:coach/reglamento/reglamento_datos.dart';
import 'package:coach/reglamento/reglamento_progreso.dart';

/// El avance del Reglamento (Victor, 2026-12-09): barras por rol, porcentajes,
/// siguiente paso y la estructura que se guarda en el teléfono.
void main() {
  final r = Reglamento.desdeJson(jsonDecode(File('assets/reglamento.json').readAsStringSync()) as Map<String, dynamic>);
  final jammer = planesPara(r, ['Jammer']).single;

  /// Llena la parte de pruebas de un plan con respuestas correctas.
  AvanceRol completo(PlanRol plan) {
    final rol = AvanceRol(leidos: {...plan.secciones});
    final caso = casosDelPlan(r, plan).first;
    for (var i = 0; i < plan.metaAciertos; i++) {
      rol.pruebas.add(RespuestaPrueba(caso.seccion, true, DateTime(2026, 12, 1)));
    }
    return rol;
  }

  test('cada rol de la ficha tiene su plan, con capítulos que existen', () {
    final planes = planesPara(r, ['Jammer', 'Pivot', 'Blocker', 'Bench', 'Coach', 'SO', 'NSO']);
    expect(planes.map((p) => p.nombre), ['Jammer', 'Pivot', 'Blocker', 'Bench', 'Coach', 'SO', 'NSO']);
    for (final plan in planes) {
      expect(plan.secciones, isNotEmpty);
      expect(plan.metaAciertos, inInclusiveRange(3, 12));
      for (final s in plan.secciones) {
        expect(r.secciones['reglas:$s'], isNotNull, reason: '${plan.nombre} pide la sección $s');
      }
    }
    expect(planesPara(r, ['Jammer', 'jammer']).length, 1, reason: 'sin barras repetidas');
  });

  test('sin roles hay una barra general y un rol desconocido usa los capítulos generales', () {
    final general = planesPara(r, const []).single;
    expect(general.clave, 'general');
    expect(general.nombre, 'Reglamento');
    expect(general.secciones.length, greaterThan(10));
    expect(general.cubre('4.1.1'), isTrue);
    expect(planesPara(r, ['Capitana']).single.secciones, general.secciones);
  });

  test('la barra va mitad por lecturas y mitad por aciertos', () {
    var p = CalculoReglamento.calcular(jammer, AvanceRol());
    expect(p.porcentaje, 0);
    expect(p.capitulosPendientes, jammer.secciones);

    final rol = AvanceRol(leidos: {...jammer.secciones});
    p = CalculoReglamento.calcular(jammer, rol);
    expect(p.porcentaje, 50);
    expect(p.parteLecturas, 1);
    expect(p.partePruebas, 0);
    expect(p.completo, isFalse);

    final lleno = completo(jammer);
    p = CalculoReglamento.calcular(jammer, lleno);
    expect(p.porcentaje, 100);
    expect(p.completo, isTrue);
    expect(p.faltanAciertos, 0);
  });

  test('una respuesta solo cuenta para el plan que cubre su capítulo', () {
    final planes = planesPara(r, ['Jammer', 'Blocker']);
    final deJammer = planes.first;
    final deBlocker = planes.last;
    final seccion = deJammer.secciones.firstWhere((s) => !deBlocker.cubre(s));
    final avance = AvanceRol(pruebas: [RespuestaPrueba(seccion, true, DateTime(2026, 12, 9))]);
    expect(CalculoReglamento.calcular(deJammer, avance).aciertos, 1);
    expect(CalculoReglamento.calcular(deBlocker, avance).aciertos, 0);
  });

  test('leer una subsección completa el capítulo que la incluye', () {
    final general = planesPara(r, const []).single;
    final rol = AvanceRol(leidos: {'4.1.1'});
    final p = CalculoReglamento.calcular(general, rol);
    expect(p.capitulosPendientes, isNot(contains('4.1')));
    expect(p.leidos, 1);
  });

  test('el siguiente paso es leer, después probar y al final repasar', () {
    var progresos = [CalculoReglamento.calcular(jammer, AvanceRol())];
    var paso = siguientePaso(progresos)!;
    expect(paso.tipo, PasoSiguienteTipo.leer);
    expect(paso.capitulo, jammer.secciones.first);

    progresos = [CalculoReglamento.calcular(jammer, AvanceRol(leidos: {...jammer.secciones}))];
    paso = siguientePaso(progresos)!;
    expect(paso.tipo, PasoSiguienteTipo.prueba);
    expect(paso.progreso.faltanAciertos, greaterThan(0));

    final lleno = completo(jammer)..completadoEn = DateTime(2026, 11, 1);
    progresos = [CalculoReglamento.calcular(jammer, lleno)];
    paso = siguientePaso(progresos, hoy: DateTime(2026, 12, 9))!;
    expect(paso.tipo, PasoSiguienteTipo.repasar);
    expect(paso.repasoPendiente, isTrue);
    expect(paso.progreso.diasSinRepaso(DateTime(2026, 12, 9)), 38);

    final reciente = completo(jammer)..completadoEn = DateTime(2026, 12, 8);
    paso = siguientePaso([CalculoReglamento.calcular(jammer, reciente)], hoy: DateTime(2026, 12, 9))!;
    expect(paso.tipo, PasoSiguienteTipo.repasar);
    expect(paso.repasoPendiente, isFalse);
  });

  test('el total es el promedio de las barras', () {
    final planes = planesPara(r, ['Jammer', 'Blocker']);
    final progresos = [
      CalculoReglamento.calcular(planes.first, completo(planes.first)),
      CalculoReglamento.calcular(planes.last, AvanceRol()),
    ];
    expect(porcentajeTotal(progresos), 50);
    expect(porcentajeTotal(const []), 0);
  });

  test('el repaso usa los escenarios del libro de casos del rol', () {
    final casos = casosDelPlan(r, jammer);
    expect(casos, isNotEmpty);
    expect(casos.every((c) => jammer.cubre(c.seccion)), isTrue);
    final otro = casosDelPlan(r, planesPara(r, ['NSO']).single);
    expect(otro, isNotEmpty);
    expect(otro.any((c) => casos.any((x) => x.id == c.id)), isFalse);
  });

  test('el avance va y vuelve del JSON que se guarda por persona y rol', () {
    final a = AvanceReglamento(modo: true);
    a.rol('jammer')
      ..leidos.addAll({'2.2.2', '3.1'})
      ..pruebas.add(RespuestaPrueba('2.2.2', true, DateTime(2026, 12, 9)))
      ..pruebas.add(RespuestaPrueba('3.1', false, DateTime(2026, 12, 9)))
      ..completadoEn = DateTime(2026, 12, 9)
      ..ultimoRepaso = DateTime(2026, 12, 10);
    final texto = jsonEncode(a.aJson());
    final b = AvanceReglamento.desdeJson(texto);
    expect(b.modo, isTrue);
    final rol = b.rol('jammer');
    expect(rol.leidos, {'2.2.2', '3.1'});
    expect(rol.pruebas.length, 2);
    expect(rol.pruebas.first.acierto, isTrue);
    expect(rol.pruebas.first.fecha, DateTime(2026, 12, 9));
    expect(rol.completadoEn, DateTime(2026, 12, 9));
    expect(rol.ultimoRepaso, DateTime(2026, 12, 10));
  });

  test('un JSON roto no rompe el avance', () {
    final a = AvanceReglamento.desdeJson('{esto no es json');
    expect(a.modo, isFalse);
    expect(a.roles, isEmpty);
    expect(AvanceReglamento.desdeJson('{"modo": true, "roles": {"jammer": {}}}').rol('jammer').leidos, isEmpty);
  });
}
