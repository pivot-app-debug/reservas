import 'dart:io';

import 'package:coach/ajustes/componentes.dart';
import 'package:coach/core/asistente.dart';
import 'package:coach/core/espacio_barra.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/secciones_fijas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/vidrio.dart';
import 'package:coach/eventos/social/social_widgets.dart' show pantallaFormulario;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reglas globales de navegación (Victor, 2026-12-11 noche; DISENO.md 10):
/// - una pantalla abierta dentro de una pestaña llega hasta abajo y pasa por
///   detrás de la barra de abajo (no se corta en su borde);
/// - el contenido arranca con aire bajo la barra de arriba;
/// - un botón fijo abajo (`BarraAbajo`) tapa con la copia del fondo, sin
///   franja sólida;
/// - los encabezados fijos tapan con la copia del fondo;
/// - un formulario con la × lleva el título en su pill al lado.
void main() {
  /// Una pestaña como en `InicioShell`: Scaffold con `extendBody` y una barra
  /// de abajo de 100, y un Navigator propio con la transición de Pivot.
  Widget shell(Widget Function(BuildContext) primera) => MaterialApp(
    theme: construirTema(Brightness.dark),
    home: Scaffold(
      extendBody: true,
      body: Navigator(onGenerateRoute: (_) => RutaPivot<void>(builder: primera)),
      bottomNavigationBar: const SizedBox(key: Key('nav'), height: 100),
    ),
  );

  Future<void> abrir(WidgetTester t, Widget pantalla) async {
    late BuildContext c;
    await t.pumpWidget(
      shell((ctx) {
        c = ctx;
        return const Scaffold(body: SizedBox.expand());
      }),
    );
    SubAjustes.abrir(c, pantalla);
    await t.pumpAndSettle();
  }

  testWidgets('subsección dentro de una pestaña: pasa por detrás de la barra de abajo y arranca con aire arriba', (t) async {
    await abrir(
      t,
      SubAjustes(
        titulo: 'Prueba',
        hijos: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('Fila $i'))],
      ),
    );
    final lista = find.byType(ListView);
    final caja = t.getRect(lista);
    final alto = t.view.physicalSize.height / t.view.devicePixelRatio;
    // La lista llega hasta el borde de abajo (antes terminaba en el borde de
    // arriba de la barra y ahí se cortaba).
    expect(caja.bottom, alto);
    // El aire de abajo deja lo último encima de la barra (100) y del botón flotante.
    final relleno = t.widget<ListView>(lista).padding! as EdgeInsets;
    expect(relleno.bottom, aireAbajo(t.element(lista)));
    expect(relleno.bottom, greaterThanOrEqualTo(100));
    // Arriba: el alto de la barra más el aire global.
    expect(relleno.top, aireArriba(t.element(lista)));
    expect(relleno.top - altoBarra(t.element(lista)), aireBajoBarra);
    // Al bajar, una fila pasa por detrás de la barra de abajo (se dibuja ahí).
    await t.drag(lista, const Offset(0, -300));
    await t.pumpAndSettle();
    final navArriba = alto - 100;
    final debajo = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Fila ')).evaluate().where((e) {
      final r = t.getRect(find.byElementPredicate((x) => x == e));
      return r.top < alto && r.bottom > navArriba;
    });
    expect(debajo, isNotEmpty);
  });

  testWidgets('asistente: botón fijo con la copia del fondo y el paso con fundido bajo el título', (t) async {
    await abrir(
      t,
      Asistente(
        titulo: 'Nuevo evento',
        indice: 0,
        total: 2,
        tituloPaso: 'Lugar',
        clavePaso: 'l',
        adelante: true,
        alAtras: () {},
        cuerpo: ListView(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('Lugar $i'))]),
        textoBoton: 'Siguiente',
        alContinuar: () {},
      ),
    );
    expect(find.byType(BarraAbajo), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraAbajo), matching: find.byType(FondoCopia)), findsOneWidget);
    expect(find.ancestor(of: find.text('Lugar 0'), matching: find.byType(FundidoArriba)), findsOneWidget);
    // El botón queda encima de la barra de abajo de la app.
    final alto = t.view.physicalSize.height / t.view.devicePixelRatio;
    expect(t.getRect(find.text('Siguiente')).bottom, lessThan(alto - 100));
  });

  testWidgets('secciones fijas: el encabezado fijo y el espacio de la barra tapan con la copia del fondo', (t) async {
    final abierta = ValueNotifier('a');
    await abrir(
      t,
      Scaffold(
        extendBodyBehindAppBar: true,
        appBar: const BarraPivot(title: Text('Tareas')),
        body: Builder(
          builder: (c) => SeccionesFijas(
            abierta: abierta,
            margenArriba: altoBarra(c),
            secciones: [
              SeccionFija(
                id: 'a',
                titulo: 'Para tomar',
                hijo: Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('Tarea $i'))]),
              ),
              const SeccionFija(id: 'b', titulo: 'Tus tareas', hijo: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
    );
    await t.drag(find.text('Tarea 3'), const Offset(0, -400));
    await t.pumpAndSettle();
    // «Para tomar» quedó fijo bajo la barra, con su máscara activa.
    final encabezado = find.ancestor(of: find.text('Para tomar'), matching: find.byType(MascaraFija));
    expect(encabezado, findsOneWidget);
    expect(t.widget<MascaraFija>(encabezado).activo, isTrue);
    expect(find.descendant(of: encabezado, matching: find.byType(FondoCopia)), findsOneWidget);
    expect(t.getRect(find.text('Para tomar')).top, greaterThanOrEqualTo(altoBarra(t.element(find.text('Para tomar')))));
    // Del borde de arriba hasta el final del encabezado fijo todo queda tapado,
    // sin huecos: el espacio de la barra (desde 0) y la máscara del encabezado
    // se tocan (con un píxel de más por la costura).
    final copias = find.descendant(of: find.byType(SeccionesFijas), matching: find.byType(FondoCopia));
    final espacio = t.getRect(copias.first);
    final mascara = t.getRect(find.descendant(of: encabezado, matching: find.byType(FondoCopia)));
    expect(espacio.top, 0);
    expect(mascara.top, lessThanOrEqualTo(espacio.bottom));
    expect(mascara.bottom, greaterThanOrEqualTo(t.getRect(find.text('Para tomar')).bottom));
  });

  testWidgets('formulario con la ×: el título va en su pill al lado de la ×', (t) async {
    late BuildContext c;
    await t.pumpWidget(
      shell((ctx) {
        c = ctx;
        return const Scaffold(body: SizedBox.expand());
      }),
    );
    abrirFormulario<void>(
      c,
      builder: (_) => HojaBase(titulo: 'Nombre derby', accion: ('Guardar', () {}), child: const TextField()),
    );
    await t.pumpAndSettle();
    final titulo = find.text('Nombre derby');
    expect(titulo, findsOneWidget);
    expect(find.ancestor(of: titulo, matching: find.byType(TituloFlotante)), findsOneWidget);
    // Al lado de la ×, en la misma fila.
    final x = t.getRect(find.byType(BotonAtrasFlotante));
    final r = t.getRect(titulo);
    expect(r.left, greaterThan(x.right));
    expect((r.center.dy - x.center.dy).abs(), lessThan(4));
  });

  testWidgets('formulario de fiestas: el botón fijo va en BarraAbajo, sin franja ni corte', (t) async {
    late BuildContext c;
    await t.pumpWidget(
      shell((ctx) {
        c = ctx;
        return const Scaffold(body: SizedBox.expand());
      }),
    );
    pantallaFormulario(
      c,
      titulo: 'Regalo',
      accion: 'Guardar',
      contenido: (_, _) => Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('Campo $i'))]),
    );
    await t.pumpAndSettle();
    expect(find.ancestor(of: find.text('Guardar'), matching: find.byType(BarraAbajo)), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraAbajo), matching: find.byType(FondoCopia)), findsOneWidget);
    final scroll = find.byType(SingleChildScrollView).first;
    expect((t.widget<SingleChildScrollView>(scroll).padding! as EdgeInsets).top, aireArriba(t.element(scroll)));
  });

  /// La causa común de los bordes (Victor, 2026-12-12): un `SafeArea` que
  /// corta la lista en el borde de la barra de abajo, o un aire de arriba con
  /// números sueltos. Este control recorre el código para que no vuelvan.
  test('ninguna pantalla corta su lista en la barra ni suma números sueltos a la barra', () {
    final malos = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final l = f.readAsLinesSync();
      for (var i = 0; i < l.length; i++) {
        if (RegExp(r'\d+ \+ altoBarra\(|altoBarra\([a-z.]*\) \+ \d').hasMatch(l[i]) && !f.path.endsWith('vidrio.dart')) malos.add('${f.path}:${i + 1}');
        if (l[i].trimRight().endsWith('body: SafeArea(')) {
          final bloque = l.skip(i).take(12).join('\n');
          if (bloque.contains('top: false') && !bloque.contains('bottom: false') && bloque.contains('aireAbajo(')) malos.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(malos, isEmpty);
  });
}
