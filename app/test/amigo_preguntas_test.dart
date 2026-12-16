import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/ruletas_pendientes.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preguntas del amigo secreto sin responder (Victor, 2026-12-16): el aviso
/// arriba de la fiesta, las preguntas de mis invitadxs y el punto de Novedades.
void main() {
  test('preguntasSinResponder cuenta las recibidas sin respuesta y se leen los invitadxs con preguntas', () {
    final e = EstadoSocial({
      'social': {'amigoSecreto': true},
      'preguntasAmigo': {
        'recibidas': [
          {'id': 'a', 'pregunta': 'Una', 'respuesta': ''},
          {'id': 'b', 'pregunta': 'Otra', 'respuesta': 'Ya respondida'},
          {'id': 'c', 'pregunta': 'Sin respuesta'},
        ],
      },
      'invitadxsConPreguntas': [
        {'id': 'i1', 'nombre': 'Ana', 'pendientes': 2, 'contacto': '0991234567'},
      ],
    });
    expect(e.preguntasSinResponder, 2);
    expect(e.invitadxsConPreguntas.single['nombre'], 'Ana');
    expect(e.invitadxsConPreguntas.single['pendientes'], 2);
    expect(e.invitadxsConPreguntas.single['contacto'], '0991234567');
    expect(PendientesFiesta.hayPreguntas(e), isTrue);
  });

  test('hayPreguntas se prende solo si hay preguntas mías o de mis invitadxs', () {
    EstadoSocial de(Map<String, dynamic> extra) => EstadoSocial({
      'social': {'amigoSecreto': true},
      ...extra,
    });
    expect(PendientesFiesta.hayPreguntas(de({})), isFalse);
    expect(PendientesFiesta.hayPreguntas(de({'invitadxsConPreguntas': []})), isFalse);
    expect(
      PendientesFiesta.hayPreguntas(
        de({
          'invitadxsConPreguntas': [
            {'id': 'i1', 'nombre': 'Ana', 'pendientes': 1, 'contacto': ''},
          ],
        }),
      ),
      isTrue,
    );
    expect(
      PendientesFiesta.hayPreguntas(
        de({
          'invitadxsConPreguntas': [
            {'id': 'i1', 'nombre': 'Ana', 'pendientes': 0, 'contacto': ''},
          ],
        }),
      ),
      isFalse,
    );
    expect(
      PendientesFiesta.hayPreguntas(
        de({
          'preguntasAmigo': {
            'recibidas': [
              {'id': 'a', 'pregunta': 'Una', 'respuesta': ''},
            ],
          },
        }),
      ),
      isTrue,
    );
    expect(PendientesFiesta.hayPreguntas(EstadoSocial({'social': {}})), isFalse);
  });

  testWidgets('El punto de Novedades se prende con las preguntas de un invitadx', (t) async {
    SharedPreferences.setMockInitialValues({});
    final e = EstadoSocial({
      'social': {'amigoSecreto': true},
      'invitadxsConPreguntas': [
        {'id': 'i1', 'nombre': 'Ana', 'pendientes': 1, 'contacto': ''},
      ],
    });
    addTearDown(() {
      estadosSociales.remove('ev-invitadx');
      versionSocial.value = 0;
      RuletasPendientes.preguntas.value = {...RuletasPendientes.preguntas.value}..remove('ev-invitadx');
    });
    guardarEstadoSocial('ev-invitadx', e);
    expect(RuletasPendientes.preguntas.value, contains('ev-invitadx'));
  });

  testWidgets('Aviso del dueño: muestra cuántas preguntas tiene y abre la ventana de responder', (t) async {
    SharedPreferences.setMockInitialValues({});
    final estado = EstadoSocial({
      'social': {'amigoSecreto': true},
      'preguntasAmigo': {
        'recibidas': [
          {'id': 'a', 'pregunta': '¿Prefieres café o té?', 'respuesta': ''},
          {'id': 'b', 'pregunta': 'Otra pregunta', 'respuesta': ''},
        ],
      },
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: AvisoPreguntasAmigo(
            repo: SocialRepo.miembro(Api(), idEvento: 'e1'),
            estado: estado,
            alCambiar: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tienes 2 preguntas de tu amigo secreto sin responder'), findsOneWidget);
    await t.tap(find.text('Responder'));
    await t.pumpAndSettle();
    expect(find.text('Tu amigo secreto pregunta'), findsOneWidget);
    expect(find.text('¿Prefieres café o té?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('Aviso del anfitrión: una card por invitadx, con Avisar solo si tiene contacto', (t) async {
    SharedPreferences.setMockInitialValues({});
    final sesion = Sesion(Api());
    final estado = EstadoSocial({
      'social': {'amigoSecreto': true},
      'invitadxsConPreguntas': [
        {'id': 'i1', 'nombre': 'Ana', 'pendientes': 2, 'contacto': '0991234567'},
        {'id': 'i2', 'nombre': 'Luis', 'pendientes': 1, 'contacto': ''},
      ],
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AvisoPreguntasAmigo(
              repo: SocialRepo.miembro(Api(), idEvento: 'e1'),
              estado: estado,
              sesion: sesion,
              alCambiar: () {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Ana tiene preguntas sin responder de su amigo secreto'), findsOneWidget);
    expect(find.text('Luis tiene preguntas sin responder de su amigo secreto'), findsOneWidget);
    expect(
      find.text('Puedes responderlas tú o puede responderlas tu invitadx si no sabes las respuestas. Avísale a tu invitadx que tiene preguntas pendientes.'),
      findsNWidgets(2),
    );
    // Dos Responder (uno por invitadx) y un solo Avisar (Ana tiene contacto).
    expect(find.text('Responder'), findsNWidgets(2));
    expect(find.text('Avisar'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Ventana del anfitrión: carga socialPreguntasInvitadx, muestra las preguntas y responde', (t) async {
    SharedPreferences.setMockInitialValues({});
    var respondidas = 0;
    final pedidos = <String>[];
    final api = Api(
      client: MockClient((req) async {
        final p = Uri.splitQueryString(req.body);
        pedidos.add('${p['action'] ?? ''}:${p['invitadxId'] ?? ''}:${p['id'] ?? ''}');
        if (p['action'] == 'socialPreguntasInvitadx') {
          final lista = [
            {'id': 'q1', 'pregunta': '¿Prefieres café o té?', 'respuesta': respondidas > 0 ? 'Café' : null, 'respondida': respondidas > 0},
            {'id': 'q2', 'pregunta': '¿Qué talla usas?', 'respuesta': null, 'respondida': false},
          ];
          return http.Response(
            jsonEncode({
              'exito': true,
              'invitadx': {'id': 'i1', 'nombre': 'Ana', 'contacto': '0991234567'},
              'preguntas': lista,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (p['action'] == 'socialResponderAmigo') {
          respondidas++;
          return http.Response(jsonEncode({'exito': true}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }
        return http.Response('{}', 404);
      }),
    );
    final repo = SocialRepo.miembro(api, idEvento: 'e1');
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => abrirPreguntasInvitadx(c, repo: repo, invitadxId: 'i1', nombre: 'Ana', alCambiar: () {}),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Preguntas para Ana'), findsOneWidget);
    expect(find.text('¿Prefieres café o té?'), findsOneWidget);
    expect(find.text('¿Qué talla usas?'), findsOneWidget);
    expect(pedidos, contains('socialPreguntasInvitadx:i1:'));

    // Responde la primera pregunta.
    await t.tap(find.text('Responder').first);
    await t.pumpAndSettle();
    expect(find.text('Responder la pregunta'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Café');
    await t.tap(find.text('Responder').last);
    await t.pumpAndSettle();
    expect(pedidos, contains('socialResponderAmigo::q1'));
    expect(find.text('Café'), findsOneWidget);
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
