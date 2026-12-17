import 'package:coach/ajustes/componentes.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/espacio_barra.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/hoja_vidrio.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/equipo_modelos.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/recurrentes_screen.dart';
import 'package:coach/tareas/tareas_modelos.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Personas fijas de una tarea recurrente (Victor, 2026-12-17): pantalla
/// propia con buscador en la barra, tarjeta informativa, cupos y Guardar fijo;
/// y la hoja de opciones con el subtítulo corregido y el título en una línea.
void main() {
  Widget app(Widget home) => MaterialApp(theme: construirTema(Brightness.light), home: home);

  Integrante persona(String username, String nombre) => Integrante({'username': username, 'nombreDerby': nombre});

  Recurrente recurrente({required int cupos, List<String> fijas = const [], String titulo = 'Botiquín'}) => Recurrente({
    'idPlantilla': 'p1',
    'titulo': titulo,
    'area': 'Logística',
    'puntos': 2,
    'cuposTotales': cupos,
    'personasFijas': fijas,
    'estado': 'activa',
    'frecuencia': 'Cada mes',
  });

  void pantallaGrande(WidgetTester t) {
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> abrirOpciones(WidgetTester t, Recurrente r) async {
    await t.pumpWidget(
      app(
        Scaffold(
          body: RecurrentesScreen(repo: TareasRepo.de(Sesion(Api())), inicial: Future.value([r])),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('RECURRENTES (1)'));
    await t.pumpAndSettle();
    await t.tap(find.text(r.titulo));
    await t.pumpAndSettle();
  }

  testWidgets('Personas fijas: buscador en la barra, tarjeta informativa y cupos', (t) async {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    addTearDown(TarjetasOcultas.instancia.reiniciar);
    pantallaGrande(t);
    await t.pumpWidget(
      app(
        PersonasFijasScreen(
          recurrente: recurrente(cupos: 2, fijas: ['ana']),
          personas: [persona('ana', 'Ana Pérez'), persona('bruno', 'Bruno Díaz'), persona('cgomez', 'Carla Gómez'), persona('eze', 'Sofía Luna')],
        ),
      ),
    );
    await t.pumpAndSettle();

    // El buscador va en la barra de arriba.
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.byType(CampoBusquedaBarra)), findsOneWidget);
    expect(t.widget<CampoBusquedaBarra>(find.byType(CampoBusquedaBarra)).hint, 'Buscar en personas');

    // La explicación es una tarjeta informativa con clave y conserva el texto.
    final banner = t.widget<BannerAyuda>(find.byType(BannerAyuda));
    expect(banner.clave, 'tareas.personas_fijas');
    await t.tap(find.text('¿Qué son las personas fijas?'));
    await t.pumpAndSettle();
    expect(find.textContaining('Se asignan solas cada vez que aparece "Botiquín"'), findsOneWidget);

    // Filtra por nombre.
    await t.enterText(find.byType(TextField), 'bruno');
    await t.pumpAndSettle();
    expect(find.text('Bruno Díaz'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsNothing);
    // Filtra por usuario.
    await t.enterText(find.byType(TextField), 'cgomez');
    await t.pumpAndSettle();
    expect(find.text('Carla Gómez'), findsOneWidget);
    expect(find.text('Bruno Díaz'), findsNothing);
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNWidgets(4));

    // Cupos: con 1 fija, Bruno completa los 2 y Carla queda deshabilitada.
    final bloqueCarla = find.ancestor(of: find.text('Carla Gómez'), matching: find.byType(CheckboxListTile));
    expect(t.widget<CheckboxListTile>(bloqueCarla).onChanged, isNotNull);
    await t.tap(find.text('Bruno Díaz'));
    await t.pumpAndSettle();
    final bloqueBruno = find.ancestor(of: find.text('Bruno Díaz'), matching: find.byType(CheckboxListTile));
    expect(t.widget<CheckboxListTile>(bloqueBruno).value, isTrue);
    expect(t.widget<CheckboxListTile>(bloqueCarla).onChanged, isNull);
    await t.tap(find.text('Carla Gómez'));
    await t.pumpAndSettle();
    expect(t.widget<CheckboxListTile>(bloqueCarla).value, isFalse);
  });

  testWidgets('Personas fijas: Guardar queda fijo abajo y sube con el teclado', (t) async {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    addTearDown(TarjetasOcultas.instancia.reiniciar);
    pantallaGrande(t);
    await t.pumpWidget(
      app(
        PersonasFijasScreen(
          recurrente: recurrente(cupos: 2, fijas: ['ana']),
          personas: [persona('ana', 'Ana Pérez'), persona('bruno', 'Bruno Díaz')],
        ),
      ),
    );
    await t.pumpAndSettle();

    final guardar = find.widgetWithText(FilledButton, 'Guardar');
    expect(find.ancestor(of: guardar, matching: find.byType(BarraAbajo)), findsOneWidget);
    final sinTeclado = t.getRect(guardar);
    expect(sinTeclado.bottom, greaterThan(900 - 24));

    // Aparece el teclado: el botón sube con él y sigue a la vista.
    t.view.viewInsets = FakeViewPadding(bottom: 300 * t.view.devicePixelRatio);
    await t.pumpAndSettle();
    final conTeclado = t.getRect(guardar);
    expect(conTeclado.bottom, lessThan(sinTeclado.bottom));
    expect(conTeclado.bottom, lessThanOrEqualTo(900 - 300 + 1));
  });

  testWidgets('Personas fijas: la lista larga llega a la última sin quedar tapada por Guardar', (t) async {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    addTearDown(TarjetasOcultas.instancia.reiniciar);
    pantallaGrande(t);
    await t.pumpWidget(
      app(
        PersonasFijasScreen(
          recurrente: recurrente(cupos: 2, fijas: ['ana']),
          personas: [for (var i = 1; i <= 25; i++) persona('u${i.toString().padLeft(2, '0')}', 'Ana ${i.toString().padLeft(2, '0')}')],
        ),
      ),
    );
    await t.pumpAndSettle();

    final lista = find.byType(ListView);
    expect((t.widget<ListView>(lista).padding! as EdgeInsets).bottom, 16 + BarraAbajo.fundido);
    // La lista llega hasta el borde de arriba del botón fijo.
    expect(t.getRect(lista).bottom, t.getRect(find.byType(BarraAbajo)).top);
    final scroll = t.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await t.pumpAndSettle();
    final ultima = find.text('Ana 25');
    expect(ultima, findsOneWidget);
    expect(t.getRect(ultima).bottom, lessThanOrEqualTo(t.getRect(find.byType(BarraAbajo)).top));
  });

  testWidgets('Recurrente: Personas fijas abre la pantalla propia con el buscador', (t) async {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    addTearDown(TarjetasOcultas.instancia.reiniciar);
    final sesion = Sesion(Api());
    EquipoRepo.de(sesion).personas = [persona('ana', 'Ana Pérez'), persona('bruno', 'Bruno Díaz')];
    final r = recurrente(cupos: 2, fijas: ['ana']);
    await t.pumpWidget(
      app(
        Scaffold(
          body: RecurrentesScreen(repo: TareasRepo.de(sesion), inicial: Future.value([r])),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('RECURRENTES (1)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Botiquín'));
    await t.pumpAndSettle();
    await t.tap(find.text('Personas fijas'));
    await t.pumpAndSettle();

    expect(find.byType(PersonasFijasScreen), findsOneWidget);
    expect(find.byType(CampoBusquedaBarra), findsOneWidget);
    expect(t.widget<BannerAyuda>(find.byType(BannerAyuda)).clave, 'tareas.personas_fijas');
    // La persona que ya era fija llega marcada.
    final bloqueAna = find.ancestor(of: find.text('Ana Pérez'), matching: find.byType(CheckboxListTile));
    expect(t.widget<CheckboxListTile>(bloqueAna).value, isTrue);
  });

  testWidgets('HojaBase: el título largo ocupa una sola línea', (t) async {
    const largo = 'Un título muy largo que antes ocupaba varias líneas en la hoja';
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => abrirHoja<void>(
                c,
                builder: (_) => const HojaBase(titulo: largo, child: SizedBox(height: 40)),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    final titulo = t.widget<Text>(find.text(largo));
    expect(titulo.maxLines, 1);
    expect(titulo.overflow, TextOverflow.ellipsis);
    expect(t.getSize(find.text(largo)).height, lessThan(50));
  });

  testWidgets('Recurrente: subtítulo de Personas fijas en singular', (t) async {
    await abrirOpciones(t, recurrente(cupos: 1, fijas: ['ana']));
    expect(find.text('1 de 1 cupo, se asigna automáticamente'), findsOneWidget);
    expect(find.textContaining('se asignan solos'), findsNothing);
  });

  testWidgets('Recurrente: subtítulo de Personas fijas en plural', (t) async {
    await abrirOpciones(t, recurrente(cupos: 2, fijas: ['ana', 'bruno']));
    expect(find.text('2 de 2 cupos, se asignan automáticamente'), findsOneWidget);
    expect(find.textContaining('se asignan solos'), findsNothing);
  });
}
