import 'package:flutter/material.dart';

import '../core/asistente.dart';
import '../core/campo_busqueda.dart';
import '../core/esqueleto.dart';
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (porNombre.length > 5) ...[
          CampoBusqueda(
            controller: _buscar,
            hint: 'Buscar lugar',
            onChanged: (v) => setState(() => _busqueda = v),
          ),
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
            padding: const EdgeInsets.all(16),
            child: Text('Ningún lugar coincide con la búsqueda.', style: TextStyle(color: p.textoSecundario)),
          ),
        // El elegido va primero y pregunta si sus datos están bien, en vez de
        // repetirlo arriba como «Editar …» (Victor, 2026-12-05).
        for (final v in [...lista.where(esElegido), ...lista.where((v) => !esElegido(v))]) ...[
          OpcionAsistente(
            icono: ListaLugares.tieneMapa(v) ? Symbols.place_rounded : Symbols.location_off_rounded,
            titulo: '${v['lugar']}',
            texto: ListaLugares.tieneMapa(v) ? 'Con ubicación en el mapa' : 'Sin ubicación todavía',
            activa: esElegido(v),
            alTocar: () => widget.alElegir(v),
          ),
          if (esElegido(v) && widget.alEditarElegido != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(ListaLugares.tieneMapa(v) ? '¿Los datos están bien?' : 'Le falta la ubicación en el mapa.', style: TextStyle(color: p.textoSecundario)),
                  if (ListaLugares.tieneMapa(v)) OutlinedButton(onPressed: () => widget.alElegir(v), child: const Text('Sí, están bien')),
                  FilledButton.tonal(onPressed: widget.alEditarElegido, child: Text(ListaLugares.tieneMapa(v) ? 'Corregir' : 'Agregar ubicación')),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
