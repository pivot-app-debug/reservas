import 'package:coach/eventos/partido_juego.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('paredes: la que deja menos puntos del rival va primero', () {
    final j = JuegoPartido({
      'partido': {'rival': 'Rival'},
      'roster': [
        for (final u in ['a', 'b', 'c', 'd', 'e', 'f']) {'username': u, 'nombre': u.toUpperCase()},
      ],
      'jams': [
        {
          'periodo': 1,
          'jam': 1,
          'jammer': 'f',
          'pivot': 'a',
          'blockers': ['b', 'c'],
          'puntos': 8,
          'puntos_rival': 0,
          'lead': 'nuestro',
        },
        {
          'periodo': 1,
          'jam': 2,
          'jammer': 'f',
          'pivot': 'd',
          'blockers': ['e', 'c'],
          'puntos': 0,
          'puntos_rival': 12,
        },
        {
          'periodo': 1,
          'jam': 3,
          'jammer': 'e',
          'pivot': 'b',
          'blockers': ['a', 'c'],
          'puntos': 4,
          'puntos_rival': 2,
        },
      ],
      'faltas': [
        {'id': '1', 'periodo': 1, 'jam': 1, 'username': 'c', 'codigo': 'B'},
        {'id': '2', 'periodo': 1, 'jam': 3, 'username': 'c', 'codigo': 'X'},
      ],
    });
    expect(j.puntos, 12);
    expect(j.puntosRival, 14);
    final w = j.paredes;
    expect(w.first.personas, ['a', 'b', 'c']);
    expect(w.first.jams, 2);
    expect(w.first.promedio, 1.0);
    expect(w.last.promedio, 12.0);
    expect(j.faltasDe('c'), 2);
    expect(j.jam(1, 2)!.enPista, ['f', 'd', 'e', 'c']);
  });
}
