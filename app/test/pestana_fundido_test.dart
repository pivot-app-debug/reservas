import 'package:coach/core/movimiento.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/inicio_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pestañas de la barra de abajo: la primera visita entra con fundido en vez
/// de aparecer de golpe (Victor, 2026-12-17). Se prueba la capa real que usa
/// `InicioShell` ([CapaPestana]) con dos pestañas en un Stack, como las arma
/// el shell (las visitadas quedan montadas una encima de otra).

class _ContenidoPestana extends StatefulWidget {
  const _ContenidoPestana({super.key, required this.nombre, required this.alTocar});
  final String nombre;
  final VoidCallback alTocar;

  @override
  State<_ContenidoPestana> createState() => _ContenidoPestanaState();
}

class _ContenidoPestanaState extends State<_ContenidoPestana> {
  int toques = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      setState(() => toques++);
      widget.alTocar();
    },
    child: ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(child: Text('${widget.nombre}: $toques')),
    ),
  );
}

class _CapaPruebaShell extends StatefulWidget {
  const _CapaPruebaShell();

  @override
  State<_CapaPruebaShell> createState() => _CapaPruebaShellState();
}

class _CapaPruebaShellState extends State<_CapaPruebaShell> {
  int _indice = 0;
  final _visitadas = <int>{0};
  final toques = [0, 0];
  final contenidos = [GlobalKey<_ContenidoPestanaState>(), GlobalKey<_ContenidoPestanaState>()];

  void ir(int i) {
    setState(() {
      _indice = i;
      _visitadas.add(i);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: construirTema(Brightness.light),
    home: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < 2; i++)
            if (_visitadas.contains(i))
              CapaPestana(
                key: ValueKey('pestana-$i'),
                activa: i == _indice,
                child: _ContenidoPestana(key: contenidos[i], nombre: 'Pestaña $i', alTocar: () => toques[i]++),
              ),
        ],
      ),
      bottomNavigationBar: Row(
        children: [
          for (var i = 0; i < 2; i++)
            Expanded(
              child: TextButton(key: ValueKey('ir-$i'), onPressed: () => ir(i), child: Text('Ir a $i')),
            ),
        ],
      ),
    ),
  );
}

/// Opacidad actual de la capa de una pestaña (Victor, 2026-12-17).
double _opacidad(WidgetTester t, int i) {
  final capa = find.byKey(ValueKey('pestana-$i'));
  final fade = find.descendant(of: capa, matching: find.byType(FadeTransition));
  return t.widget<FadeTransition>(fade).opacity.value;
}

Finder _capa(int i) => find.byKey(ValueKey('pestana-$i'));

void main() {
  testWidgets('la primera visita a una pestaña entra con fundido y la salida de la anterior se ve suave', (t) async {
    await t.pumpWidget(const _CapaPruebaShell());
    // Al abrir la app la pestaña inicial nace en opacidad 0 y sube con el
    // fundido corto, igual que una pestaña que se visita por primera vez
    // (Victor, 2026-12-17).
    expect(_opacidad(t, 0), 0);
    await t.pump(const Duration(milliseconds: 100));
    expect(_opacidad(t, 0), inExclusiveRange(0, 1));
    await t.pump(const Duration(milliseconds: 100));
    expect(_opacidad(t, 0), 1);

    // Primera visita a la segunda pestaña: se crea en 0 y la anterior sigue
    // visible mientras entra (Victor, 2026-12-17).
    await t.tap(find.byKey(const ValueKey('ir-1')));
    await t.pump();
    expect(_capa(1), findsOneWidget);
    expect(_opacidad(t, 1), 0);
    expect(_opacidad(t, 0), 1);
    await t.pump(const Duration(milliseconds: 100));
    final nueva = _opacidad(t, 1);
    final vieja = _opacidad(t, 0);
    expect(nueva, inExclusiveRange(0, 1));
    expect(vieja, inExclusiveRange(0, 1));
    // La nueva queda por encima de la vieja en el Stack: lo que se ve (alpha
    // compuesto) tapa casi todo el fondo durante el cambio (Victor, 2026-12-17).
    expect(nueva + (1 - nueva) * vieja, greaterThan(0.95));
    await t.pump(const Duration(milliseconds: 100));
    expect(_opacidad(t, 1), 1);
    expect(_opacidad(t, 0), 0);
    // La inactiva sigue montada, pero su contenido queda en pausa
    // (Victor, 2026-12-17).
    expect(t.widget<TickerMode>(find.descendant(of: _capa(0), matching: find.byType(TickerMode))).enabled, isFalse);
    expect(t.widget<TickerMode>(find.descendant(of: _capa(1), matching: find.byType(TickerMode))).enabled, isTrue);
  });

  testWidgets('la pestaña inactiva conserva su estado y no recibe toques', (t) async {
    await t.pumpWidget(const _CapaPruebaShell());
    final estado = t.state<_CapaPruebaShellState>(find.byType(_CapaPruebaShell));
    await t.pump(Movimiento.corto);

    // Tocar la primera pestaña activa suma un toque en su contenido
    // (Victor, 2026-12-17).
    await t.tapAt(t.getCenter(_capa(0)));
    await t.pump();
    expect(estado.contenidos[0].currentState!.toques, 1);

    // Cambiar a la segunda (primera visita): solo responde la activa
    // (Victor, 2026-12-17).
    await t.tap(find.byKey(const ValueKey('ir-1')));
    await t.pump();
    await t.pump(Movimiento.corto);
    await t.tapAt(t.getCenter(_capa(1)));
    await t.pump();
    expect(estado.contenidos[1].currentState!.toques, 1);
    expect(estado.contenidos[0].currentState!.toques, 1);

    // Volver a la primera: conserva su estado y entra de nuevo con fundido
    // (Victor, 2026-12-17).
    await t.tap(find.byKey(const ValueKey('ir-0')));
    await t.pump();
    expect(_opacidad(t, 0), 0);
    expect(find.text('Pestaña 0: 1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 100));
    // La segunda quedó arriba de la primera en el Stack, pero está inactiva:
    // el toque llega a la primera (Victor, 2026-12-17).
    await t.tapAt(t.getCenter(_capa(0)));
    await t.pump();
    expect(estado.contenidos[0].currentState!.toques, 2);
    expect(estado.contenidos[1].currentState!.toques, 1);
    await t.pump(const Duration(milliseconds: 100));
    expect(_opacidad(t, 0), 1);
    expect(_opacidad(t, 1), 0);
  });
}
