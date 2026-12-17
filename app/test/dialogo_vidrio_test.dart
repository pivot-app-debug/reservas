import 'package:coach/core/dialogo.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ventanas de Pivot (Victor, 2026-12-17): el velo y el desenfoque cubren
/// toda la pantalla, también detrás de las barras del sistema, mientras el
/// contenido de la ventana sigue dentro del área segura.
void main() {
  const pantalla = Size(400, 800);
  const arriba = 44.0;
  const abajo = 34.0;

  void telefonoConBarras(WidgetTester t) {
    t.view.physicalSize = pantalla;
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: arriba, bottom: abajo);
    addTearDown(t.view.reset);
  }

  Widget app({required Future<void> Function(BuildContext) alAbrir}) => MaterialApp(
    theme: construirTema(Brightness.light),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(onPressed: () => alAbrir(context), child: const Text('Abrir')),
        ),
      ),
    ),
  );

  testWidgets('El Stack y el BackdropFilter de DialogoVidrio ocupan toda la pantalla; el contenido queda en el área segura', (t) async {
    telefonoConBarras(t);
    await t.pumpWidget(
      app(
        alAbrir: (context) async {
          await mostrarDialogo<void>(
            context: context,
            builder: (_) => const AlertDialog(content: Text('Contenido')),
          );
        },
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();

    final marco = t.getRect(find.ancestor(of: find.byType(BackdropFilter), matching: find.byType(Stack)).first);
    expect(marco, Offset.zero & pantalla, reason: 'El Stack de DialogoVidrio debe cubrir toda la pantalla');
    expect(t.getRect(find.byType(BackdropFilter)), Offset.zero & pantalla, reason: 'El desenfoque debe cubrir también las barras del sistema');

    final caja = t.getRect(find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first);
    expect(caja.top, greaterThanOrEqualTo(arriba), reason: 'La ventana no debe quedar debajo de la barra de estado');
    expect(caja.bottom, lessThanOrEqualTo(pantalla.height - abajo), reason: 'La ventana no debe quedar debajo de la barra de navegación');
    expect(caja.center.dy, closeTo((arriba + pantalla.height - abajo) / 2, 0.01), reason: 'La ventana debe quedar centrada en el área segura');

    final contexto = t.element(find.byType(DialogoVidrio));
    expect(Theme.of(contexto).dialogTheme.barrierColor, Colors.transparent, reason: 'El velo no se pinta de golpe con el barrier del tema');
  });

  testWidgets('El velo y el desenfoque de DialogoVidrio entran juntos y se desvanecen al cerrar', (t) async {
    telefonoConBarras(t);
    await t.pumpWidget(
      app(
        alAbrir: (context) async {
          await mostrarDialogo<void>(
            context: context,
            builder: (_) => const AlertDialog(content: Text('Contenido')),
          );
        },
      ),
    );

    double sigma() {
      final filtro = t.widget<BackdropFilter>(find.byType(BackdropFilter)).filter.toString();
      return double.parse(RegExp(r'ImageFilter\.blur\(([^,]+),').firstMatch(filtro)!.group(1)!);
    }

    double alfa() => t.widget<ColoredBox>(find.descendant(of: find.byType(BackdropFilter), matching: find.byType(ColoredBox))).color.a;

    final velo = PivotExpresivo.veloDialogo(PivotPaleta.claro).a;

    await t.tap(find.text('Abrir'));
    await t.pump();
    expect(sigma(), 0, reason: 'El desenfoque arranca en 0');
    expect(alfa(), 0, reason: 'El velo arranca en 0');

    await t.pump(const Duration(milliseconds: 120));
    expect(sigma(), greaterThan(0));
    expect(sigma(), lessThan(10));
    expect(alfa(), greaterThan(0));
    expect(alfa(), lessThan(velo));
    expect(sigma() / 10, closeTo(alfa() / velo, 0.001), reason: 'El velo y el desenfoque avanzan con la misma curva');

    await t.pumpAndSettle();
    expect(sigma(), 10);
    expect(alfa(), closeTo(velo, 0.001));

    Navigator.of(t.element(find.byType(DialogoVidrio))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    final opacidades = find
        .ancestor(of: find.byType(DialogoVidrio), matching: find.byType(FadeTransition))
        .evaluate()
        .map((e) => (e.widget as FadeTransition).opacity.value);
    expect(opacidades.any((v) => v > 0 && v < 1), isTrue, reason: 'Al cerrar, la ventana con su velo y su desenfoque se desvanece');
    expect(find.byType(DialogoVidrio), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byType(DialogoVidrio), findsNothing);
  });

  testWidgets('elegirFecha: el desenfoque cubre las barras y el calendario queda dentro del área segura', (t) async {
    telefonoConBarras(t);
    await t.pumpWidget(
      app(
        alAbrir: (context) async {
          await elegirFecha(context: context, initialDate: DateTime(2026, 5, 10), firstDate: DateTime(1950), lastDate: DateTime(2030));
        },
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();

    expect(t.getRect(find.byType(BackdropFilter)), Offset.zero & pantalla, reason: 'El desenfoque del calendario debe cubrir también las barras del sistema');
    final calendario = t.getRect(find.byType(DatePickerDialog));
    expect(calendario.top, greaterThanOrEqualTo(arriba));
    expect(calendario.bottom, lessThanOrEqualTo(pantalla.height - abajo));
    expect(calendario.center.dy, closeTo((arriba + pantalla.height - abajo) / 2, 0.01), reason: 'El calendario debe quedar centrado en el área segura');
  });

  testWidgets('elegirHoraSistema: el desenfoque cubre las barras y el reloj queda dentro del área segura', (t) async {
    telefonoConBarras(t);
    await t.pumpWidget(
      app(
        alAbrir: (context) async {
          await elegirHoraSistema(context: context, initialTime: const TimeOfDay(hour: 19, minute: 0));
        },
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();

    expect(t.getRect(find.byType(BackdropFilter)), Offset.zero & pantalla, reason: 'El desenfoque del reloj debe cubrir también las barras del sistema');
    final reloj = t.getRect(find.byType(TimePickerDialog));
    expect(reloj.top, greaterThanOrEqualTo(arriba));
    expect(reloj.bottom, lessThanOrEqualTo(pantalla.height - abajo));
    expect(reloj.center.dy, closeTo((arriba + pantalla.height - abajo) / 2, 0.01), reason: 'El reloj debe quedar centrado en el área segura');
  });
}
