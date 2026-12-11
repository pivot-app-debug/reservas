import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/cola_offline.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// QA-019, QA-020 y QA-021 (DeepSeek, 2026-12-10).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('lo que el servidor rechaza queda en rechazos y se puede cerrar', () async {
    final api = Api(
      client: MockClient(
        (_) async =>
            http.Response(jsonEncode({'exito': false, 'error': 'El evento se canceló.'}), 200, headers: {'content-type': 'application/json; charset=utf-8'}),
      ),
    )..token = 'A';
    final cola = ColaOffline(api);
    await cola.encolar('marcarAsistenciaUsuario', {'idEvento': '1'}, clave: 'rsvp|1');
    await cola.sincronizar();
    expect(cola.pendientes, 0);
    expect(cola.rechazos, ['El evento se canceló.']);
    await cola.cerrarRechazos();
    expect(cola.rechazos, isEmpty);
  });

  test('un 502 con HTML no descarta el cambio: queda para reintentar', () async {
    final api = Api(client: MockClient((_) async => http.Response('<html>Bad gateway</html>', 502)))..token = 'A';
    final cola = ColaOffline(api);
    await cola.encolar('marcarAsistenciaUsuario', {'idEvento': '1'}, clave: 'rsvp|1');
    await cola.sincronizar();
    expect(cola.pendientes, 1);
    expect(cola.rechazos, isEmpty);
  });

  test('lo que guardó otra cuenta no se sube con la sesión nueva', () async {
    final tokens = <String?>[];
    final api = Api(
      client: MockClient((req) async {
        tokens.add(Uri.splitQueryString(req.body)['token']);
        return http.Response(jsonEncode({'exito': true}), 200);
      }),
    )..token = 'A';
    final cola = ColaOffline(api);
    await cola.encolar('marcarAsistenciaUsuario', {'idEvento': '1'}, clave: 'rsvp|1');
    api.token = 'B';
    await cola.sincronizar();
    expect(tokens, isEmpty);
    expect(cola.pendientes, 0);
  });

  test('se sube con el token de quien lo guardó', () async {
    final tokens = <String?>[];
    final api = Api(
      client: MockClient((req) async {
        tokens.add(Uri.splitQueryString(req.body)['token']);
        return http.Response(jsonEncode({'exito': true}), 200);
      }),
    )..token = 'A';
    final cola = ColaOffline(api);
    await cola.encolar('marcarAsistenciaUsuario', {'idEvento': '1'}, clave: 'rsvp|1');
    await cola.sincronizar();
    expect(tokens, ['A']);
  });
}
