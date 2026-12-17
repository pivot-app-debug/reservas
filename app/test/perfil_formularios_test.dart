import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coach/core/espacio_barra.dart';
import 'package:coach/ajustes/comentarios.dart';
import 'package:coach/ajustes/componentes.dart';
import 'package:coach/ajustes/cuenta.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/buscador_liga.dart';

/// Formularios de Mi perfil (Victor, 2026-12-11): el botón Guardar queda fijo
/// abajo y sube con el teclado, y al volver con algo escrito se pregunta antes
/// de perderlo.
void main() {
  Widget app(Widget child) => MaterialApp(theme: construirTema(Brightness.dark), home: child);

  /// Pantalla con un botón que abre un formulario de texto, como «Nombre derby».
  Widget conBoton(void Function(BuildContext) abrir) => Scaffold(
    body: Builder(
      builder: (c) => Center(
        child: TextButton(onPressed: () => abrir(c), child: const Text('Abrir')),
      ),
    ),
  );

  testWidgets('El botón Guardar queda fijo abajo y sube con el teclado', (tester) async {
    await tester.pumpWidget(app(conBoton((c) => editarTexto(c, titulo: 'Nombre derby', valor: ''))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    final guardar = find.widgetWithText(FilledButton, 'Guardar');
    expect(guardar, findsOneWidget);
    final sinTeclado = tester.getRect(guardar);
    // Pegado al borde de abajo de la pantalla (600 de alto en las pruebas).
    expect(sinTeclado.bottom, greaterThan(600 - 24));

    // Aparece el teclado: el botón sube con él y sigue a la vista. Los insets
    // de la vista de prueba van en píxeles físicos.
    tester.view.viewInsets = FakeViewPadding(bottom: 220 * tester.view.devicePixelRatio);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();

    final conTeclado = tester.getRect(guardar);
    expect(conTeclado.bottom, lessThan(sinTeclado.bottom));
    expect(conTeclado.bottom, lessThanOrEqualTo(600 - 220 + 1));
    expect(conTeclado.top, greaterThan(0));
    // El campo sigue arriba del botón.
    expect(tester.getRect(find.byType(TextField)).bottom, lessThanOrEqualTo(conTeclado.top));
  });

  testWidgets('Cambios sin guardar: pregunta al volver con texto escrito', (tester) async {
    await tester.pumpWidget(app(conBoton((c) => editarTexto(c, titulo: 'Nombre derby', valor: ''))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Derby');
    await tester.pumpAndSettle();

    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);

    // «Seguir editando» no pierde lo escrito.
    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsNothing);
    expect(find.text('Nombre derby'), findsWidgets);
    expect(find.widgetWithText(TextField, 'Derby'), findsOneWidget);

    // «Salir sin guardar» cierra el formulario.
    nav.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salir sin guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsOneWidget);
    expect(find.text('Nombre derby'), findsNothing);
  });

  testWidgets('Sin cambios, volver atrás no pregunta nada', (tester) async {
    await tester.pumpWidget(app(conBoton((c) => editarTexto(c, titulo: 'Nombre derby', valor: 'Derby'))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsNothing);
    expect(find.text('Abrir'), findsOneWidget);
  });

  testWidgets('Contraseña: los requisitos aparecen solo al intentar guardar', (tester) async {
    await tester.pumpWidget(
      app(conBoton((c) => abrirFormulario<(String, String)>(c, pieFijo: true, builder: (_) => const HojaContrasena(tieneActual: false)))),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    // Antes de intentar guardar no se ve el texto de requisitos.
    expect(find.text('Al menos 8 caracteres'), findsNothing);
    expect(find.text('Letras y números'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Al menos 8 caracteres'), findsOneWidget);
    expect(find.text('Letras y números'), findsOneWidget);
    expect(find.text('Las dos coinciden'), findsOneWidget);

    // Al cumplirlos, el aviso desaparece y guarda.
    await tester.enterText(find.byType(TextField).at(0), 'abc12345');
    await tester.enterText(find.byType(TextField).at(1), 'abc12345');
    await tester.pumpAndSettle();
    expect(find.text('Al menos 8 caracteres'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsOneWidget);
  });

  testWidgets('Buscar en Mi perfil: el resultado es el dato y vuelve para editarlo', (tester) async {
    EntradaAjuste? elegida;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Builder(
            builder: (c) => Center(
              child: TextButton(
                onPressed: () async {
                  elegida = await Navigator.of(c).push<EntradaAjuste>(
                    MaterialPageRoute(
                      builder: (_) => const BuscadorLigaScreen(entradas: entradasPerfil, donde: 'Mi perfil', ayuda: false),
                    ),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    // Al abrir no hay texto de ayuda.
    expect(find.textContaining('Escribe lo que buscas'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nombre derby');
    await tester.pumpAndSettle();
    expect(find.text('Nombre derby'), findsOneWidget);
    expect(find.text('Nombre derby y número'), findsNothing);

    await tester.tap(find.text('Nombre derby'));
    await tester.pumpAndSettle();
    expect(elegida?.campo, 'nombreDerby');
  });

  testWidgets('Buscar en Mi perfil: un dato de salud lleva a su edición', (tester) async {
    EntradaAjuste? elegida;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Builder(
            builder: (c) => Center(
              child: TextButton(
                onPressed: () async {
                  elegida = await Navigator.of(c).push<EntradaAjuste>(
                    MaterialPageRoute(
                      builder: (_) => const BuscadorLigaScreen(entradas: entradasPerfil, donde: 'Mi perfil', ayuda: false),
                    ),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'alergias');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alergias'));
    await tester.pumpAndSettle();
    expect(elegida?.campo, 'salud:alergias');
  });

  testWidgets('Enviar comentarios: título en la barra y contenido debajo', (tester) async {
    await tester.pumpWidget(app(const ComentariosScreen()));
    await tester.pumpAndSettle();

    // La barra lleva el título en pill (BarraPivot con un Text).
    expect(find.text('Enviar comentarios'), findsOneWidget);
    final lista = tester.widget<ListView>(find.byType(ListView));
    final relleno = lista.padding! as EdgeInsets;
    expect(relleno.top, greaterThanOrEqualTo(8 + kToolbarHeight));
    // El botón va fijo abajo (BarraAbajo): la lista deja aire para su desvanecido.
    expect(relleno.bottom, 16 + BarraAbajo.fundido);

    // Con texto escrito, al volver atrás pregunta antes de perderlo.
    await tester.enterText(find.byType(TextField), 'No funciona la reserva.');
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);
    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    expect(find.text('Enviar comentarios'), findsOneWidget);
  });

  testWidgets('Enviar comentarios: la pregunta cambia según el tipo y Error pide más detalle', (tester) async {
    await tester.pumpWidget(app(const ComentariosScreen()));
    await tester.pumpAndSettle();

    // Idea (por defecto): pide desarrollar la idea, sin campos extra.
    expect(find.textContaining('Cuéntanos más sobre tu idea'), findsOneWidget);
    expect(find.text('¿Dónde estabas?'), findsNothing);

    // Error: pide además dónde y qué hacía (Victor, 2026-12-17).
    await tester.tap(find.text('Error'));
    await tester.pumpAndSettle();
    expect(find.text('¿Dónde estabas?'), findsOneWidget);
    expect(find.text('¿Qué estabas haciendo?'), findsOneWidget);

    // Otro: pide su detalle y los campos de Error desaparecen.
    await tester.tap(find.text('Otro'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cuéntanos más'), findsOneWidget);
    expect(find.text('¿Dónde estabas?'), findsNothing);
  });
}
