import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/geocodificacion.dart';
import '../core/movimiento.dart';
import '../core/paises.dart';
import '../core/selector_ubicacion.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'campos.dart';
import 'componentes.dart';
import '../core/vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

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

  /// Dirección como texto, igual que se muestra en el mapa (Victor, 2026-12-16).
  static String _direccionDe(Sesion s) => [
    [valorDe(s, 'callePrincipal'), valorDe(s, 'numeracion')].where((x) => x.isNotEmpty).join(' '),
    valorDe(s, 'calleSecundaria'),
    valorDe(s, 'sector'),
    valorDe(s, 'canton'),
  ].where((x) => x.isNotEmpty).join(', ');

  /// Clave para no repetir la búsqueda del pin: cambia si cambia la dirección.
  static String _claveDe(Sesion s) =>
      [valorDe(s, 'callePrincipal'), valorDe(s, 'numeracion'), valorDe(s, 'calleSecundaria'), valorDe(s, 'sector'), valorDe(s, 'canton')].join('|');

  /// Búsquedas del pin, de lo más preciso a lo más general: las mismas que
  /// usaba el mapa antes (Victor, 2026-12-16).
  static List<String> _intentosDe(Sesion s) {
    final d = _direccionDe(s);
    final principal = valorDe(s, 'callePrincipal'), secundaria = valorDe(s, 'calleSecundaria');
    final sector = valorDe(s, 'sector'), canton = valorDe(s, 'canton');
    String unir(List<String> l) => l.where((x) => x.isNotEmpty).join(', ');
    return <String>{
      d,
      unir([if (principal.isNotEmpty && secundaria.isNotEmpty) '$principal y $secundaria', sector, canton]),
      unir([principal, sector, canton]),
      unir([principal, canton]),
      unir([sector, canton]),
    }.where((x) => x.length >= 4).toList();
  }

  /// Precarga el pin de la dirección al abrir Mi perfil (Victor, 2026-12-16):
  /// la sección abre con el mapa en su lugar, sin esperar la búsqueda. Con el
  /// pin guardado o sin dirección no hay nada que pedir.
  static Future<void> precargar(Sesion s) async {
    final lat = double.tryParse(valorDe(s, 'direccionLat'));
    final lng = double.tryParse(valorDe(s, 'direccionLng'));
    if (lat != null && lng != null) return;
    final intentos = _intentosDe(s);
    if (intentos.isEmpty) return;
    await s.puntoDeDireccion(_claveDe(s), intentos);
  }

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

  String get _direccion => IdentidadScreen._direccionDe(s);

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
    final clave = IdentidadScreen._claveDe(s);
    // Al abrir Mi perfil ya se buscó (Victor, 2026-12-16): se muestra sin
    // esperar, aunque no se haya encontrado ningún punto.
    if (s.tienePuntoDireccion(clave)) {
      if (mounted) {
        setState(() {
          _punto = s.puntoDireccionListo(clave);
          _buscandoPunto = false;
        });
      }
      return;
    }
    final p = await s.puntoDeDireccion(clave, IdentidadScreen._intentosDe(s));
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
      Avisos(context).mostrar('No reconocimos la calle en ese punto. Escríbela abajo.', error: true);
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
            // están completas (Victor, 2026-12-16).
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
            GrupoAjustes(
              filas: [
                FilaAjuste(
                  icono: Symbols.person_outline_rounded,
                  titulo: 'Nombre legal',
                  valor: valorDe(s, 'nombreLegal'),
                  alTocar: () => IdentidadScreen.editarDato(context, s, 'nombreLegal'),
                ),
                FilaAjuste(
                  icono: Symbols.badge_rounded,
                  titulo: 'Tipo de documento',
                  valor: valorDe(s, 'tipoDocumento'),
                  alTocar: () => IdentidadScreen.editarDato(context, s, 'tipoDocumento'),
                ),
                FilaAjuste(
                  icono: Symbols.numbers_rounded,
                  titulo: 'Número de documento',
                  valor: valorDe(s, 'numeroDocumento'),
                  alTocar: () => IdentidadScreen.editarDato(context, s, 'numeroDocumento'),
                ),
                FilaAjuste(
                  icono: Symbols.public_rounded,
                  titulo: 'País de emisión',
                  valor: pais == null ? valorDe(s, 'paisExpedicion') : pais.nombre,
                  alTocar: () => IdentidadScreen.editarDato(context, s, 'paisExpedicion'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                'Dirección',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.pivot.texto),
              ),
            ),
            // Mapa y campos en una sola tarjeta: es todo la misma dirección.
            // Al escribir la dirección a mano, el pin se vuelve a ubicar solo.
            GrupoAjustes(
              cabecera: _VistaMapa(punto: _punto, cargando: _buscandoPunto, alTocar: _abrirMapa),
              filas: [
                for (final (campo, icono, titulo) in const [
                  ('callePrincipal', Symbols.signpost_rounded, 'Calle principal'),
                  ('numeracion', Symbols.pin_rounded, 'Numeración'),
                  ('calleSecundaria', Symbols.alt_route_rounded, 'Calle secundaria'),
                  ('sector', Symbols.holiday_village_rounded, 'Sector o barrio'),
                  ('canton', Symbols.location_city_rounded, 'Ciudad'),
                ])
                  FilaAjuste(icono: icono, titulo: titulo, valor: valorDe(s, campo), alTocar: () => IdentidadScreen.editarDato(context, s, campo)),
              ],
            ),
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

/// Vista previa del mapa (sin gestos); tocarla abre el mapa completo.
class _VistaMapa extends StatelessWidget {
  const _VistaMapa({required this.punto, required this.cargando, required this.alTocar});
  final LatLng? punto;
  final bool cargando;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ClipRect(
      child: SizedBox(
        height: 170,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AbsorbPointer(
              child: FlutterMap(
                key: ValueKey(punto),
                options: MapOptions(initialCenter: punto ?? SelectorUbicacion.quito, initialZoom: punto == null ? 11 : 16),
                children: [
                  TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.pivotapp.coach'),
                  if (punto != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: punto!,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: Icon(Symbols.location_on_rounded, size: 40, color: p.marca),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(onTap: alTocar),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Symbols.edit_location_alt_rounded, size: 18, color: p.marcaTexto),
                      const SizedBox(width: 6),
                      Text(
                        punto == null ? 'Ubicar en el mapa' : 'Mover el pin',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (cargando) const Positioned(left: 10, top: 10, child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
          ],
        ),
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
