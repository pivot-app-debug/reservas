import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/geocodificacion.dart';
import '../core/movimiento.dart';
import '../core/paises.dart';
import '../core/selector_ubicacion.dart';
import '../core/tema.dart';
import '../eventos/widgets_comunes.dart' show TextoDeslizante;
import '../sesion/sesion.dart';
import 'campos.dart';
import 'componentes.dart';
import '../core/vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';

/// Identidad y dirección (Victor, 2026-11-07): tu documento como una
/// credencial y tu dirección con mapa (OpenStreetMap). Ubicar el pin llena
/// calle, número, sector y cantón, que después se pueden corregir a mano,
/// como en la web.
class IdentidadScreen extends StatefulWidget {
  const IdentidadScreen({super.key, required this.sesion});
  final Sesion sesion;

  /// Identidad y dirección completas (Victor, 2026-12-16): hasta entonces no
  /// se muestra la credencial decorativa. Son los mismos datos que pide el
  /// recordatorio de perfil.
  static bool completa(Sesion s) =>
      const ['nombreLegal', 'tipoDocumento', 'numeroDocumento', 'callePrincipal', 'sector', 'canton'].every((campo) => valorDe(s, campo).isNotEmpty);

  /// Edita un dato de identidad o dirección, uno por uno. Público para que el
  /// buscador de Mi perfil abra directo la edición de ese dato (Victor,
  /// 2026-12-11).
  static Future<void> editarDato(BuildContext context, Sesion s, String campo) async {
    switch (campo) {
      case 'nombreLegal':
        await editarCampo(context, s, 'nombreLegal', 'Nombre legal', ayuda: 'Como aparece en tu documento.', maxLength: 100);
      case 'tipoDocumento':
        await elegirCampo(context, s, 'tipoDocumento', 'Tipo de documento', const ['Cédula', 'DNI', 'Pasaporte'], otro: true);
      case 'numeroDocumento':
        await editarCampo(context, s, 'numeroDocumento', 'Número de documento', maxLength: 30);
      case 'paisExpedicion':
        final x = await elegirPais(context, paisEquipo: s.paisEquipo, actual: Paises.desdeValor(valorDe(s, 'paisExpedicion')), titulo: 'País de emisión');
        if (x != null && context.mounted) await guardarCampos(context, s, {'paisExpedicion': x.nombre});
      default:
        final (titulo, max) = switch (campo) {
          'callePrincipal' => ('Calle principal', 80),
          'numeracion' => ('Numeración', 20),
          'calleSecundaria' => ('Calle secundaria', 80),
          'sector' => ('Sector o barrio', 80),
          _ => ('Ciudad', 80),
        };
        await editarCampo(context, s, campo, titulo, maxLength: max);
    }
  }

  @override
  State<IdentidadScreen> createState() => _IdentidadScreenState();
}

class _IdentidadScreenState extends State<IdentidadScreen> {
  LatLng? _punto;
  bool _buscandoPunto = true;
  bool _pinManual = false;
  String _ultimaDireccion = '';

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    unawaited(s.cargarPaisEquipo());
    _ubicar();
  }

  /// Solo las calles mueven el pin: cambiar el sector o la ciudad a mano no
  /// lo sobrescribe (Victor, 2026-11-13).
  String get _calles => [valorDe(s, 'callePrincipal'), valorDe(s, 'numeracion'), valorDe(s, 'calleSecundaria')].join('|');

  String get _direccion => [
    [valorDe(s, 'callePrincipal'), valorDe(s, 'numeracion')].where((x) => x.isNotEmpty).join(' '),
    valorDe(s, 'calleSecundaria'),
    valorDe(s, 'sector'),
    valorDe(s, 'canton'),
  ].where((x) => x.isNotEmpty).join(', ');

  /// Centra la vista previa en la dirección guardada (si se encuentra).
  /// Prueba de lo más preciso a lo más general (bug, Victor 2026-11-12: con
  /// la dirección completa a veces no aparecía el pin): calle principal y
  /// secundaria con el sector, luego la calle con el sector, luego el sector.
  Future<void> _ubicar() async {
    final d = _direccion;
    final primeraVez = _ultimaDireccion.isEmpty && _punto == null;
    _ultimaDireccion = _calles;
    // El pin guardado manda (migración 20261113080000): se muestra tal cual.
    final lat = double.tryParse(valorDe(s, 'direccionLat')), lng = double.tryParse(valorDe(s, 'direccionLng'));
    if (primeraVez && lat != null && lng != null) {
      if (mounted) {
        setState(() {
          _punto = LatLng(lat, lng);
          _buscandoPunto = false;
        });
      }
      return;
    }
    // Si cambiaron la dirección a mano, el pin guardado ya no corresponde.
    if (!primeraVez && lat != null) unawaited(s.guardarDatos({'direccionLat': '', 'direccionLng': ''}).then((_) {}, onError: (_) {}));
    if (d.isEmpty) {
      if (mounted) setState(() => _buscandoPunto = false);
      return;
    }
    final principal = valorDe(s, 'callePrincipal'), secundaria = valorDe(s, 'calleSecundaria');
    final sector = valorDe(s, 'sector'), canton = valorDe(s, 'canton');
    String unir(List<String> l) => l.where((x) => x.isNotEmpty).join(', ');
    final intentos = <String>{
      d,
      unir([if (principal.isNotEmpty && secundaria.isNotEmpty) '$principal y $secundaria', sector, canton]),
      unir([principal, sector, canton]),
      unir([principal, canton]),
      unir([sector, canton]),
    }.where((x) => x.length >= 4);
    LatLng? p;
    for (final q in intentos) {
      p = await Geocodificacion.buscar(q, pais: s.paisEquipo);
      if (p != null || !mounted) break;
    }
    if (mounted) {
      setState(() {
        _punto = p;
        _buscandoPunto = false;
      });
    }
  }

  Future<void> _abrirMapa() async {
    final elegido = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => _MapaDireccion(inicial: _punto, pais: s.paisEquipo, consulta: _direccion),
      ),
    );
    if (elegido == null || !mounted) return;
    setState(() => _punto = elegido);
    final campos = await Geocodificacion.inversa(elegido);
    if (!mounted) return;
    if (campos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No reconocimos la calle en ese punto. Escríbela abajo.')));
      return;
    }
    // El pin que pusiste manda: al guardar la calle no se vuelve a buscar
    // (antes el mapa se reiniciaba a otro punto o a Quito).
    _pinManual = true;
    await guardarCampos(context, s, {...campos, 'direccionLat': '${elegido.latitude}', 'direccionLng': '${elegido.longitude}'});
    if (mounted) {
      setState(() {
        _ultimaDireccion = _calles;
        _pinManual = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        // Si cambiaron la dirección a mano, se vuelve a ubicar la vista previa.
        if (_calles != _ultimaDireccion && !_buscandoPunto && !_pinManual) {
          _buscandoPunto = true;
          scheduleMicrotask(_ubicar);
        }
        final pais = Paises.desdeValor(valorDe(s, 'paisExpedicion'));
        return SubAjustes(
          titulo: 'Identidad y dirección',
          hijos: [
            const AvisoPrivado(),
            // La credencial decorativa solo se ve cuando identidad y dirección
            // están completas (Victor, 2026-12-16). La ficha de abajo se
            // muestra siempre y se edita dato por dato, como en Salud y
            // emergencia, así que ya no hay filas de formulario más abajo.
            AnimatedSwitcher(
              duration: Movimiento.medio,
              transitionBuilder: Movimiento.fundido,
              child: IdentidadScreen.completa(s)
                  ? Padding(
                      key: const ValueKey('credencial'),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _Credencial(sesion: s, pais: pais),
                    )
                  : const SizedBox(key: ValueKey('sin-credencial'), width: double.infinity),
            ),
            _FichaDocumento(sesion: s, pais: pais, punto: _punto, alEditar: (campo) => IdentidadScreen.editarDato(context, s, campo), alAbrirMapa: _abrirMapa),
          ],
        );
      },
    );
  }
}

/// Documento con aspecto de credencial.
class _Credencial extends StatelessWidget {
  const _Credencial({required this.sesion, required this.pais});
  final Sesion sesion;
  final Pais? pais;

  @override
  Widget build(BuildContext context) {
    const sobre = PivotPaleta.sobreSeccion;
    final tipo = valorDe(sesion, 'tipoDocumento');
    final numero = valorDe(sesion, 'numeroDocumento');
    final nombre = valorDe(sesion, 'nombreLegal');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: PivotPaleta.degradadoIdentidad, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                (tipo.isEmpty ? 'Documento' : tipo).toUpperCase(),
                style: TextStyle(color: sobre.withValues(alpha: 0.9), fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
              ),
              const Spacer(),
              if (pais != null) BanderaPais(pais: pais!, alto: 22, radio: 4),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            numero.isEmpty ? '— — — — — —' : numero,
            style: const TextStyle(color: sobre, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 1.5),
          ),
          const SizedBox(height: 6),
          Text(
            nombre.isEmpty ? 'Tu nombre legal' : nombre,
            style: TextStyle(
              color: sobre.withValues(alpha: nombre.isEmpty ? 0.7 : 1),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ficha de identidad y dirección en la tarjeta roja (Victor, 2026-12-16):
/// como la ficha de Salud y emergencia, cada dato se toca para editarlo o
/// completarlo ahí mismo. Es la única forma de cargar estos datos: no hay
/// filas de formulario debajo.
class _FichaDocumento extends StatelessWidget {
  const _FichaDocumento({required this.sesion, required this.pais, required this.punto, required this.alEditar, required this.alAbrirMapa});
  final Sesion sesion;
  final Pais? pais;
  final LatLng? punto;
  final void Function(String campo) alEditar;
  final VoidCallback alAbrirMapa;

  @override
  Widget build(BuildContext context) {
    final s = sesion;
    const sobre = PivotPaleta.sobreSeccion;
    String corto(String v) => v.isEmpty ? 'Sin completar' : v;
    final datos = [
      ('nombreLegal', Symbols.person_outline_rounded, 'Nombre legal', corto(valorDe(s, 'nombreLegal'))),
      ('tipoDocumento', Symbols.badge_rounded, 'Tipo de documento', corto(valorDe(s, 'tipoDocumento'))),
      ('numeroDocumento', Symbols.numbers_rounded, 'Número de documento', corto(valorDe(s, 'numeroDocumento'))),
      ('paisExpedicion', Symbols.public_rounded, 'País de emisión', corto(pais?.nombre ?? valorDe(s, 'paisExpedicion'))),
      ('callePrincipal', Symbols.signpost_rounded, 'Calle principal', corto(valorDe(s, 'callePrincipal'))),
      ('numeracion', Symbols.pin_rounded, 'Numeración', corto(valorDe(s, 'numeracion'))),
      ('calleSecundaria', Symbols.alt_route_rounded, 'Calle secundaria', corto(valorDe(s, 'calleSecundaria'))),
      ('sector', Symbols.holiday_village_rounded, 'Sector o barrio', corto(valorDe(s, 'sector'))),
      ('canton', Symbols.location_city_rounded, 'Ciudad', corto(valorDe(s, 'canton'))),
      ('mapa', Symbols.edit_location_alt_rounded, 'Ubicación en el mapa', punto == null ? 'Ubicar en el mapa' : 'Mover el pin'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: PivotPaleta.degradadoIdentidad, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.badge_rounded, color: sobre, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tu documento',
                  style: TextStyle(color: sobre, fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Lo que los Pivots ven para un seguro, un viaje o una emergencia.', style: TextStyle(color: sobre.withValues(alpha: 0.85), fontSize: 12.5)),
          const SizedBox(height: 14),
          for (var i = 0; i < datos.length; i += 2)
            Padding(
              padding: EdgeInsets.only(bottom: i + 2 < datos.length ? 10 : 0),
              // Sin IntrinsicHeight: el texto deslizante usa LayoutBuilder;
              // las tarjetas ya miden lo mismo (una línea cada una).
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (j, d) in datos.skip(i).take(2).indexed) ...[
                    if (j > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Material(
                        color: sobre.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
                          onTap: () {
                            if (d.$1 == 'mapa') {
                              alAbrirMapa();
                            } else {
                              alEditar(d.$1);
                            }
                          },
                          // Alto fijo: todas las celdas iguales, con o sin texto deslizante.
                          child: Container(
                            height: 76,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(d.$2, color: sobre, size: 16),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        d.$3,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: sobre.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                TextoDeslizante(
                                  texto: d.$4,
                                  alineacion: TextAlign.left,
                                  estilo: TextStyle(color: sobre, fontSize: 14.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Mapa completo con buscador y pin al centro; devuelve el punto elegido.
class _MapaDireccion extends StatefulWidget {
  const _MapaDireccion({required this.inicial, required this.pais, required this.consulta});
  final LatLng? inicial;
  final String pais;
  final String consulta;

  @override
  State<_MapaDireccion> createState() => _MapaDireccionState();
}

class _MapaDireccionState extends State<_MapaDireccion> {
  late LatLng _centro = widget.inicial ?? SelectorUbicacion.quito;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Tu dirección', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Padding(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        child: SelectorUbicacion(
          inicial: widget.inicial,
          pais: widget.pais,
          ayuda: 'Mueve el mapa para dejar el pin en tu casa.',
          alCambiar: (p) => _centro = p,
        ),
      ),
      bottomNavigationBar: BarraAbajo(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => Navigator.of(context).pop(_centro),
          child: const Text('Usar esta ubicación'),
        ),
      ),
    );
  }
}
