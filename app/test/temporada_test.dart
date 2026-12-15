import 'package:coach/eventos/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Temporada.desdeFila lee reinicia de reglas', () {
    final conReinicio = Temporada.desdeFila({
      'id': '1',
      'nombre': 'Vacaciones',
      'fecha_inicio': '2026-12-20',
      'fecha_fin': '2027-01-05',
      'reglas': {'congela': true, 'reinicia': true},
    });
    expect(conReinicio, isNotNull);
    expect(conReinicio!.congela, isTrue);
    expect(conReinicio.reinicia, isTrue);

    final sinReinicio = Temporada.desdeFila({
      'id': '2',
      'nombre': 'Pausa',
      'fecha_inicio': '2026-12-20',
      'fecha_fin': '2027-01-05',
      'reglas': {'congela': true},
    });
    expect(sinReinicio, isNotNull);
    expect(sinReinicio!.congela, isTrue);
    expect(sinReinicio.reinicia, isFalse);

    final sigueContando = Temporada.desdeFila({
      'id': '3',
      'nombre': 'Sigue',
      'fecha_inicio': '2026-12-20',
      'fecha_fin': '2027-01-05',
      'reglas': {'congela': false, 'reinicia': false},
    });
    expect(sigueContando, isNotNull);
    expect(sigueContando!.congela, isFalse);
    expect(sigueContando.reinicia, isFalse);
  });
}
