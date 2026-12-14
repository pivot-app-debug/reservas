import 'package:flutter/material.dart';

import 'tema.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Título de cada bloque en Novedades y listas parecidas (Victor, 2026-11-20:
/// mismo estilo y jerarquía en todo): ícono, nombre y, si hay, cuántos.
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion({super.key, required this.titulo, this.icono, this.cantidad, this.arriba = 22});
  final String titulo;

  /// Ya no se dibuja (2026-12-05); se mantiene para no romper llamadas.
  final IconData? icono;
  final int? cantidad;

  /// Aire de arriba. Se baja cuando el título va pegado a una tarjeta de
  /// arriba, como Por evaluar debajo de «¿Cómo se evalúa?» (Victor, 2026-12-09).
  final double arriba;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    // Como los títulos de Progreso y Liga: texto chico en mayúsculas, sin
    // ícono (Victor, 2026-12-05: Novedades tenía demasiados íconos).
    return Padding(
      padding: EdgeInsets.fromLTRB(4, arriba, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(titulo.toUpperCase(), style: PivotEstilos.tituloSeccion(p))),
          if (cantidad != null)
            Text(
              '$cantidad',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textoSecundario),
            ),
        ],
      ),
    );
  }
}

/// Ícono en un recuadro con degradado, como en Tareas (Victor, 2026-11-22:
/// el mismo estilo en toda la bandeja).
class IconoRecuadro extends StatelessWidget {
  const IconoRecuadro({super.key, required this.icono, this.seccion = 'organizacion', this.tamano = 56});
  final IconData icono;
  final String seccion;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final (degradado, sobre) = PivotPaleta.seccion(seccion, Theme.of(context).brightness);
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(tamano > 40 ? PivotRadios.tarjeta : PivotRadios.chip + 2)),
      child: Icon(icono, color: sobre, size: tamano * 0.54),
    );
  }
}

/// Recuadro para crear algo (tarea, curso, evento), igual en toda la bandeja.
/// Sin `boton` ni `alTocar` cuando la persona no puede crear eso: la tarjeta
/// solo explica por qué no hay nada (Victor, 2026-12-13).
class TarjetaCrear extends StatelessWidget {
  const TarjetaCrear({super.key, required this.icono, required this.titulo, required this.texto, this.boton, this.alTocar, this.seccion = 'organizacion'});
  final IconData icono;
  final String titulo, texto, seccion;

  /// Texto del botón de crear. Null: no se dibuja el botón.
  final String? boton;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 16),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        children: [
          IconoRecuadro(icono: icono, seccion: seccion),
          const SizedBox(height: 14),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
          ),
          const SizedBox(height: 4),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textoSecundario),
          ),
          if (boton != null) ...[const SizedBox(height: 16), FilledButton.icon(onPressed: alTocar, icon: const Icon(Symbols.add_rounded), label: Text(boton!))],
        ],
      ),
    );
  }
}

/// Botón para crear algo al final de una sección que ya tiene contenido
/// (Victor, 2026-12-06): el mismo en Cursos, Pruebas, Habilidades y Planes.
/// Si la sección está vacía, va TarjetaCrear.
class BotonCrear extends StatelessWidget {
  const BotonCrear({super.key, required this.texto, required this.alTocar, this.sinBorde = false, this.rojo = false});
  final String texto;
  final VoidCallback? alTocar;

  /// Sin el borde, sobre fondos donde se ve de más (Victor, 2026-12-07).
  final bool sinBorde;

  /// Con el borde y el texto de la marca: para los botones de crear que se
  /// tienen que ver (Victor, 2026-12-09).
  final bool rojo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      // Sin borde va pegado a lo de arriba, con el mismo aire arriba y abajo.
      padding: EdgeInsets.only(top: sinBorde ? 0 : 10),
      child: sinBorde
          ? TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(0, 40), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              onPressed: alTocar,
              icon: const Icon(Symbols.add_rounded),
              label: Text(texto),
            )
          : OutlinedButton.icon(
              style: rojo
                  ? OutlinedButton.styleFrom(
                      foregroundColor: p.marcaTexto,
                      side: BorderSide(color: p.marcaTexto.withValues(alpha: 0.55)),
                    )
                  : null,
              onPressed: alTocar,
              icon: const Icon(Symbols.add_rounded),
              label: Text(texto),
            ),
    );
  }
}

/// Nombre del sistema de diseño para el título de sección (DISENO.md).
typedef TituloSeccion = EncabezadoSeccion;
