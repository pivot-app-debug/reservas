import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/tema.dart';
import '../finanzas/tesoreria_repo.dart';
import 'categorias_screen.dart' show elegirYSubirLogo;
import '../core/vidrio.dart';
import '../equipo/equipo_modelos.dart' show Integrante;
import '../equipo/equipo_repo.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Logo de un medio de pago (o su ícono sobre su color de énfasis).
class LogoMedio extends StatelessWidget {
  const LogoMedio({super.key, required this.medio, this.tamano = 44});
  final MedioPago medio;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final c = PivotMedios.de(medio.color);
    return ClipRRect(
      borderRadius: BorderRadius.circular(tamano * 0.28),
      child: SizedBox(
        width: tamano,
        height: tamano,
        child: medio.logo.isNotEmpty ? Image.network(medio.logo, fit: BoxFit.cover, errorBuilder: (_, _, _) => _icono(c)) : _icono(c),
      ),
    );
  }

  Widget _icono(Color c) => ColoredBox(
    color: c,
    child: Icon(medio.icono, color: PivotPaleta.sobreSeccion, size: tamano * 0.55),
  );
}

/// Mi Liga → Cobros → Formas de pago (Victor, 2026-11-13): lista editable de
/// medios genéricos. Quitar uno no cambia pagos pasados: cada pago guarda el
/// nombre del medio con que se hizo.
class FormasPagoScreen extends StatefulWidget {
  const FormasPagoScreen({super.key, required this.config});
  final ConfigLiga config;

  @override
  State<FormasPagoScreen> createState() => _FormasPagoScreenState();
}

class _FormasPagoScreenState extends State<FormasPagoScreen> {
  ConfigLiga get c => widget.config;
  late List<Map<String, dynamic>> _medios = [for (final m in c.medios) Map.of(m.m)];
  late final _whatsapp = TextEditingController(text: c.whatsappComprobante);
  bool _ocupado = false;

  List<Integrante> get _conTelefono => [
    for (final x in EquipoRepo.de(c.sesion).personas ?? const <Integrante>[])
      if (x.telefono.isNotEmpty) x,
  ]..sort((a, b) => a.nombreMostrar.toLowerCase().compareTo(b.nombreMostrar.toLowerCase()));

  String _numero(Integrante x) => x.prefijo.isEmpty ? x.telefono : '${x.prefijo}${x.telefono.replaceFirst(RegExp(r'^0+'), '')}';

  String _nombreWhatsapp() {
    final n = _whatsapp.text.trim();
    final x = _conTelefono.where((x) => _numero(x) == n || x.telefono == n).firstOrNull;
    return x == null ? '+$n' : '${x.nombreMostrar} · +$n';
  }

  Future<void> _elegirWhatsapp() async {
    final repo = EquipoRepo.de(c.sesion);
    if (repo.personas == null) await repo.cargar().catchError((_) {});
    if (!mounted) return;
    final gente = _conTelefono;
    final manual = TextEditingController(text: _whatsapp.text.trim());
    var aMano = gente.isEmpty;
    final elegido = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('¿Quién recibe los comprobantes?'),
          contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          content: SizedBox(
            width: 360,
            height: aMano ? null : 380,
            child: aMano
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: manual,
                      autofocus: true,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Número de WhatsApp', helperText: 'Con código de país, sin +'),
                    ),
                  )
                : ListView(
                    children: [
                      for (final x in gente)
                        ListTile(
                          title: Text(x.nombreMostrar),
                          subtitle: Text('+${_numero(x)}'),
                          trailing: _numero(x) == _whatsapp.text.trim() ? const Icon(Symbols.check_rounded) : null,
                          onTap: () => Navigator.pop(d, _numero(x)),
                        ),
                      ListTile(
                        leading: const Icon(Symbols.dialpad_rounded),
                        title: const Text('Escribir un número'),
                        subtitle: const Text('Para alguien sin WhatsApp en su perfil'),
                        onTap: () => set(() => aMano = true),
                      ),
                    ],
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
            if (aMano) FilledButton(onPressed: () => Navigator.pop(d, manual.text.replaceAll(RegExp(r'[^0-9]'), '')), child: const Text('Listo')),
          ],
        ),
      ),
    );
    manual.dispose();
    if (elegido == null || elegido == _whatsapp.text.trim()) return;
    setState(() => _whatsapp.text = elegido);
    await _guardar(ok: 'Los comprobantes llegarán a ese WhatsApp');
  }

  Future<void> _guardar({String ok = 'Guardado'}) async {
    setState(() => _ocupado = true);
    try {
      await c.guardar({
        'formasPago': jsonEncode({'medios': _medios, 'whatsapp': _whatsapp.text.trim()}),
      });
      if (!mounted) return;
      setState(() {
        _medios = [for (final m in c.medios) Map.of(m.m)];
        _ocupado = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar.')));
    }
  }

  Future<void> _editar([int? i]) async {
    final r = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (_) => _MedioScreen(config: c, medio: i == null ? null : Map.of(_medios[i])),
      ),
    );
    if (r == null || !mounted) return;
    if (r == 'borrar' && i != null) {
      final nombre = '${_medios[i]['nombre']}';
      setState(() => _medios.removeAt(i));
      await _guardar(ok: '$nombre quitado. Los pagos ya hechos con $nombre no cambian.');
    } else if (r is Map<String, dynamic>) {
      setState(() => i == null ? _medios.add(r) : _medios[i] = r);
      await _guardar();
    }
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
        title: const Text('Formas de pago', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: AbsorbPointer(
        absorbing: _ocupado,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 100 + MediaQuery.paddingOf(context).bottom),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text('Lo que ve cada persona al pagar una clase o la mensualidad, en este orden.', style: TextStyle(color: p.textoSecundario)),
            ),
            if (_medios.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Sin medios de pago: nadie podrá pagar desde la app.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.marcaTexto),
                ),
              ),
            // Mantener presionado el ícono de la derecha y arrastrar cambia el
            // orden en que se muestran al pagar (Victor, 2026-11-27).
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (de, a) {
                setState(() => _medios.insert(a, _medios.removeAt(de)));
                _guardar(ok: 'Orden guardado');
              },
              children: [
                for (final (i, m) in _medios.indexed)
                  Padding(
                    key: ValueKey(m['id']),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _editar(i),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(left: BorderSide(color: PivotMedios.de(MedioPago(m).color), width: 5)),
                          ),
                          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                          child: Row(
                            children: [
                              LogoMedio(medio: MedioPago(m)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      MedioPago(m).nombre,
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: p.texto),
                                    ),
                                    Text(MedioPago(m).nombreTipo, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                                  ],
                                ),
                              ),
                              Switch(
                                value: MedioPago(m).activo,
                                onChanged: (v) {
                                  setState(() => _medios[i]['activo'] = v);
                                  _guardar(ok: v ? '${m['nombre']} visible al pagar' : '${m['nombre']} oculto al pagar');
                                },
                              ),
                              ReorderableDragStartListener(
                                index: i,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                                  child: Icon(Symbols.drag_indicator_rounded, color: p.textoSecundario),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Elegir a alguien del equipo con WhatsApp o escribir un número (Victor, 2026-12-05).
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Icon(Symbols.chat_rounded, color: p.marcaTexto),
                title: const Text('Comprobantes por WhatsApp'),
                subtitle: Text(_whatsapp.text.trim().isEmpty ? 'Nadie todavía' : _nombreWhatsapp()),
                trailing: const Icon(Symbols.chevron_right_rounded),
                onTap: _ocupado ? null : _elegirWhatsapp,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(tooltip: 'Agregar medio de pago', onPressed: _ocupado ? null : _editar, child: const Icon(Symbols.add_rounded)),
    );
  }
}

/// Crear o editar un medio de pago.
class _MedioScreen extends StatefulWidget {
  const _MedioScreen({required this.config, this.medio});
  final ConfigLiga config;
  final Map<String, dynamic>? medio;

  @override
  State<_MedioScreen> createState() => _MedioScreenState();
}

class _MedioScreenState extends State<_MedioScreen> {
  late final Map<String, dynamic> _m =
      widget.medio ?? {'id': 'medio${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', 'tipo': 'billetera', 'color': 'verde', 'activo': true};
  late final _nombre = TextEditingController(text: '${_m['nombre'] ?? ''}');
  late final _enlace = TextEditingController(text: '${_m['enlace'] ?? ''}');
  late final _indicaciones = TextEditingController(text: '${_m['indicaciones'] ?? ''}');
  late final List<(TextEditingController, TextEditingController)> _datos = [
    for (final (e, v) in MedioPago(_m).datos) (TextEditingController(text: e), TextEditingController(text: v)),
  ];
  List<Map<String, dynamic>> _cuentas = const [];
  bool _subiendo = false;

  static const _tiposDato = ['N.º de cuenta', 'Tipo de cuenta', 'Titular', 'CI', 'DNI', 'Alias', 'Teléfono', 'Correo'];

  /// Datos con un nombre propio (elegido «Otro»).
  late final Set<TextEditingController> _otros = {
    for (final (e, _) in _datos)
      if (e.text.trim().isNotEmpty && !_tiposDato.contains(e.text.trim())) e,
  };

  Widget _tipoDato(TextEditingController e) {
    final actual = e.text.trim();
    final valor = _otros.contains(e) ? '__otro' : (_tiposDato.contains(actual) ? actual : null);
    return DropdownButtonFormField<String>(
      initialValue: valor,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Dato', isDense: true, border: InputBorder.none),
      items: [
        for (final o in _tiposDato) DropdownMenuItem(value: o, child: Text(o)),
        const DropdownMenuItem(value: '__otro', child: Text('Otro')),
      ],
      onChanged: (x) => setState(() {
        if (x == '__otro') {
          _otros.add(e);
          e.clear();
        } else if (x != null) {
          _otros.remove(e);
          e.text = x;
        }
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    TesoreriaRepo(widget.config.sesion)
        .accion('resumen')
        .then((r) {
          if (mounted) {
            setState(
              () => _cuentas = [
                for (final c in (r['cuentas'] as List? ?? const []))
                  if ((c as Map)['activa'] != false) c as Map<String, dynamic>,
              ],
            );
          }
        })
        .catchError((_) {});
  }

  String get _tipo => '${_m['tipo']}';

  Map<String, dynamic> get _resultado => {
    ..._m,
    'nombre': _nombre.text.trim().isEmpty ? MedioPago(_m).nombreTipo : _nombre.text.trim(),
    'enlace': _enlace.text.trim(),
    'indicaciones': _indicaciones.text.trim(),
    'datos': [
      for (final (e, v) in _datos)
        if (e.text.trim().isNotEmpty && v.text.trim().isNotEmpty) [e.text.trim(), v.text.trim()],
    ],
  };

  Future<void> _logo() async {
    setState(() => _subiendo = true);
    try {
      final u = await elegirYSubirLogo(context, widget.config.sesion, 'medio-${_m['id']}');
      if (u != null && mounted) setState(() => _m['logo'] = u);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo subir el logo.')));
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  Future<void> _borrar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Quitar ${_nombre.text.trim().isEmpty ? 'este medio' : _nombre.text.trim()}?'),
        content: const Text('Deja de aparecer al pagar. Los pagos y movimientos ya hechos con este medio no cambian ni se borran.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.of(context).pop('borrar');
  }

  Widget _titulo(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      t,
      style: TextStyle(fontWeight: FontWeight.w700, color: context.pivot.texto),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final medio = MedioPago(_resultado);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(widget.medio == null ? 'Nuevo medio de pago' : 'Editar medio', style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [if (widget.medio != null) IconButton(tooltip: 'Quitar', onPressed: _borrar, icon: const Icon(Symbols.delete_outline_rounded))],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 100 + MediaQuery.paddingOf(context).bottom),
        children: [
          Center(
            child: Column(
              children: [
                // Cámara en la esquina para subir el logo (Victor, 2026-12-05).
                InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: _subiendo ? null : _logo,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      LogoMedio(medio: medio, tamano: 84),
                      if (_subiendo) const Positioned.fill(child: Center(child: CircularProgressIndicator())),
                      Positioned(
                        right: -6,
                        bottom: -6,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: p.marca,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.fondo, width: 2),
                          ),
                          child: Icon(Symbols.photo_camera_rounded, size: 16, color: p.sobreMarca),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (medio.logo.isNotEmpty) TextButton(onPressed: () => setState(() => _m['logo'] = ''), child: const Text('Quitar logo')),
              ],
            ),
          ),
          TextField(
            controller: _nombre,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Nombre que ve la persona'),
          ),
          _titulo('Tipo'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in MedioPago.tipos.entries)
                ChoiceChip(
                  showCheckmark: false,
                  avatar: Icon(e.value.$2, size: 18),
                  label: Text(e.value.$1),
                  selected: _tipo == e.key,
                  onSelected: (_) => setState(() => _m['tipo'] = e.key),
                ),
            ],
          ),
          _titulo('Color'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final e in PivotMedios.colores.entries)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _m['color'] = e.key),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: e.value,
                      shape: BoxShape.circle,
                      border: Border.all(color: _m['color'] == e.key ? p.texto : Colors.transparent, width: 3),
                    ),
                    child: _m['color'] == e.key ? const Icon(Symbols.check_rounded, color: PivotPaleta.sobreSeccion, size: 20) : null,
                  ),
                ),
            ],
          ),
          if (_tipo == 'billetera' || _tipo == 'enlace') ...[
            _titulo('Enlace para pagar'),
            TextField(
              controller: _enlace,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'https://…', helperText: 'Se abre al tocar "Pagar". Opcional para billeteras.'),
            ),
          ],
          if (_tipo != 'efectivo') ...[
            _titulo('Datos para pagar (se pueden copiar)'),
            // Cada dato en su tarjeta, con el tipo elegido de una lista (Victor, 2026-12-05).
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (de, a) => setState(() => _datos.insert(a, _datos.removeAt(de))),
              children: [
                for (final (i, (e, v)) in _datos.indexed)
                  Padding(
                    key: ObjectKey(e),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(child: _tipoDato(e)),
                                IconButton(tooltip: 'Quitar', onPressed: () => setState(() => _datos.removeAt(i)), icon: const Icon(Symbols.close_rounded)),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    child: Icon(Symbols.drag_indicator_rounded, color: p.textoSecundario),
                                  ),
                                ),
                              ],
                            ),
                            if (_otros.contains(e))
                              Padding(
                                padding: const EdgeInsets.only(right: 10, bottom: 8),
                                child: TextField(
                                  controller: e,
                                  textCapitalization: TextCapitalization.sentences,
                                  decoration: const InputDecoration(labelText: 'Nombre del dato', isDense: true),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: TextField(
                                controller: v,
                                decoration: const InputDecoration(labelText: 'Valor', isDense: true),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _datos.add((TextEditingController(text: _tiposDato.first), TextEditingController()))),
                icon: const Icon(Symbols.add_rounded),
                label: const Text('Agregar dato'),
              ),
            ),
          ],
          _titulo('Indicaciones (opcional)'),
          TextField(
            controller: _indicaciones,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Ej. Entrégalo a un Pivot antes de la clase'),
          ),
          if (_cuentas.isNotEmpty) ...[
            _titulo('¿A qué cuenta de Finanzas entra?'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  showCheckmark: false,
                  label: const Text('Elegir al aprobar'),
                  selected: _m['cuentaId'] == null,
                  onSelected: (_) => setState(() => _m['cuentaId'] = null),
                ),
                for (final c in _cuentas)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('${c['nombre']}'),
                    selected: _m['cuentaId'] == c['id'],
                    onSelected: (_) => setState(() => _m['cuentaId'] = c['id']),
                  ),
              ],
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).pop(_resultado),
        icon: const Icon(Symbols.check_rounded),
        label: const Text('Guardar'),
      ),
    );
  }
}

/// Copiar un dato de pago con aviso.
void copiarDato(BuildContext context, String etiqueta, String valor) {
  Clipboard.setData(ClipboardData(text: valor));
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$etiqueta copiado')));
}
