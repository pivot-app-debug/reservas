import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show abrirFormulario;

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/tema.dart';
import '../core/vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';

/// Salud y seguros de la liga (Victor, 2026-11-14): pantalla propia en vez
/// de hoja inferior. Dos listas con nombre y teléfono de emergencias; el
/// teléfono aparece en la ficha de emergencia de quien elige esa opción.
class SaludLigaScreen extends StatefulWidget {
  const SaludLigaScreen({super.key, required this.config});
  final ConfigLiga config;

  @override
  State<SaludLigaScreen> createState() => _SaludLigaScreenState();
}

class _SaludLigaScreenState extends State<SaludLigaScreen> {
  static const _fija = 'Seguro Privado'; // abre la lista de seguros privados
  late final _atencion = [...widget.config.atencionMedica];
  late final _seguros = [...widget.config.segurosPrivados];
  late final _tels = {...widget.config.telefonosSalud};
  bool _guardando = false;

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final m = ScaffoldMessenger.of(context);
    try {
      await widget.config.guardarReglas({'atencionMedica': _atencion, 'segurosPrivados': _seguros, 'telefonosSalud': _tels});
      m.showSnackBar(const SnackBar(content: Text('Guardado')));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Agregar (`actual` null) o editar una opción: nombre y teléfono.
  Future<void> _editar(List<String> lista, {String? actual}) async {
    final nombre = TextEditingController(text: actual ?? '');
    final tel = TextEditingController(text: actual == null ? '' : (_tels[actual] ?? ''));
    final fija = actual == _fija;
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
                enabled: !fija,
                autofocus: actual == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: 'Nombre', helperText: fija ? 'Esta opción abre la lista de seguros privados.' : null),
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
                  if (actual != null && !fija) TextButton(onPressed: () => Navigator.of(h).pop('\u0000quitar'), child: const Text('Quitar')),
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
    setState(() {
      if (r == '\u0000quitar') {
        lista.remove(actual);
        _tels.remove(actual);
        return;
      }
      final n = fija ? _fija : r;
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

  /// Una lista de la pantalla. Sin opciones va la tarjeta de crear, como Cursos
  /// cuando no hay cursos (Victor, 2026-12-13): el Agregar del título aparece
  /// solo cuando ya hay algo, para no tenerlo dos veces.
  Widget _seccion(
    BuildContext context,
    String titulo,
    String ayuda,
    List<String> lista,
    IconData icono, {
    required String tituloVacio,
    required String textoVacio,
    required String botonVacio,
  }) {
    final p = context.pivot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 0, 4),
          child: Row(
            children: [
              Expanded(child: Text(titulo, style: PivotEstilos.tituloSeccion(p))),
              if (lista.isNotEmpty)
                TextButton.icon(onPressed: () => _editar(lista), icon: const Icon(Symbols.add_rounded, size: 18), label: const Text('Agregar')),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(ayuda, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
        ),
        if (lista.isEmpty)
          TarjetaCrear(icono: icono, seccion: 'salud', titulo: tituloVacio, texto: textoVacio, boton: botonVacio, alTocar: () => _editar(lista)),
        for (final x in lista)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.contador)),
                  child: Icon(icono, size: 20, color: p.marcaTexto),
                ),
                title: Text(x, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: _tels[x] == null
                    ? Text('Sin teléfono de emergencias', style: TextStyle(color: p.textoSecundario))
                    : Row(
                        children: [
                          Icon(Symbols.phone_rounded, size: 14, color: p.marcaTexto),
                          const SizedBox(width: 4),
                          Text(
                            _tels[x]!,
                            style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                          ),
                        ],
                      ),
                trailing: const Icon(Symbols.edit_rounded),
                onTap: () => _editar(lista, actual: x),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    // «Seguro Privado» siempre está en la lista, aunque la liga no haya
    // agregado ningún sistema real: no cuenta como salud configurada
    // (Victor, 2026-12-15).
    final sinSalud = _atencion.every((x) => x == _fija) && _seguros.isEmpty;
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
            ],
          ),
          if (sinSalud)
            TarjetaCrear(
              icono: Symbols.health_and_safety_rounded,
              seccion: 'salud',
              titulo: 'Todavía no hay sistemas de atención ni seguros',
              texto:
                  'Agrega los sistemas de atención y los seguros privados que puede usar tu liga, con sus teléfonos de emergencia. '
                  'Cada persona los elige en Mi perfil, en Salud y emergencia, y se muestran en su ficha de emergencia, que ven solo los Pivots.',
              boton: 'Agregar un sistema de atención',
              alTocar: () => _editar(_atencion),
            )
          else ...[
            _seccion(
              context,
              'SISTEMAS DE ATENCIÓN',
              'Salud pública o seguridad social del país. Se muestra en la ficha de emergencia con su teléfono de emergencias.',
              _atencion,
              Symbols.local_hospital_rounded,
              tituloVacio: 'Todavía no hay sistemas de atención',
              textoVacio: 'Agrega la salud pública o la seguridad social del país, con su teléfono de emergencias.',
              botonVacio: 'Agregar un sistema de atención',
            ),
            _seccion(
              context,
              'SEGUROS PRIVADOS',
              'Se muestran cuando alguien elige Seguro Privado en su ficha de emergencia.',
              _seguros,
              Symbols.shield_rounded,
              tituloVacio: 'Todavía no hay seguros privados',
              textoVacio: 'Agrega los seguros que se pueden elegir en la ficha de emergencia, con su teléfono de emergencias.',
              botonVacio: 'Agregar un seguro privado',
            ),
            const SizedBox(height: 8),
            Text('Quitar una opción no cambia lo que ya eligió cada persona.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
          ],
        ],
      ),
    );
  }
}
