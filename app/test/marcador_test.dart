import 'package:coach/marcador/motor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 6, 15);
  var n = 0;
  EventoMarcador ev(int seg, String tipo, [Map<String, dynamic> datos = const {}]) => EventoMarcador(
    uid: 'e${n++}',
    tipo: tipo,
    datos: datos,
    t: t0.add(Duration(seconds: seg)),
  );
  const cfg = ConfigMarcador();

  test('relojes de periodo, jam y line-up', () {
    final evs = [
      ev(0, 'jam_inicio'),
      ev(90, 'jam_fin', {'motivo': 'llamado'}),
    ];
    final s = reconstruir(evs, cfg);
    expect(s.periodo, 1);
    expect(s.jam, 1);
    expect(s.fase, Fase.lineup);
    // 90 s de jam + 20 s de line-up: el periodo sigue corriendo.
    expect(s.periodoRestante(t0.add(const Duration(seconds: 110))), const Duration(minutes: 28, seconds: 10));
    expect(s.lineupTranscurrido(t0.add(const Duration(seconds: 110))), const Duration(seconds: 20));
  });

  test('el jam termina solo a los 2 minutos', () {
    final evs = [ev(0, 'jam_inicio'), ev(150, 'jam_inicio')];
    final s = reconstruir(evs, cfg);
    expect(s.jam, 2);
    expect(s.jams.first.motivoFin, 'tiempo');
  });

  test('tiempo muerto detiene el periodo y se cuenta', () {
    final evs = [
      ev(0, 'jam_inicio'),
      ev(60, 'jam_fin'),
      ev(70, 'tiempo_muerto', {'tipo': 'equipo', 'equipo': 1}),
      ev(130, 'tiempo_fin'),
    ];
    final s = reconstruir(evs, cfg);
    expect(s.tiemposQuedan(1), 2);
    // 70 s corridos antes del tiempo; 10 s más de line-up después.
    expect(s.periodoRestante(t0.add(const Duration(seconds: 140))), const Duration(minutes: 28, seconds: 40));
  });

  test('puntos, lead y anular', () {
    final p = ev(10, 'puntos', {'equipo': 0, 'delta': 4});
    final evs = [
      ev(0, 'jam_inicio'),
      ev(5, 'lead', {'equipo': 1}),
      p,
      ev(20, 'puntos', {'equipo': 1, 'delta': 3}),
      ev(25, 'anular', {'uid': p.uid}),
    ];
    final s = reconstruir(evs, cfg);
    expect(s.puntos, [0, 3]);
    expect(s.jamActual!.lead, 1);
  });

  test('una falta es un solo hecho aunque la caja la siente primero', () {
    final evs = [
      ev(0, 'jam_inicio'),
      ev(10, 'caja_entra', {'equipo': 0, 'numero': '12'}),
      ev(15, 'falta', {'equipo': 0, 'numero': '12', 'codigo': 'B'}),
    ];
    final s = reconstruir(evs, cfg);
    expect(s.faltasDe(0, '12').length, 1);
    expect(s.faltasDe(0, '12').single.codigo, 'B');
    // 30 s por falta, solo con el jam corriendo.
    expect(s.cajaRestante(s.caja.single, t0.add(const Duration(seconds: 30))), const Duration(seconds: 10));
  });

  test('la caja se vincula a la falta ya anotada y se cumple al salir', () {
    final evs = [
      ev(0, 'jam_inicio'),
      ev(5, 'falta', {'equipo': 1, 'numero': '7', 'codigo': 'X'}),
      ev(8, 'caja_entra', {'equipo': 1, 'numero': '7'}),
      ev(40, 'caja_sale', {'equipo': 1, 'numero': '7'}),
    ];
    final s = reconstruir(evs, cfg);
    expect(s.faltas.length, 1);
    expect(s.faltas.single.cumplida, isTrue);
    expect(s.caja, isEmpty);
  });

  test('periodo en cero termina el periodo al terminar el jam', () {
    final evs = [
      ev(0, 'jam_inicio'),
      ev(1, 'ajuste_periodo', {'ms': 30000}),
      ev(60, 'jam_fin'),
    ];
    final s = reconstruir(evs, cfg);
    expect(s.fase, Fase.intermedio);
    final s2 = reconstruir([...evs, ev(1000, 'jam_inicio')], cfg);
    expect(s2.periodo, 2);
    expect(s2.jam, 1);
  });

  test('line-up para el jam que viene y pasadas', () {
    final evs = [
      ev(0, 'lineup', {
        'equipo': 0,
        'jammer': '12',
        'pivot': '7',
        'blockers': ['3', '45', '9'],
      }),
      ev(5, 'jam_inicio'),
      ev(30, 'pasada', {'equipo': 0, 'puntos': 4}),
      ev(50, 'pasada', {'equipo': 0, 'puntos': 3}),
      ev(60, 'lineup', {
        'equipo': 1,
        'jammer': '88',
        'blockers': ['1', '2', '3', '4'],
        'sinPivot': true,
      }),
    ];
    final s = reconstruir(evs, cfg);
    final j = s.jamActual!;
    expect(j.lineups[0]!.jammer, '12');
    expect(j.lineups[1]!.sinPivot, isTrue);
    expect(j.pasadas[0], [4, 3]);
    expect(s.puntos, [7, 0]);
  });
}
