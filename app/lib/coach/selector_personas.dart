import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../equipo/buscador_equipo.dart' show BuscadorEquipo;
import '../eventos/widgets_comunes.dart' show AvatarPersona;

/// Personas que coinciden con [q] (sin tildes ni mayúsculas, por cualquier
/// parte del nombre o del usuario), sin las ya elegidas; hasta [maximo].
List<Map<String, dynamic>> filtrarPersonas(List<Map<String, dynamic>> personas, String q, Set<String> elegidas, {int maximo = 6}) {
  final n = BuscadorEquipo.normalizar(q);
  if (n.isEmpty) return const [];
  final l = [
    for (final x in personas)
      if (!elegidas.contains('${x['username']}') &&
          (BuscadorEquipo.normalizar('${x['nombre'] ?? ''}').contains(n) || BuscadorEquipo.normalizar('${x['username'] ?? ''}').contains(n)))
        x,
  ];
  // Primero quien empieza con lo escrito.
  bool empieza(Map<String, dynamic> x) => BuscadorEquipo.normalizar('${x['nombre'] ?? ''}').startsWith(n);
  l.sort((a, b) => empieza(a) == empieza(b) ? 0 : (empieza(a) ? -1 : 1));
  return l.take(maximo).toList();
}

/// «¿A quiénes?» con buscador (QA 2026-12-03): antes una pill por persona,
/// enorme con mucha gente. «Todas las personas» o «Algunas personas»: las
/// elegidas quedan como chips y se suman buscando por nombre.
class SelectorPersonas extends StatefulWidget {
  const SelectorPersonas({super.key, required this.personas, required this.elegidas, required this.alCambiar});

  /// username, nombre y foto.
  final List<Map<String, dynamic>> personas;
  final Set<String> elegidas;
  final ValueChanged<Set<String>> alCambiar;

  @override
  State<SelectorPersonas> createState() => _SelectorPersonasState();
}

class _SelectorPersonasState extends State<SelectorPersonas> {
  late bool _algunas = widget.elegidas.isNotEmpty;
  final _q = TextEditingController();
  final _foco = FocusNode();

  @override
  void dispose() {
    _q.dispose();
    _foco.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _persona(String u) => widget.personas.where((x) => '${x['username']}' == u).firstOrNull;

  void _sumar(Map<String, dynamic> x) {
    widget.alCambiar({...widget.elegidas, '${x['username']}'});
    setState(_q.clear);
    _foco.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final resultados = filtrarPersonas(widget.personas, _q.text, widget.elegidas);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Todas las personas'),
              selected: !_algunas,
              onSelected: (_) {
                setState(() => _algunas = false);
                widget.alCambiar({});
              },
            ),
            ChoiceChip(label: const Text('Algunas personas'), selected: _algunas, onSelected: (_) => setState(() => _algunas = true)),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_algunas
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.elegidas.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final u in widget.elegidas)
                                InputChip(
                                  avatar: AvatarPersona(nombre: '${_persona(u)?['nombre'] ?? u}', foto: '${_persona(u)?['foto'] ?? ''}', tamano: 24),
                                  label: Text('${_persona(u)?['nombre'] ?? u}'),
                                  onDeleted: () => widget.alCambiar({...widget.elegidas}..remove(u)),
                                ),
                            ],
                          ),
                        ),
                      TextField(
                        controller: _q,
                        focusNode: _foco,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          if (resultados.length == 1) _sumar(resultados.single);
                        },
                        decoration: InputDecoration(
                          hintText: 'Buscar por nombre para sumar',
                          isDense: true,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _q.text.isEmpty
                              ? null
                              : IconButton(tooltip: 'Borrar texto', icon: const Icon(Icons.close_rounded), onPressed: () => setState(_q.clear)),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Column(
                          key: ValueKey(_q.text),
                          children: [
                            for (final x in resultados)
                              ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 32),
                                title: Text(
                                  '${x['nombre']}',
                                  style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                                ),
                                subtitle: '${x['equipo'] ?? ''}'.isEmpty ? null : Text('${x['equipo']}', style: TextStyle(color: p.textoSecundario)),
                                trailing: Icon(Icons.add_circle_outline_rounded, color: p.marcaTexto),
                                onTap: () => _sumar(x),
                              ),
                            if (_q.text.trim().isNotEmpty && resultados.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text('Nadie coincide con «${_q.text.trim()}».', style: TextStyle(color: p.textoSecundario)),
                              ),
                          ],
                        ),
                      ),
                      if (widget.elegidas.isEmpty && _q.text.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Si no eliges a nadie, la prueba es para todas las personas.',
                            style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
