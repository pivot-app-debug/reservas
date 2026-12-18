import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../eventos/widgets_comunes.dart' show AvatarPersona;
import 'campo_busqueda.dart';
import 'espacio_barra.dart';
import 'flotante.dart';
import 'movimiento.dart';
import 'tema.dart';
import 'vidrio.dart';

/// Una persona para elegir en [SeleccionPersonasScreen].
class PersonaElegible {
  const PersonaElegible({required this.usuario, required this.nombre, this.foto = '', this.detalle = ''});
  final String usuario;
  final String nombre;
  final String foto;
  final String detalle;
}

/// Elegir varias personas con casillas y guardar al final (Victor,
/// 18-12-2026): para sumar o quitar del equipo técnico o de Personal de liga.
/// Lo elegido queda fijo arriba, así se ve a quién se suma o se quita antes de
/// guardar. Devuelve la selección final, o null si se sale sin guardar.
class SeleccionPersonasScreen extends StatefulWidget {
  const SeleccionPersonasScreen({super.key, required this.personas, required this.inicial, required this.hint});
  final List<PersonaElegible>? personas;
  final Set<String> inicial;
  final String hint;

  @override
  State<SeleccionPersonasScreen> createState() => _SeleccionPersonasScreenState();
}

class _SeleccionPersonasScreenState extends State<SeleccionPersonasScreen> {
  final _q = TextEditingController();
  String _query = '';
  late final Set<String> _sel = {...widget.inicial};

  // Si la lista llega después de abrir, la selección inicial llega con ella.
  @override
  void didUpdateWidget(SeleccionPersonasScreen old) {
    super.didUpdateWidget(old);
    if (old.personas == null && widget.personas != null) {
      _sel
        ..clear()
        ..addAll(widget.inicial);
    }
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  bool get _cambio => _sel.length != widget.inicial.length || !_sel.containsAll(widget.inicial);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final todas = widget.personas;
    final porUsuario = {for (final x in todas ?? const <PersonaElegible>[]) x.usuario: x};
    final q = _norm(_query.trim());
    final lista = [
      for (final x in todas ?? const <PersonaElegible>[])
        if (q.isEmpty || _norm('${x.nombre} ${x.usuario}').contains(q)) x,
    ]..sort((a, b) => _norm(a.nombre).compareTo(_norm(b.nombre)));
    final elegidas = [
      for (final u in _sel)
        if (porUsuario[u] != null) porUsuario[u]!,
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: CampoBusqueda(
          controller: _q,
          autofocus: false,
          hint: widget.hint,
          onChanged: (v) => setState(() => _query = v),
          onLimpiar: () => setState(() => _query = ''),
        ),
      ),
      floatingActionButton: AnimatedScale(
        scale: _cambio ? 1 : 0,
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        child: FloatingActionButton.extended(
          onPressed: _cambio ? () => Navigator.of(context).pop(_sel) : null,
          icon: const Icon(Symbols.check_rounded),
          label: const Text('Guardar'),
        ),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        transitionBuilder: Movimiento.fundido,
        child: todas == null
            ? const Center(key: ValueKey('c'), child: CircularProgressIndicator())
            : Column(
                key: const ValueKey('l'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: aireArriba(context)),
                  // Lo elegido, fijo arriba: un toque lo quita.
                  AnimatedSize(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    alignment: Alignment.topCenter,
                    child: elegidas.isEmpty
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final x in elegidas)
                                  // Grandes y en el color de lo elegido (Victor, 18-12-2026).
                                  Material(
                                    color: PivotExpresivo.activo(p),
                                    shape: const StadiumBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => setState(() => _sel.remove(x.usuario)),
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 38),
                                            const SizedBox(width: 10),
                                            Text(
                                              x.nombre,
                                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: PivotExpresivo.sobreActivo(p)),
                                            ),
                                            const SizedBox(width: 8),
                                            Icon(Symbols.close_rounded, size: 20, color: PivotExpresivo.sobreActivo(p)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(8, 0, 8, aireAbajo(context) + 24),
                      children: [
                        for (final x in lista)
                          CheckboxListTile(
                            value: _sel.contains(x.usuario),
                            onChanged: (v) => setState(() => v == true ? _sel.add(x.usuario) : _sel.remove(x.usuario)),
                            secondary: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 40),
                            title: Text(x.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: x.detalle.isEmpty ? null : Text(x.detalle),
                          ),
                        if (lista.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              'No hay resultados para esa búsqueda',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.textoSecundario),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
