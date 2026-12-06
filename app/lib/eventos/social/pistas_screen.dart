import 'package:flutter/material.dart';

import '../../core/cambios_sin_guardar.dart';
import '../../core/desplegable.dart';
import '../../core/tema.dart';
import 'social_repo.dart';
import '../../core/movimiento.dart';

/// Pistas sobre mí y wishlist (como Drawnames). Quedan guardadas para el año
/// siguiente; se pueden actualizar cuando quieras.
class PistasScreen extends StatefulWidget {
  const PistasScreen({super.key, required this.repo, required this.inicial});
  final SocialRepo repo;
  final PerfilSocial inicial;

  @override
  State<PistasScreen> createState() => _PistasScreenState();
}

const _sugerenciasGustos = [
  'Chocolate', 'Café', 'Té', 'Libros', 'Plantas', 'Música', 'Videojuegos', 'Juegos de mesa', 'Manualidades', 'Equipamiento deportivo', //
  'Cocina', 'Viajes', 'Maquillaje', 'Stickers', 'Velas', 'Cómics', 'Anime', 'Mascotas', 'Fotografía', 'Accesorios', 'Snacks salados',
];
const _sugerenciasSobreMi = [
  'Soy vegetarianx', 'Soy veganx', 'Tengo mascota', 'Prefiero lo práctico', 'Colecciono cosas', 'Siempre tengo frío', //
  'Me encanta lo hecho a mano', 'Tomo café todos los días', 'No tomo alcohol', 'Me gusta lo personalizado',
];
const _sugerenciasNo = ['Ropa', 'Perfumes', 'Dulces', 'Alcohol', 'Peluches', 'Adornos', 'Tazas', 'Cosas con olor fuerte', 'Maquillaje'];
const _tallasCamiseta = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

class _PistasScreenState extends State<PistasScreen> {
  late final PerfilSocial _p = PerfilSocial.desde(widget.inicial.aJson());
  final _medias = TextEditingController();
  late final List<TextEditingController> _links = [
    for (final l in _p.wishlistLink.split(RegExp(r'\s+')).where((x) => x.isNotEmpty)) TextEditingController(text: l),
    if (_p.wishlistLink.trim().isEmpty) TextEditingController(),
  ];
  bool _guardando = false, _cambios = false;

  @override
  void initState() {
    super.initState();
    _medias.text = _p.tallas['medias'] ?? '';
  }

  @override
  void dispose() {
    _medias.dispose();
    for (final c in _links) {
      c.dispose();
    }
    _abierto.dispose();
    super.dispose();
  }

  void _cambio(VoidCallback f) => setState(() {
    f();
    _cambios = true;
  });

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    _p.wishlistLink = [for (final c in _links) c.text.trim()].where((x) => x.isNotEmpty).join('\n');
    final m = _medias.text.trim();
    if (m.isEmpty) {
      _p.tallas.remove('medias');
    } else {
      _p.tallas['medias'] = m;
    }
    try {
      await widget.repo.guardarPerfil(_p);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pistas guardadas. Quedan listas también para el próximo año.')));
      setState(() => _cambios = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(true);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _editarDeseo([ItemDeseo? item]) async {
    final texto = TextEditingController(text: item?.texto ?? '');
    final nota = TextEditingController(text: item?.nota ?? '');
    final link = TextEditingController(text: item?.link ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(item == null ? 'Agregar un regalo' : 'Editar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: texto,
                autofocus: true,
                maxLength: 80,
                decoration: const InputDecoration(labelText: '¿Qué te gustaría?'),
              ),
              TextField(
                controller: nota,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Nota (opcional)', hintText: 'Color, marca, talla…'),
              ),
              TextField(
                controller: link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Enlace (opcional)', hintText: 'Pega el enlace de la tienda'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
        ],
      ),
    );
    final t = texto.text.trim(), n = nota.text.trim(), l = link.text.trim();
    texto.dispose();
    nota.dispose();
    link.dispose();
    if (ok != true || t.isEmpty) return;
    _cambio(() {
      if (item == null) {
        _p.wishlist.add(ItemDeseo(texto: t, nota: n, link: l));
      } else {
        item
          ..texto = t
          ..nota = n
          ..link = l;
      }
    });
  }

  /// Qué bloque está abierto: uno a la vez (Victor, 2026-12-05).
  final _abierto = ValueNotifier<String>('gustos');

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final ideas = _p.gustos.where((g) => !_p.wishlist.any((w) => w.texto.toLowerCase() == g.toLowerCase())).toList();
    Widget seccion(String id, String titulo, int? n, Widget hijo, {(String, String)? info, Widget? accion}) =>
        SeccionDesplegable(grupo: _abierto, id: id, titulo: titulo, cantidad: n == null || n == 0 ? null : n, info: info, accion: accion, hijo: hijo);
    final tallas = (_p.tallas['camiseta'] ?? '').isNotEmpty ? 1 : 0;
    // Ordenado en desplegables, sin botones sueltos; Guardar aparece solo con cambios (Victor, 2026-12-05).
    return ProtegerCambios(
      hayCambios: _cambios,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mis pistas'),
          actions: [
            IconButton(
              tooltip: 'Sobre mis pistas',
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: () => mostrarInfo(
                context,
                'Sobre mis pistas',
                'Ayudan a tu amigo secreto a elegir tu regalo. Solo la persona que te toque las ve, y quedan guardadas para el próximo año.',
              ),
            ),
          ],
        ),
        bottomNavigationBar: BotonGuardarCambios(hayCambios: _cambios, guardando: _guardando, alGuardar: _guardar, texto: 'Guardar mis pistas'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            seccion(
              'gustos',
              'Lo que me gusta',
              _p.gustos.length,
              _ListaPistas(items: _p.gustos, sugerencias: _sugerenciasGustos, alCambiar: () => _cambio(() {})),
            ),
            seccion('sobre', 'Sobre mí', _p.sobreMi.length, _ListaPistas(items: _p.sobreMi, sugerencias: _sugerenciasSobreMi, alCambiar: () => _cambio(() {}))),
            seccion(
              'no',
              'No quiero que me regalen',
              _p.noRegalar.length,
              _ListaPistas(items: _p.noRegalar, sugerencias: _sugerenciasNo, alCambiar: () => _cambio(() {})),
            ),
            seccion(
              'tallas',
              'Talla de camiseta',
              tallas,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Camiseta', style: TextStyle(color: p.textoSecundario)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _tallasCamiseta)
                        ChoiceChip(
                          label: Text(t),
                          selected: _p.tallas['camiseta'] == t,
                          onSelected: (x) => _cambio(() => x ? _p.tallas['camiseta'] = t : _p.tallas.remove('camiseta')),
                        ),
                    ],
                  ),

                  // Sin medias: solo camiseta (Victor, 2026-12-06).
                ],
              ),
            ),
            seccion(
              'deseos',
              'Regalos que me gustaría recibir',
              _p.wishlist.length,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_p.wishlist.isNotEmpty)
                    Material(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final d in _p.wishlist)
                            ListTile(
                              leading: Icon(Icons.card_giftcard_rounded, color: p.textoSecundario),
                              title: Text(d.texto),
                              subtitle: (d.nota.isEmpty && d.link.isEmpty)
                                  ? null
                                  : Text([d.nota, if (d.link.isNotEmpty) 'Con enlace'].where((x) => x.isNotEmpty).join(' · ')),
                              onTap: () => _editarDeseo(d),
                              trailing: IconButton(
                                tooltip: 'Quitar',
                                icon: Icon(Icons.close_rounded, color: p.textoSecundario),
                                onPressed: () => _cambio(() => _p.wishlist.remove(d)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _p.wishlist.length >= 20 ? null : () => _editarDeseo(),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Agregar un regalo'),
                    ),
                  ),
                  if (ideas.isNotEmpty) ...[
                    Text('Ideas desde lo que te gusta', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final g in ideas.take(8))
                          ActionChip(
                            avatar: const Icon(Icons.add_rounded, size: 16),
                            label: Text(g),
                            onPressed: _p.wishlist.length >= 20 ? null : () => _cambio(() => _p.wishlist.add(ItemDeseo(texto: g))),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            seccion(
              'otra',
              'Mi lista en otra app',
              _links.where((c) => c.text.trim().isNotEmpty).length,
              info: (
                'Lista en otra app',
                'Puedes crear tu lista en Wishdeck (wishdeck.app), Amazon u otra app, con fotos y enlaces de cualquier tienda, y pegar aquí el enlace. '
                    'Solo la ve quien te regala, pero cualquiera que tenga ese enlace puede abrir la lista.',
              ),
              // Más de una lista (Victor, 2026-12-06): un campo por enlace y + para otro.
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, c) in _links.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: c,
                        keyboardType: TextInputType.url,
                        decoration: InputDecoration(
                          labelText: _links.length == 1 ? 'Enlace de mi lista' : 'Enlace de mi lista ${i + 1}',
                          prefixIcon: const Icon(Icons.link_rounded),
                          suffixIcon: _links.length == 1
                              ? null
                              : IconButton(
                                  tooltip: 'Quitar',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () => _cambio(() => _links.removeAt(i).dispose()),
                                ),
                        ),
                        onChanged: (_) => setState(() => _cambios = true),
                      ),
                    ),
                  if (_links.length < 5)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _links.add(TextEditingController())),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Agregar otra lista'),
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

/// Lista de pistas con un campo para escribir y sugerencias en chips que se
/// agregan a la lista con un toque.
class _ListaPistas extends StatefulWidget {
  const _ListaPistas({required this.items, required this.sugerencias, required this.alCambiar});
  final List<String> items;
  final List<String> sugerencias;
  final VoidCallback alCambiar;

  @override
  State<_ListaPistas> createState() => _ListaPistasState();
}

class _ListaPistasState extends State<_ListaPistas> {
  bool _tiene(String t) => widget.items.any((x) => x.toLowerCase() == t.toLowerCase());

  void _agregar(String t) {
    final v = t.trim();
    if (v.isEmpty || _tiene(v) || widget.items.length >= 30) return;
    widget.items.add(v);
    widget.alCambiar();
  }

  /// Una pista propia, en una ventana (no en una hoja de abajo).
  Future<void> _otra() async {
    final c = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Agregar una pista'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Por ejemplo: plantas'),
          onSubmitted: (v) => Navigator.pop(d, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Agregar')),
        ],
      ),
    );
    if (t != null) _agregar(t);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final sugeridas = widget.sugerencias.where((s) => !_tiene(s)).toList();
    // Sin campo para escribir (Victor, 2026-12-06): las elegidas arriba; las
    // sugerencias en una fila que se desliza y al final un + para una propia.
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.items.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in widget.items)
                  InputChip(
                    label: Text(t),
                    selected: true,
                    showCheckmark: false,
                    onDeleted: () {
                      widget.items.remove(t);
                      widget.alCambiar();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final s in sugeridas)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(label: Text(s), onPressed: () => _agregar(s)),
                  ),
                ActionChip(
                  avatar: Icon(Icons.add_rounded, size: 18, color: p.sobreMarca),
                  label: Text(
                    'Otra',
                    style: TextStyle(color: p.sobreMarca, fontWeight: FontWeight.w700),
                  ),
                  backgroundColor: p.marca,
                  side: BorderSide.none,
                  onPressed: _otra,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
