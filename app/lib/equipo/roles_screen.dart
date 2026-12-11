import 'package:flutter/material.dart';

import '../core/tema.dart';
import 'equipo_repo.dart';
import '../core/vidrio.dart';
import '../core/movimiento.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Roles del equipo (Victor, 2026-11-12): catálogo de la liga con los del
/// deporte precargados. Solo Pivots. Renombrar cambia el nombre en todas las
/// fichas; borrar uno en uso pide confirmar y lo quita de esas fichas.
/// Mantener presionado y arrastrar cambia el orden.
class RolesScreen extends StatefulWidget {
  const RolesScreen({super.key, required this.repo});
  final EquipoRepo repo;

  @override
  State<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends State<RolesScreen> {
  EquipoRepo get repo => widget.repo;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    repo.cargarRoles();
  }

  Future<void> _hacer(String accion, {String? nombre, String? nuevo, List<String>? lista, String? ok}) async {
    setState(() => _guardando = true);
    final error = await repo.cambiarRol(accion, nombre: nombre, nuevo: nuevo, lista: lista);
    if (!mounted) return;
    setState(() => _guardando = false);
    final texto = error ?? ok;
    if (texto != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(texto)));
    }
  }

  static String _personas(int n) => n == 1 ? '1 persona' : '$n personas';

  Future<void> _crear() async {
    final n = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => EditarRolScreen(repo: repo)));
    if (n == null || n.isEmpty || !mounted) return;
    await _hacer('crear', nombre: n, ok: 'Rol creado');
  }

  Future<void> _renombrar(String r) async {
    final n = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditarRolScreen(repo: repo, actual: r),
      ),
    );
    if (n == null || n.isEmpty || n == r || !mounted) return;
    await _hacer('renombrar', nombre: r, nuevo: n, ok: 'Rol renombrado');
  }

  Future<void> _borrar(String r) async {
    final n = repo.rolesEnUso[r] ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Borrar "$r"?'),
        content: Text(n > 0 ? 'Se le quitará este rol a ${_personas(n)}.' : 'Nadie tiene este rol todavía.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _hacer('borrar', nombre: r, ok: 'Rol borrado');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Roles del equipo', style: TextStyle(fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: AnimatedOpacity(opacity: _guardando ? 1 : 0, duration: Movimiento.corto, child: const LinearProgressIndicator(minHeight: 3)),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _guardando ? null : _crear,
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Nuevo rol'),
      ),
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) {
          final roles = repo.roles;
          return ReorderableListView.builder(
            padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 96 + MediaQuery.paddingOf(context).bottom),
            header: Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                'Cada persona elige sus roles en su ficha. Mantén presionado un rol para cambiar el orden.',
                style: TextStyle(fontSize: 13.5, color: p.textoSecundario),
              ),
            ),
            itemCount: roles.length,
            onReorderItem: (de, a) {
              final l = [...roles];
              final r = l.removeAt(de);
              l.insert(a, r);
              repo.roles = l; // se ve al instante
              setState(() {});
              _hacer('ordenar', lista: l);
            },
            itemBuilder: (context, i) {
              final r = roles[i];
              final n = repo.rolesEnUso[r] ?? 0;
              return Padding(
                key: ValueKey(r),
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: p.tarjeta,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                    leading: Icon(Symbols.shield_rounded, color: p.marcaTexto),
                    title: Text(nombreRol(r), style: const TextStyle(fontWeight: FontWeight.w600)),
                    // Coach es fijo: no se renombra ni se borra (Victor, 2026-11-17).
                    subtitle: Text(r == 'Coach' ? 'Fijo · pasa por revisión de un Pivot' : (n == 0 ? 'Nadie todavía' : _personas(n))),
                    onTap: _guardando || r == 'Coach' ? null : () => _renombrar(r),
                    trailing: r == 'Coach'
                        ? Icon(Symbols.lock_outline_rounded, color: p.textoSecundario)
                        : IconButton(tooltip: 'Borrar rol', icon: const Icon(Symbols.delete_outline_rounded), onPressed: _guardando ? null : () => _borrar(r)),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Subsección para crear o renombrar un rol. Reemplaza el showDialog de un campo
/// para evitar cierres accidentales al escribir con el teclado abierto.
class EditarRolScreen extends StatefulWidget {
  const EditarRolScreen({super.key, required this.repo, this.actual});
  final EquipoRepo repo;
  final String? actual;

  @override
  State<EditarRolScreen> createState() => _EditarRolScreenState();
}

class _EditarRolScreenState extends State<EditarRolScreen> {
  late final ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    ctl.text = widget.actual ?? '';
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final enUso = widget.actual != null ? (widget.repo.rolesEnUso[widget.actual!] ?? 0) : 0;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(widget.actual == null ? 'Nuevo rol' : 'Renombrar rol', style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (enUso > 0)
                Text('Cambiará en la ficha de ${enUso == 1 ? '1 persona' : '$enUso personas'}.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Ej. Capitán'),
                onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: () => Navigator.of(context).pop(ctl.text.trim()), child: const Text('Guardar')),
            ],
          ),
        ),
      ),
    );
  }
}
