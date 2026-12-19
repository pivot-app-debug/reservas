import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/config_liga.dart';
import '../core/espacio_barra.dart';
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
          Widget interruptor(String clave, {bool porDefecto = true}) {
            final v = ConfigLiga.de(sesion).reglas[clave];
            final activa = porDefecto ? v != false : v == true;
            return Switch(value: activa, onChanged: (x) => FuncionesLiga.cambiar(context, sesion, clave, x));
          }

          Widget abrir(String texto, Widget pantalla) => TextButton(onPressed: () => SubAjustes.abrir<void>(context, pantalla), child: Text(texto));

          Widget tarjeta(FuncionPro f, {Widget? derecha, String? detalle}) => TarjetaAjuste(titulo: f.titulo, detalle: detalle ?? f.texto, derecha: derecha);

          return ListView(
            padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Icon(Symbols.workspace_premium_rounded, size: 32, color: p.marcaTexto),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(textoVencePro(sesion), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            'Activa lo que tu liga necesita, de a una función. Lo puedes cambiar cuando quieras desde aquí.',
                            style: TextStyle(height: 1.35, color: p.textoSecundario),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Text('PARA ACTIVAR', style: PivotEstilos.tituloSeccion(p)),
              const SizedBox(height: 8),
              tarjeta(FuncionPro.reglas, derecha: abrir('Armar', ReglasLigaScreen(sesion: sesion))),
              tarjeta(FuncionPro.finanzas, derecha: interruptor('finanzasActiva')),
              tarjeta(FuncionPro.inventario, derecha: interruptor('inventarioActivo')),
              tarjeta(FuncionPro.progreso, derecha: interruptor('progresoActivo')),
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
