import 'dart:io';

import 'package:coach/core/api.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/tareas_modelos.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _tarea({required String id, int libres = 1, List<Map<String, dynamic>> asignados = const []}) => {
  'idTarea': id,
  'titulo': id,
  'puntos': 2,
  'cuposTotales': libres + asignados.length,
  'cuposLibres': libres,
  'asignados': asignados,
};

Map<String, dynamic> _persona(String nombre, String estado) => {
  'nombre': nombre,
  'nombreDerby': '',
  'fotoPerfil': '',
  'estado': estado,
  'idAsignacion': 'a-$nombre-$estado',
};

TareasRepo _repo(String yo) {
  final s = Sesion(Api())..nombre = yo;
  return TareasRepo.de(s);
}

void main() {
  test('una tarea con asignación aprobada no se ofrece de nuevo', () {
    final aprobada = Tarea(_tarea(id: 'aprobada', libres: 1, asignados: [_persona('QA Coach', 'aprobada')]));
    final libre = Tarea(_tarea(id: 'libre', libres: 1));
    // Respuesta vieja del servidor (sin `aprobada` en `asignados`): la tarea
    // igual tiene que quedar fuera para quien ya la hizo.
    final vieja = Tarea(_tarea(id: 'vieja', libres: 1));

    expect(aprobada.tiene('QA Coach'), isTrue);
    expect(aprobada.personas.single.estado, 'aprobada');

    final coach = _repo('QA Coach')
      ..tablero = [aprobada, libre, vieja]
      ..terminadas = [
        MiTarea({'estado': 'aprobada', 'tarea': _tarea(id: 'vieja')}),
      ];
    expect(coach.disponibles.map((t) => t.id).toList(), ['libre']);

    // Para otra persona sigue disponible: la restricción es para quien ya la
    // hizo, no para el resto.
    final mes = _repo('QA Mes')..tablero = [aprobada, libre];
    expect(mes.disponibles.map((t) => t.id).toList(), containsAll(['aprobada', 'libre']));

    // La misma regla, sin depender del repositorio.
    expect(TareasRepo.tareasParaTomar([aprobada, libre], 'QA Coach', yaHechas: {'vieja'}).map((t) => t.id).toList(), ['libre']);
  });

  test('el cron no expira una tarea con asignación hecha', () {
    final sql = File('../supabase/migrations/20261214090000_cron_tareas_no_expira_hechas.sql').readAsStringSync();
    // Se desagenda y se vuelve a agendar el job de las 6:00.
    expect(sql, contains("cron.unschedule('marcar-tareas-vencidas')"));
    expect(sql, contains('cron.schedule('));
    // La regla: la tarea solo se expira si no tiene ninguna asignación viva.
    expect(sql, contains('NOT EXISTS'));
    expect(sql, contains("'iniciada'"));
    expect(sql, contains("'pendiente_revision'"));
    expect(sql, contains("'aprobada'"));
    // No toca filas ni montos ya pagados.
    expect(sql, isNot(contains('DELETE FROM tareas')));
    expect(sql, isNot(contains('INSERT INTO')));
    final bloque = RegExp(r'UPDATE tareas[\s\S]*?\$\$', caseSensitive: false).firstMatch(sql)?.group(0) ?? '';
    expect(bloque, contains("SET estado = 'expirada'"));
    expect(bloque, contains('NOT EXISTS'));
  });
}
