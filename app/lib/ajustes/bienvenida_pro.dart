import 'package:flutter/material.dart';

import '../core/config_liga.dart';
import '../core/espacio_barra.dart';
import '../core/fechas.dart';
import '../core/flotante.dart';
import '../core/plan_pro.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../pivots/categorias_screen.dart';
import '../pivots/editores_liga.dart' show TarjetaAjuste;
import '../pivots/pivots_screen.dart';
import '../pivots/reglas_liga_screen.dart';
import '../sesion/sesion.dart';
import 'componentes.dart';
import 'herramientas_liga.dart';

/// Bienvenida a Pro (Victor, 19-12-2026): apenas se activa Pro, el Pivot ve
/// todas las funciones y prende una por una lo que la liga necesita. También
/// se abre desde Más sobre la liga, en Funciones Pro.
/// Título de la tarjeta de la suscripción.
String _titulo(Sesion s) {
  final c = ConfigLiga.de(s);
  return c.pruebaUsada && c.proHasta != null ? 'Prueba gratis de Pro activa' : 'Suscripción Pro activa';
}

/// Cuándo se renueva o termina; de por vida, nada.
String? _detalle(Sesion s) {
  final c = ConfigLiga.de(s);
  final h = c.proHasta;
  if (h == null) return null;
  final f = '${h.day} de ${Fechas.mes(h)} de ${h.year}';
  return c.pruebaUsada ? 'Termina el $f.' : 'Se renovará el $f.';
}

class BienvenidaProScreen extends StatelessWidget {
  const BienvenidaProScreen({super.key, required this.sesion, this.recienActivado = false});
  final Sesion sesion;
  final bool recienActivado;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(recienActivado ? 'Bienvenida a Pro' : 'Funciones Pro', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListenableBuilder(
        listenable: ConfigLiga.de(sesion),
        builder: (context, _) {
          Widget interruptor(String clave, String nombre) {
            final activa = ConfigLiga.de(sesion).reglas[clave] != false;
            return Switch(
              value: activa,
              onChanged: (x) => clave == 'progresoActivo'
                  ? FuncionesLiga.cambiar(context, sesion, clave, x)
                  : FuncionesLiga.alternarConRepaso(context, sesion, clave: clave, nombre: nombre, valor: x),
            );
          }

          Widget abrir(String texto, Widget pantalla) => TextButton(onPressed: () => SubAjustes.abrir<void>(context, pantalla), child: Text(texto));

          Widget tarjeta(FuncionPro f, {Widget? derecha, String? detalle}) => TarjetaAjuste(titulo: f.titulo, detalle: detalle ?? f.texto, derecha: derecha);

          return ListView(
            padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
            children: [
              // Solo el estado de la suscripción (Victor, 19-12-2026).
              TarjetaAjuste(titulo: _titulo(sesion), detalle: _detalle(sesion)),
              const SizedBox(height: 6),
              Text('PARA ACTIVAR', style: PivotEstilos.tituloSeccion(p)),
              const SizedBox(height: 8),
              tarjeta(FuncionPro.reglas, derecha: abrir('Armar', ReglasLigaScreen(sesion: sesion))),
              tarjeta(FuncionPro.finanzas, derecha: interruptor('finanzasActiva', 'Finanzas')),
              tarjeta(FuncionPro.inventario, derecha: interruptor('inventarioActivo', 'Inventario')),
              tarjeta(FuncionPro.progreso, derecha: interruptor('progresoActivo', 'Progreso')),
              tarjeta(FuncionPro.equipos, derecha: abrir('Agregar', CategoriasScreen(sesion: sesion))),
              tarjeta(FuncionPro.pivots, derecha: abrir('Nombrar', PivotsScreen(sesion: sesion))),
              const SizedBox(height: 10),
              Text('YA ACTIVAS', style: PivotEstilos.tituloSeccion(p)),
              const SizedBox(height: 8),
              tarjeta(FuncionPro.anticipada),
              tarjeta(FuncionPro.eventos),
              tarjeta(FuncionPro.tareas),
              tarjeta(FuncionPro.roles, detalle: 'Se nombran desde la ficha de cada persona, en Liga.'),
              tarjeta(FuncionPro.personas),
            ],
          );
        },
      ),
    );
  }
}
