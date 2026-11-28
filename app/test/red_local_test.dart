import 'package:coach/marcador/red_local_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('anfitrión reparte eventos, rechaza el código malo y sube a la nube', () async {
    final subidos = <String>[];
    final a = ServidorMarcadorLocal(
      nube: (desde, evs) async {
        subidos.addAll(evs.map((e) => '${e['uid']}'));
        return {'exito': true, 'eventos': const []};
      },
      ahora: () => DateTime.utc(2026, 11, 28),
      partido: () => {'nombre': 'A vs B'},
    )..puerto = 18787;
    await a.iniciar();
    final ev = {'uid': 'x1', 'tipo': 'jam_inicio', 'datos': {}, 't': '2026-11-28T00:00:00Z'};
    final malo = await pedirLocal('127.0.0.1:18787', {
      'codigo': '0',
      'desde': 0,
      'eventos': [ev],
    });
    expect(malo['exito'], isFalse);
    final r = await pedirLocal('127.0.0.1:18787', {
      'codigo': a.codigo,
      'desde': 0,
      'eventos': [ev, ev],
    });
    expect(r['exito'], isTrue);
    expect((r['eventos'] as List).length, 1);
    expect(a.sinSubir, 1);
    await Future<void>.delayed(const Duration(milliseconds: 3300));
    expect(subidos, ['x1']);
    expect(a.sinSubir, 0);
    await a.detener();
  });
}
