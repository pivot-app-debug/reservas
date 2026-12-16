import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show HojaBase, abrirFormulario;
import 'campo_busqueda.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Elegir una o varias personas de una lista larga, con buscador (Victor,
/// 2026-12-11 noche: filtros de Tareas con muchas personas). Se abre como
/// formulario de pantalla completa (tiene teclado: nunca en una hoja de
/// abajo). Devuelve las elegidas o null si se cerró sin aceptar.
Future<Set<String>?> elegirVariasPersonas(
  BuildContext context, {
  required Map<String, String> opciones,
  required Set<String> elegidas,
  String titulo = 'Personas',
}) => abrirFormulario<Set<String>>(
  context,
  builder: (_) => _SelectorPersonas(opciones: opciones, elegidas: elegidas, titulo: titulo),
);

class _SelectorPersonas extends StatefulWidget {
  const _SelectorPersonas({required this.opciones, required this.elegidas, required this.titulo});
  final Map<String, String> opciones;
  final Set<String> elegidas;
  final String titulo;

  @override
  State<_SelectorPersonas> createState() => _SelectorPersonasState();
}

class _SelectorPersonasState extends State<_SelectorPersonas> {
  late final Set<String> _sel = {...widget.elegidas};
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  static String _plano(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final q = _plano(_q.text.trim());
    final lista = widget.opciones.entries.toList()..sort((a, b) => _plano(a.value).compareTo(_plano(b.value)));
    final visibles = [
      for (final e in lista)
        if (q.isEmpty || _plano(e.value).contains(q) || _sel.contains(e.key)) e,
    ];
    return HojaBase(
      titulo: widget.titulo,
      accion: (
        _sel.isEmpty ? 'Ver todas las personas' : (_sel.length == 1 ? 'Filtrar por 1 persona' : 'Filtrar por ${_sel.length} personas'),
        () => Navigator.of(context).pop(_sel),
      ),
      secundaria: _sel.isEmpty ? null : ('Quitar todas', () => setState(_sel.clear)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoBusqueda(controller: _q, hint: 'Buscar en personas', onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: visibles.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      widget.opciones.isEmpty ? 'No hay personas aún registradas' : 'No hay resultados con esos filtros',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textoSecundario),
                    ),
                  )
                : Material(
                    color: p.tarjeta,
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final e in visibles)
                          CheckboxListTile(
                            key: ValueKey(e.key),
                            value: _sel.contains(e.key),
                            title: Text(e.value),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (si) => setState(() => si == true ? _sel.add(e.key) : _sel.remove(e.key)),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
