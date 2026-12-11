import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reglas sin conexión (Victor, 2026-12-11): la última respuesta de las reglas
/// se guarda en el teléfono y se devuelve cuando no hay red.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la última respuesta de reglasLiga se muestra sin conexión', () async {
    SharedPreferences.setMockInitialValues({});
    final api = Api(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'exito': true,
            'gestiona': false,
            'tarjetas': [
              {'id': 'cuota', 'titulo': 'Cuota y pagos'},
            ],
            'usadas': const [],
            'mesPasado': 'noviembre',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    )..token = 'A';
    final online = await api.get('reglasLiga');
    expect(online['tarjetas'], hasLength(1));
    expect(api.usoGuardado.value, isFalse);

    // La copia se guarda sin esperar la respuesta: se espera a que esté.
    final prefs = await SharedPreferences.getInstance();
    var guardada = prefs.getKeys().where((k) => k.contains('.reglasLiga.')).toList();
    for (var i = 0; i < 100 && guardada.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      guardada = prefs.getKeys().where((k) => k.contains('.reglasLiga.')).toList();
    }
    expect(guardada, isNotEmpty);

    final sinRed = Api(client: MockClient((_) async => throw Exception('sin red')))..token = 'A';
    final copia = await sinRed.get('reglasLiga');
    expect('${copia['tarjetas']?[0]?['titulo']}', 'Cuota y pagos');
    expect(sinRed.usoGuardado.value, isTrue);
  });
}
