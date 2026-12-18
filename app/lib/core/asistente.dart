import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'fondo_pivot.dart';
import 'tema.dart';
import 'espacio_barra.dart';
import 'movimiento.dart';
import 'flotante.dart';
import 'vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Marco único para todos los asistentes por pasos de la app (crear evento,
/// temporada de descanso, nuevo lugar, asistencia anticipada…), pedido
/// 2026-11-06: misma experiencia en todos.
/// - Barra de progreso arriba que se llena con suavidad.
/// - Entre pasos, la transición "eje compartido" de Material: el paso actual
///   sale hacia un lado y el nuevo entra desde el otro (hacia atrás, al revés).
/// - Título grande del paso + ayuda opcional, y un único botón fijo abajo.
/// - Atrás (flecha o gesto del sistema) vuelve un paso; en el primero, sale.
class Asistente extends StatelessWidget {
  const Asistente({
    super.key,
    required this.titulo,
    required this.indice,
    required this.total,
    required this.tituloPaso,
    this.ayuda,
    required this.clavePaso,
    required this.cuerpo,
    required this.adelante,
    required this.alAtras,
    this.textoBoton,
    this.alContinuar,
    this.ocupado = false,
    this.acciones = const [],
    this.alSaltar,
    this.textoSaltar = 'Omitir',
    this.fundido = true,
  });

  /// Paso opcional: debajo del botón principal va «Omitir»
  /// (DISENO.md 5). Sin [alSaltar] no se muestra.
  final VoidCallback? alSaltar;
  final String textoSaltar;

  /// Botones a la derecha de la barra (ej. Borrar al editar).
  final List<Widget> acciones;

  final String titulo;
  final int indice;
  final int total;
  final String tituloPaso;
  final String? ayuda;
  final Object clavePaso;
  final Widget cuerpo;

  /// Sin fundido arriba: el paso lo pone donde va, por ejemplo debajo de su
  /// buscador (Victor, 18-12-2026).
  final bool fundido;
  final bool adelante;
  final VoidCallback alAtras;

  /// Sin texto, el paso no muestra botón (por ejemplo, cuando tocar una
  /// opción ya avanza sola).
  final String? textoBoton;
  final VoidCallback? alContinuar;
  final bool ocupado;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final t = Theme.of(context).textTheme;
    return PopScope(
      canPop: indice == 0,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) alAtras();
      },
      child: Scaffold(
        // El paso pasa por detrás de la cabecera y arranca debajo de ella
        // (Victor, 2026-12-11).
        extendBodyBehindAppBar: true,
        // Estilo expresivo (mockup «Asistente», 2026-12-11): atrás redondo y
        // flotante, y los pasos en un pill de vidrio a su lado.
        // Sin AppBar: su recorte cortaba la sombra de los pills y dejaba una
        // banda (mockup «Asistente»: nada detrás de los pills).
        appBar: CabeceraAsistente(indice: indice, total: total, alAtras: alAtras, acciones: acciones, nombre: tituloPaso),
        body: PageTransitionSwitcher(
          duration: Movimiento.largo,
          reverse: !adelante,
          transitionBuilder: Movimiento.pasoAsistente,
          child: KeyedSubtree(
            key: ValueKey(clavePaso),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // El nombre del asistente, chico, arriba del paso.
                      Text(
                        titulo,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textoSecundario),
                      ),
                      const SizedBox(height: 4),
                      Text(tituloPaso, style: t.headlineMedium?.copyWith(fontSize: 30, height: 1.1, fontWeight: FontWeight.w800)),
                      if (ayuda != null) ...[const SizedBox(height: 6), Text(ayuda!, style: TextStyle(fontSize: 14, height: 1.4, color: p.textoSecundario))],
                    ],
                  ),
                ),
                // El paso se desliza bajo el título con un fundido, sin corte
                // duro (Victor, 2026-12-11 noche).
                Expanded(child: fundido ? FundidoArriba(child: cuerpo) : cuerpo),
              ],
            ),
          ),
        ),
        bottomNavigationBar: AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          child: textoBoton == null
              ? const SizedBox(width: double.infinity)
              : BarraAbajo(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        style: EstiloBoton.principal,
                        onPressed: ocupado ? null : alContinuar,
                        child: AnimatedSwitcher(
                          duration: Movimiento.corto,
                          child: ocupado
                              ? SizedBox(
                                  key: const ValueKey('ocupado'),
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: p.sobreMarca),
                                )
                              : Text(textoBoton!, key: ValueKey(textoBoton)),
                        ),
                      ),
                      AnimatedSize(
                        duration: Movimiento.medio,
                        curve: Movimiento.curva,
                        child: alSaltar == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: TextButton(onPressed: ocupado ? null : alSaltar, child: Text(textoSaltar)),
                              ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Cabecera de todo asistente (mockup «Asistente», 2026-12-11): atrás
/// redondo flotante (una × en el primer paso) y, al lado, un pill de vidrio
/// con «Paso N de M» y un segmento por paso. Sin `AppBar` ni banda: los pills
/// flotan solos y su sombra no se corta. La usan [Asistente] y Crear liga.
class CabeceraAsistente extends StatelessWidget implements PreferredSizeWidget {
  const CabeceraAsistente({
    super.key,
    required this.indice,
    required this.total,
    required this.alAtras,
    this.acciones = const [],
    this.ocupado = false,
    this.nombre,
  });
  final int indice;

  /// Nombre del paso (no se muestra: va grande debajo).
  final String? nombre;
  final int total;
  final VoidCallback alAtras;

  /// Botones redondos a la derecha (ej. Borrar al editar).
  final List<Widget> acciones;

  /// Mientras se guarda, el atrás no responde.
  final bool ocupado;

  static const alto = 68.0;

  @override
  Size get preferredSize => const Size.fromHeight(alto);

  @override
  Widget build(BuildContext context) {
    final primero = indice == 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: estiloBarraSistema(Theme.of(context).brightness),
      child: Stack(
        children: [
          // Lo de atrás no se ve de la mitad de los pills hacia arriba.
          Positioned.fill(
            child: FondoCopia(solido: MediaQuery.viewPaddingOf(context).top + alto / 2, fundido: PillFlotante.altoBase / 2),
          ),
          SafeArea(
            bottom: false,
            child: SizedBox(
              height: alto,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    PillFlotante(
                      alto: 52,
                      circulo: true,
                      child: IconoFlotante(
                        tooltip: primero ? 'Cerrar' : 'Atrás',
                        icono: AnimatedSwitcher(
                          duration: Movimiento.corto,
                          child: Icon(primero ? Symbols.close_rounded : Symbols.arrow_back_rounded, key: ValueKey(primero)),
                        ),
                        alTocar: ocupado ? null : (primero ? () => Navigator.of(context).maybePop() : alAtras),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PillFlotante(
                        alto: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: EncabezadoPasos(indice: indice, total: total, nombre: nombre),
                      ),
                    ),
                    for (final a in acciones) ...[const SizedBox(width: 8), PillFlotante(alto: 52, circulo: true, child: a)],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botones de los asistentes y de las pantallas de entrada (DISENO.md 5 y 6):
/// redondos de 56; el secundario en la superficie secundaria, sin borde.
class EstiloBoton {
  EstiloBoton._();
  static final principal = FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder());
  static ButtonStyle secundario(PivotPaleta p) => OutlinedButton.styleFrom(
    minimumSize: const Size.fromHeight(56),
    shape: const StadiumBorder(),
    side: BorderSide.none,
    backgroundColor: PivotExpresivo.secundaria(p),
    foregroundColor: p.texto,
  );
}

/// Tarjeta de opción grande (ícono + título + texto) para los asistentes.
class OpcionAsistente extends StatelessWidget {
  const OpcionAsistente({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.activa,
    required this.alTocar,
    this.habilitada = true,
    this.iconoFinal,
    this.iconoWidget,
  });
  final IconData icono;

  /// Reemplaza a [icono] en la izquierda (por ejemplo, el logo de un equipo)
  /// (Victor, 2026-12-15).
  final Widget? iconoWidget;

  /// Ícono a la derecha en vez de la flecha (por ejemplo, «ya tiene plan»).
  final IconData? iconoFinal;

  /// Deshabilitada se ve atenuada, pero el toque sigue llegando para explicar por qué.
  final bool habilitada;
  final String titulo;
  final String texto;
  final bool activa;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedOpacity(
        duration: Movimiento.corto,
        opacity: habilitada ? 1 : 0.45,
        child: AnimatedContainer(
          duration: Movimiento.corto,
          // Elegida en rojo sutil, sin borde (mockup «Asistente», 2026-12-11).
          decoration: BoxDecoration(color: activa ? PivotExpresivo.activo(p) : p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              onTap: alTocar,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    iconoWidget ?? Icon(icono, size: 28, color: p.marcaTexto),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.texto),
                          ),
                          const SizedBox(height: 2),
                          Text(texto, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                        ],
                      ),
                    ),
                    Icon(iconoFinal ?? Symbols.chevron_right_rounded, color: iconoFinal != null ? p.marcaTexto : p.textoSecundario),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Paso N de M», el nombre del paso y una barra: arriba de todo asistente
/// (crear liga, eventos, fiestas, cursos, tareas…). Cambiarlo aquí lo cambia
/// en todos (DISENO.md).
class EncabezadoPasos extends StatelessWidget {
  const EncabezadoPasos({super.key, required this.indice, required this.total, this.nombre});
  final int indice;
  final int total;

  /// No se muestra: el título del paso ya va grande debajo (no se repite).
  final String? nombre;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final n = (indice + 1).clamp(1, total < 1 ? 1 : total);
    final texto = Text(
      'Paso $n de $total',
      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.texto),
    );
    // Un segmento por paso (mockup «Asistente»); con muchos pasos, una barra.
    final Widget barra = total > 12 || total < 1
        ? ClipRRect(
            borderRadius: BorderRadius.circular(PivotRadios.chip),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: total < 1 ? 1 : n / total),
              duration: Movimiento.largo,
              curve: Movimiento.curva,
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 6, color: p.marca, backgroundColor: PivotExpresivo.secundaria(p)),
            ),
          )
        : Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: AnimatedContainer(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    height: 6,
                    decoration: BoxDecoration(color: i < n ? p.marca : PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                  ),
                ),
              ],
            ],
          );
    return Row(
      children: [
        texto,
        const SizedBox(width: 12),
        Expanded(child: barra),
      ],
    );
  }
}
