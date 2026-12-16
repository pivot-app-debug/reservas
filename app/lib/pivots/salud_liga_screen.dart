import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show abrirFormulario;

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/encabezado_seccion.dart' show BotonCrear;
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Salud y seguros de la liga (Victor, 2026-11-14): pantalla propia en vez
/// de hoja inferior. Dos tarjetas con nombre y teléfono de emergencias; el
/// teléfono aparece en la ficha de emergencia de quien elige esa opción.
class SaludLigaScreen extends StatefulWidget {
  const SaludLigaScreen({super.key, required this.config});
  final ConfigLiga config;

  @override
  State<SaludLigaScreen> createState() => _SaludLigaScreenState();
}

class _SaludLigaScreenState extends State<SaludLigaScreen> {
  late final _atencion = [...widget.config.atencionMedica];
  late final _seguros = [...widget.config.segurosPrivados];
  late final _tels = {...widget.config.telefonosSalud};
  bool _guardando = false;

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final m = Avisos(context);
    try {
      await widget.config.guardarReglas({'atencionMedica': _atencion, 'segurosPrivados': _seguros, 'telefonosSalud': _tels});
      m.mostrar('Guardado');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Agregar (`actual` null) o editar una opción: nombre y teléfono.
  Future<void> _editar(List<String> lista, {String? actual}) async {
    final nombre = TextEditingController(text: actual ?? '');
    final tel = TextEditingController(text: actual == null ? '' : (_tels[actual] ?? ''));
    final r = await abrirFormulario<String>(
      context,
      builder: (h) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(h).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(actual == null ? 'Nueva opción' : 'Editar opción', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              TextField(
                controller: nombre,
                autofocus: actual == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tel,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Teléfono de emergencias (opcional)', hintText: 'Ej.: 911'),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (actual != null) TextButton(onPressed: () => Navigator.of(h).pop('\u0000quitar'), child: const Text('Quitar')),
                  const Spacer(),
                  FilledButton(onPressed: () => Navigator.of(h).pop(nombre.text.trim()), child: const Text('Listo')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (r == null || !mounted) return;
    if (r == ConfigLiga.marcaSeguroPrivado) {
      Avisos(context).mostrar('El seguro privado se agrega en Seguros privados.');
      return;
    }
    setState(() {
      if (r == '\u0000quitar') {
        lista.remove(actual);
        _tels.remove(actual);
        return;
      }
      final n = r;
      if (n.isEmpty) return;
      if (actual == null) {
        if (lista.contains(n)) return;
        lista.add(n);
      } else if (n != actual) {
        if (lista.contains(n)) return;
        lista[lista.indexOf(actual)] = n;
        _tels.remove(actual);
      }
      final t = tel.text.trim();
      t.isEmpty ? _tels.remove(n) : _tels[n] = t;
    });
    await _guardar();
  }

  /// Quita una opción de la liga (Victor, 2026-12-16): lo que ya eligió cada
  /// persona no cambia.
  Future<void> _quitar(List<String> lista, String actual) async {
    setState(() {
      lista.remove(actual);
      _tels.remove(actual);
    });
    await _guardar();
  }

  /// Una fila de la tarjeta: nombre, teléfono y las acciones de editar y
  /// quitar (Victor, 2026-12-16).
  Widget _fila(BuildContext context, List<String> lista, String nombre, IconData icono) {
    final p = context.pivot;
    final tel = _tels[nombre];
    return Row(
      children: [
        Icon(icono, size: 20, color: p.marcaTexto),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nombre,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
              ),
              const SizedBox(height: 2),
              if (tel == null)
                Text('Sin teléfono de emergencias', style: TextStyle(fontSize: 13, color: p.textoSecundario))
              else
                Row(
                  children: [
                    Icon(Symbols.phone_rounded, size: 14, color: p.marcaTexto),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        tel,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.marcaTexto),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Editar',
          icon: const Icon(Symbols.edit_rounded, size: 20),
          onPressed: () => _editar(lista, actual: nombre),
        ),
        IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.delete_outline_rounded, size: 20), onPressed: () => _quitar(lista, nombre)),
      ],
    );
  }

  /// Tarjeta de una lista (Victor, 2026-12-16): título y una línea de
  /// explicación dentro de la tarjeta, las filas y «Agregar» al pie. Sin
  /// opciones dice «Todavía no hay» con el mismo botón.
  Widget _tarjeta(
    BuildContext context, {
    required String titulo,
    required String texto,
    required String vacio,
    required List<String> lista,
    required IconData icono,
  }) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
                ),
                const SizedBox(height: 4),
                Text(texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: Movimiento.corto,
              switchInCurve: Movimiento.curva,
              switchOutCurve: Movimiento.curvaSalida,
              transitionBuilder: Movimiento.fundido,
              child: lista.isEmpty
                  ? Padding(
                      key: ValueKey('$titulo-vacio'),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(vacio, style: TextStyle(fontSize: 14, color: p.textoSecundario)),
                    )
                  : Column(key: ValueKey('$titulo-${lista.length}'), children: [for (final x in lista) _fila(context, lista, x, icono)]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: BotonCrear(texto: 'Agregar', alTocar: () => _editar(lista)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Salud y seguros', style: TextStyle(fontWeight: FontWeight.w700)),
        ocupado: _guardando,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          // Explicación de la sección (Victor, 2026-12-16): qué son, cómo se
          // usan en la ficha de emergencia y quién ve los datos.
          const BannerAyuda(
            clave: 'ayuda.salud_liga',
            titulo: '¿Para qué sirven la salud y los seguros?',
            texto:
                'Aquí defines los sistemas de atención (salud pública o seguridad social) y los seguros privados que puede usar tu liga, con sus teléfonos de emergencia. '
                'Son las opciones que cada persona elige en Mi perfil, en Salud y emergencia, y lo que los Pivots ven en la ficha de emergencia.',
            pasos: [
              (
                Symbols.local_hospital_rounded,
                'Sistemas de atención: dónde se atiende cada persona. Si le agregas su teléfono, en la ficha de emergencia aparece para llamar directo.',
              ),
              (
                Symbols.shield_rounded,
                'Seguros privados: las aseguradoras que ofrece la liga. Se muestran cuando la persona elige Seguro Privado en su ficha.',
              ),
              (
                Symbols.emergency_rounded,
                'La ficha de emergencia la abren solo los Pivots, desde la ficha de una persona o con el botón Emergencia en la asistencia de un evento. Arriba tiene el botón para llamar al número de emergencias del país de la liga, aunque falten datos o no cargue la ficha, y después muestra alergias, medicamentos, contactos, atención, seguro e identidad.',
              ),
              (
                Symbols.lock_rounded,
                'Cada persona ve y completa sus propios datos en Mi perfil, en Salud y emergencia. La ficha se pide al servidor cada vez: no se guarda en el teléfono, no se abre en la web y bloquea las capturas.',
              ),
              (Symbols.flag_rounded, 'Las opciones son las de tu liga: parten de una lista de ejemplo y cambiar el país no las cambia solo. Las editas aquí.'),
              (Symbols.person_rounded, 'Quitar una opción no cambia lo que ya eligió cada persona.'),
            ],
          ),
          _tarjeta(
            context,
            titulo: 'Salud pública',
            texto: 'Los sistemas a los que puede ir tu gente: obra social, seguridad social o ministerio.',
            vacio: 'Todavía no hay',
            lista: _atencion,
            icono: Symbols.local_hospital_rounded,
          ),
          _tarjeta(
            context,
            titulo: 'Seguros privados',
            texto: 'Las aseguradoras que se pueden elegir en la ficha de emergencia.',
            vacio: 'Todavía no hay',
            lista: _seguros,
            icono: Symbols.shield_rounded,
          ),
        ],
      ),
    );
  }
}
