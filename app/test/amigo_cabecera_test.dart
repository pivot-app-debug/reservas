import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:coach/eventos/widgets_comunes.dart' show AvatarPersona;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// En «Tu amigo secreto» el ojo oculta el avatar y el nombre, pero las pistas,
/// los deseos y las preguntas se ven siempre (Victor, 2026-12-17).
void main() {
  testWidgets('el ojo oculta solo avatar y nombre; las pistas se ven siempre', (t) async {
    final visible = ValueNotifier<bool>(false);
    final ficha = FichaAmigo({
      'nombre': 'Ana',
      'foto': '',
      'gustos': ['Le gusta el té'],
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: ListView(
            children: [
              CabeceraAmigo(ficha: ficha, visible: visible),
              FichaAmigoVista(ficha: ficha, cabecera: false),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    expect(find.text('Ana'), findsNothing, reason: 'el nombre está oculto');
    expect(find.byType(AvatarPersona), findsNothing, reason: 'el avatar está oculto');
    expect(find.text('••••••'), findsOneWidget);
    expect(find.text('Le gusta el té'), findsOneWidget, reason: 'las pistas se ven aunque la identidad esté oculta');

    visible.value = true;
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Ana'), findsOneWidget);
    expect(find.byType(AvatarPersona), findsOneWidget);
    expect(find.text('Le gusta el té'), findsOneWidget);
  });
}
