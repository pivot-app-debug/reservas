import 'package:flutter/material.dart';

import '../core/asistente.dart';
import '../core/campo_busqueda.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Paso "¿Dónde será?" de los asistentes (Victor, 2026-11-20): el mismo en
/// Nuevo evento y en Social o fiesta. Buscador, los lugares de la liga (uno
/// por nombre) y "Agregar un lugar". Debajo de cada lugar se dice si tiene
/// ubicación en el mapa, no el tipo de evento con el que se creó.
class ListaLugares extends StatefulWidget {
  const ListaLugares({
    super.key,
    required this.lugares,
    required this.elegido,
    required this.alElegir,
    required this.alAgregar,
    this.error,
    this.alReintentar,
    this.alEditarElegido,
    this.elegidoTieneMapa = true,
  });

  /// Editar el lugar elegido (nombre y ubicación en el mapa). null = no se ofrece.
  final VoidCallback? alEditarElegido;
  final bool elegidoTieneMapa;

  /// null = cargando.
  final List<Map<String, dynamic>>? lugares;
  final String? elegido;
  final void Function(Map<String, dynamic> lugar) alElegir;
  final VoidCallback alAgregar;
  final String? error;
  final VoidCallback? alReintentar;

  static bool tieneMapa(Map<String, dynamic> v) => '${v['google_maps'] ?? ''}'.trim().isNotEmpty;

  @override
  State<ListaLugares> createState() => _ListaLugaresState();
}

class _ListaLugaresState extends State<ListaLugares> {
  final _buscar = TextEditingController();
  String _busqueda = '';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    if (widget.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.error!),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: widget.alReintentar, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    final todos = widget.lugares;
    if (todos == null) return const EsqueletoFilas();
    // Un mismo lugar puede tener varias filas (una por horario o evento): se
    // muestra una vez, prefiriendo la que tiene ubicación.
    final porNombre = <String, Map<String, dynamic>>{};
    for (final v in todos) {
      final k = '${v['lugar'] ?? ''}'.trim().toLowerCase();
      if (k.isEmpty) continue;
      final antes = porNombre[k];
      if (antes == null || (!ListaLugares.tieneMapa(antes) && ListaLugares.tieneMapa(v))) porNombre[k] = v;
    }
    final q = _busqueda.trim().toLowerCase();
    final lista = porNombre.entries.where((e) => q.isEmpty || e.key.contains(q)).map((e) => e.value).toList()
      ..sort((a, b) => '${a['lugar']}'.toLowerCase().compareTo('${b['lugar']}'.toLowerCase()));
    final elegido = widget.elegido?.trim().toLowerCase();
    bool esElegido(Map<String, dynamic> v) => elegido != null && elegido.isNotEmpty && elegido == '${v['lugar']}'.trim().toLowerCase();
    // El elegido queda fijo arriba, para no perderlo de vista al buscar o
    // bajar por la lista (Victor, 2026-12-11 noche); la lista sigue debajo con
    // un fundido, sin borde.
    final fijo = porNombre.values.where(esElegido).firstOrNull;
    final resto = [
      for (final v in lista)
        if (!esElegido(v)) v,
    ];
    Widget opcion(Map<String, dynamic> v) => OpcionAsistente(
      icono: ListaLugares.tieneMapa(v) ? Symbols.place_rounded : Symbols.location_off_rounded,
      titulo: '${v['lugar']}',
      texto: ListaLugares.tieneMapa(v) ? 'Con ubicación en el mapa' : 'Sin ubicación todavía',
      activa: esElegido(v),
      alTocar: () => widget.alElegir(v),
    );
    final cabecera = AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Movimiento.medio,
        transitionBuilder: Movimiento.plegable,
        child: fijo == null
            ? const SizedBox(key: ValueKey('sin'), width: double.infinity)
            : Padding(
                key: ValueKey('fijo-${fijo['lugar']}'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    opcion(fijo),
                    if (widget.alEditarElegido != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              ListaLugares.tieneMapa(fijo) ? '¿Los datos están bien?' : 'Le falta la ubicación en el mapa.',
                              style: TextStyle(color: p.textoSecundario),
                            ),
                            if (ListaLugares.tieneMapa(fijo)) OutlinedButton(onPressed: () => widget.alElegir(fijo), child: const Text('Sí, están bien')),
                            FilledButton.tonal(onPressed: widget.alEditarElegido, child: Text(ListaLugares.tieneMapa(fijo) ? 'Corregir' : 'Agregar ubicación')),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cabecera,
        Expanded(
          child: FundidoArriba(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (porNombre.length > 5) ...[
                  CampoBusqueda(controller: _buscar, hint: 'Buscar en lugares', onChanged: (v) => setState(() => _busqueda = v)),
                  const SizedBox(height: 12),
                ],
                OpcionAsistente(
                  icono: Symbols.add_location_alt_rounded,
                  titulo: 'Agregar un lugar',
                  texto: 'Un lugar que todavía no está en la lista. La ubicación en el mapa es opcional.',
                  activa: false,
                  alTocar: widget.alAgregar,
                ),
                if (lista.isEmpty && q.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        Text(
                          'No hay resultados con esos filtros',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textoSecundario),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () {
                            _buscar.clear();
                            setState(() => _busqueda = '');
                          },
                          child: const Text('Quitar búsqueda'),
                        ),
                      ],
                    ),
                  ),
                for (final v in resto) opcion(v),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
