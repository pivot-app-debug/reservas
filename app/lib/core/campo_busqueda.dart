import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;

import 'tema.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Buscador compartido de Pivot (Victor, 2026-12-09): todos los buscadores de
/// la app se ven igual de grandes, como el de Mi perfil y los de Ajustes de
/// Android: alto único, esquinas de tarjeta, lupa a la izquierda y × para
/// borrar cuando hay texto. Ver DISENO.md.
class CampoBusqueda extends StatefulWidget {
  const CampoBusqueda({
    super.key,
    required this.controller,
    this.focusNode,
    this.hint = 'Buscar',
    this.onChanged,
    this.onLimpiar,
    this.onSubmitted,
    this.autofocus = false,
    this.suave = false,
    this.cargando = false,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.accion,
    this.onCerrar,
  });

  /// Con esto, la × también cierra el buscador: un toque borra el texto y,
  /// sin texto, otro toque lo cierra (Victor, 2026-12-11: había dos ×).
  final VoidCallback? onCerrar;

  /// Alto único de todos los buscadores (Victor, 2026-12-09).
  static const alto = 58.0;

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String>? onChanged;

  /// Se llama después de vaciar el campo con la × (para limpiar resultados,
  /// avisos o lo que la pantalla guarde aparte).
  final VoidCallback? onLimpiar;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  /// Fondo `p.suave` en vez de `p.tarjeta` (para cuando el campo va sobre una
  /// tarjeta del mismo color).
  final bool suave;

  /// Muestra el indicador de carga a la derecha mientras se busca.
  final bool cargando;

  /// Tope de caracteres (sin el contador debajo, que no entra en el alto).
  final int? maxLength;
  final TextCapitalization textCapitalization;

  /// Acción extra a la derecha (por ejemplo el botón de filtros de Liga),
  /// para los buscadores que la tenían pegada (Victor, 2026-12-09).
  final Widget? accion;

  @override
  State<CampoBusqueda> createState() => _CampoBusquedaState();
}

/// Variante de [CampoBusqueda] para el `title` de un `AppBar` (Victor,
/// 2026-12-09): la lupa de la barra expande el campo y queda con el mismo alto
/// y estilo, con el foco puesto para escribir enseguida. Mismos parámetros que
/// [CampoBusqueda].
class CampoBusquedaBarra extends StatelessWidget {
  const CampoBusquedaBarra({
    super.key,
    required this.controller,
    this.focusNode,
    this.hint = 'Buscar',
    this.onChanged,
    this.onLimpiar,
    this.onSubmitted,
    this.autofocus = true,
    this.suave = false,
    this.cargando = false,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.accion,
    this.onCerrar,
  });

  final VoidCallback? onCerrar;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onLimpiar;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final bool suave;
  final bool cargando;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final Widget? accion;

  @override
  Widget build(BuildContext context) => CampoBusqueda(
    controller: controller,
    focusNode: focusNode,
    hint: hint,
    onChanged: onChanged,
    onLimpiar: onLimpiar,
    onSubmitted: onSubmitted,
    autofocus: autofocus,
    suave: suave,
    cargando: cargando,
    maxLength: maxLength,
    textCapitalization: textCapitalization,
    accion: accion,
    onCerrar: onCerrar,
  );
}

class _CampoBusquedaState extends State<CampoBusqueda> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_alCambiarTexto);
  }

  @override
  void didUpdateWidget(CampoBusqueda old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_alCambiarTexto);
      widget.controller.addListener(_alCambiarTexto);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_alCambiarTexto);
    super.dispose();
  }

  /// La × aparece y desaparece con el texto, también si lo cambia la pantalla.
  void _alCambiarTexto() {
    if (mounted) setState(() {});
  }

  void _limpiar() {
    if (widget.controller.text.isEmpty) {
      widget.onCerrar?.call();
      return;
    }
    widget.controller.clear();
    widget.onChanged?.call('');
    widget.onLimpiar?.call();
  }

  /// Si «Buscar en xxx» no cabe en el campo, muestra solo «Buscar»
  /// (Victor, 2026-12-16).
  String _textoQueCabe(BuildContext context, double ancho, bool hayTexto) {
    const base = 'Buscar';
    if (widget.hint == base) return base;
    final reservado = 54.0 + (widget.accion != null ? 52.0 : 0) + (widget.onCerrar != null ? 48.0 : 0) + (widget.cargando && !hayTexto ? 34.0 : 0) + 8.0;
    final disponible = ancho - reservado;
    if (disponible <= 0) return base;
    final estilo = (Theme.of(context).textTheme.bodyLarge ?? const TextStyle()).merge(const TextStyle(fontSize: 16.5));
    final texto = TextPainter(
      text: TextSpan(text: widget.hint, style: estilo),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return texto.width <= disponible ? widget.hint : base;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    // Buscadores redondos y en rojo sutil (estilo expresivo, 2026-12-10).
    final borde = OutlineInputBorder(borderRadius: BorderRadius.circular(PivotRadios.chip), borderSide: BorderSide.none);
    final hayTexto = widget.controller.text.isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final hint = _textoQueCabe(context, constraints.maxWidth, hayTexto);
        // Vidrio con desenfoque real y casi opaco (Victor, 2026-12-11): en modo
        // búsqueda el contenido de atrás se leía a través del texto.
        final campo = SizedBox(
          height: CampoBusqueda.alto,
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            textCapitalization: widget.textCapitalization,
            textInputAction: TextInputAction.search,
            textAlignVertical: TextAlignVertical.center,
            inputFormatters: [if (widget.maxLength != null) LengthLimitingTextInputFormatter(widget.maxLength)],
            style: TextStyle(fontSize: 16.5, color: p.texto),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(fontSize: 16.5, color: p.sobreSuave.withValues(alpha: 0.7)),
              filled: true,
              fillColor: widget.suave ? PivotExpresivo.secundaria(p) : PivotExpresivo.buscador(p),
              isDense: true,
              contentPadding: EdgeInsets.zero,
              prefixIcon: Icon(Symbols.search_rounded, size: 26, color: p.sobreSuave),
              prefixIconConstraints: const BoxConstraints(minWidth: 54, minHeight: CampoBusqueda.alto),
              suffixIcon: (widget.accion != null || widget.cargando || hayTexto || widget.onCerrar != null)
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.cargando)
                          const Padding(
                            padding: EdgeInsets.only(right: 16),
                            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          )
                        else if (hayTexto || widget.onCerrar != null)
                          IconButton(
                            tooltip: hayTexto ? 'Borrar' : 'Cerrar la búsqueda',
                            icon: const Icon(Symbols.close_rounded, size: 24),
                            color: p.textoSecundario,
                            onPressed: _limpiar,
                          ),
                        if (widget.accion != null) widget.accion!,
                      ],
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: CampoBusqueda.alto),
              border: borde,
              enabledBorder: borde,
              focusedBorder: borde,
              disabledBorder: borde,
            ),
          ),
        );
        if (widget.suave) return campo;
        // Sólido y sin sombra (Victor, 2026-12-11 tarde).
        return ClipRRect(borderRadius: BorderRadius.circular(PivotRadios.chip), child: campo);
      },
    );
  }
}
