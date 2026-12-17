import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ajustes/componentes.dart' show HojaBase, abrirFormulario;
import '../../core/api.dart';
import '../../core/banner_ayuda.dart';
import '../../core/cargando.dart';
import '../../core/dialogo.dart';
import '../../core/fechas.dart';
import '../../core/monedas_mundo.dart';
import '../../core/tema.dart';
import 'social_piezas.dart';
import 'social_repo.dart';
import 'social_vista.dart' show AvisoPreguntasAmigo;
import 'social_widgets.dart';
import '../../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../../core/flotante.dart';
import '../../core/vidrio.dart';
import '../../core/espacio_barra.dart';

/// Pantalla de unx invitadx +1 que entra con su enlace (`?social=<token>`)
/// sin crear cuenta: datos del evento, su amigo secreto (ruleta y ficha),
/// sus pistas/wishlist y la comida. No ve la lista de asistentes.
class InvitadoSocialScreen extends StatefulWidget {
  const InvitadoSocialScreen({super.key, required this.token, this.alCargar});
  final String token;

  /// Avisa cuando ya hay algo que mostrar (para la animación de entrada).
  final VoidCallback? alCargar;

  @override
  State<InvitadoSocialScreen> createState() => _InvitadoSocialScreenState();
}

class _InvitadoSocialScreenState extends State<InvitadoSocialScreen> {
  late final SocialRepo _repo = SocialRepo.invitado(Api(), widget.token);
  EstadoSocial? _estado;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  bool _preguntado = false;

  Future<void> _cargar() async {
    try {
      final e = await _repo.cargar();
      if (!mounted) return;
      setState(() {
        _estado = e;
        _error = null;
      });
      if (!_preguntado && e.asiste && !e.respondioParticipa && !e.necesitaNombre) {
        _preguntado = true;
        unawaited(preguntarParticipacion(context, _repo, e, _cargar));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      widget.alCargar?.call();
    }
  }

  Widget _encabezado(EstadoSocial e) {
    final p = context.pivot;
    final ev = e.evento;
    final fecha = DateTime.tryParse('${ev['fecha'] ?? ''}');
    final hora = '${ev['inicia'] ?? ''}'.length >= 5 ? '${ev['inicia']}'.substring(0, 5) : '';
    final mapa = '${ev['mapa'] ?? ''}';
    final anfitrion = '${e.yo['anfitrion'] ?? ''}';
    final liga = '${ev['liga'] ?? ''}';
    return TarjetaSocial(
      titulo: '¡Hola, ${e.yo['nombre'] ?? ''}!',
      icono: Symbols.celebration_rounded,
      children: [
        Text(
          '${anfitrion.isEmpty ? 'Te invitaron' : '$anfitrion te invitó'} a ${e.titulo.isEmpty ? 'un evento' : '"${e.titulo}"'}${liga.isEmpty ? '' : ' de $liga'}.',
          style: TextStyle(color: p.texto),
        ),
        const SizedBox(height: 10),
        if (fecha != null)
          Row(
            children: [
              Icon(Symbols.event_rounded, size: 18, color: p.textoSecundario),
              const SizedBox(width: 8),
              Expanded(child: Text('${Fechas.encabezado(fecha)}${hora.isEmpty ? '' : ' · $hora'}')),
            ],
          ),
        if ('${ev['lugar'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Symbols.place_rounded, size: 18, color: p.textoSecundario),
              const SizedBox(width: 8),
              Expanded(child: Text('${ev['lugar']}')),
              if (mapa.startsWith('http'))
                TextButton(
                  onPressed: () => launchUrl(Uri.parse(mapa), mode: LaunchMode.externalApplication),
                  child: const Text('Cómo llegar'),
                ),
            ],
          ),
        ],
        if ('${ev['info'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 8), Text('${ev['info']}', style: TextStyle(color: p.textoSecundario))],
        if (!e.asiste) ...[const SizedBox(height: 8), Text('Quien te invitó todavía no confirmó su asistencia.', style: TextStyle(color: p.textoSecundario))],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = _estado;
    final Widget cuerpo;
    if (e == null && _error == null) {
      cuerpo = const Center(key: ValueKey('cargando'), child: PivotCargando());
    } else if (e == null) {
      cuerpo = Center(
        key: const ValueKey('error'),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.texto),
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _cargar, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    } else if (e.necesitaNombre) {
      // Primera vez con el enlace: escribe su nombre (Victor, 2026-11-20).
      cuerpo = _PedirNombre(
        key: const ValueKey('nombre'),
        estado: e,
        alGuardar: (n) async {
          await _repo.nombrarme(n);
          await _cargar();
        },
      );
    } else {
      // La liga guarda el código (USD); se muestra su símbolo.
      final codigo = '${e.evento['moneda'] ?? ''}';
      final simbolo = monedasMundo.where((m) => m.$1 == codigo).map((m) => m.$3).firstOrNull ?? (codigo.isEmpty ? '' : '$codigo ');
      cuerpo = RefreshIndicator(
        key: const ValueKey('listo'),
        onRefresh: _cargar,
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, aireArriba(context), 0, aireAbajo(context)),
          children: [
            // Preguntas del amigo secreto sin responder, arriba de todo
            // (Victor, 2026-12-16).
            AvisoPreguntasAmigo(repo: _repo, estado: e, alCambiar: _cargar),
            _encabezado(e),
            // Mini guía para quien llega por invitación (QA 2026-11-27).
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: BannerAyuda(
                clave: 'invitado_social',
                titulo: '¿Cómo funciona tu invitación?',
                texto: 'Aquí tienes todo lo de la fiesta en un solo lugar. No necesitas crear una cuenta.',
                // 12 px hasta lo que sigue (Victor, 2026-12-11).
                margenAbajo: 12,
                pasos: [
                  (Symbols.event_available_rounded, 'Arriba ves la fecha, el lugar y cómo llegar.'),
                  if (e.modulo('comida')) (Symbols.restaurant_rounded, 'En "Qué lleva cada quien" eliges qué vas a llevar.'),
                  if (e.modulo('amigoSecreto') || e.modulo('regaloRobado')) (Symbols.redeem_rounded, 'En los juegos de regalos ves tu parte y el presupuesto.'),
                  (Symbols.refresh_rounded, 'Desliza hacia abajo para ver los cambios más recientes.'),
                ],
              ),
            ),
            if (e.modulo('amigoSecreto')) AmigoSecretoTarjeta(repo: _repo, estado: e, alCambiar: _cargar, simbolo: simbolo),
            if (e.modulo('regaloRobado')) RegaloRobadoTarjeta(estado: e, simbolo: simbolo, repo: _repo, alCambiar: _cargar),
            _RestriccionesInvitado(repo: _repo, estado: e, alCambiar: _cargar),
            if (e.modulo('comida')) ComidaTarjeta(repo: _repo, estado: e, alCambiar: _cargar),
            if (e.playlist != null) PlaylistTarjeta(datos: e.playlist!, vista: _repo.vistaPlaylist),
            if (e.dress != null) DressTarjeta(texto: '${e.dress!['texto'] ?? ''}'),
            // "Qué traer" ya está dentro de "Qué lleva cada quien" (Victor, 2026-11-20).
            // Homenaje: lxs +1 solo aportan al regalo entre todxs (sin mensajes).
            if (e.homenaje != null) HomenajeTarjeta(repo: _repo, estado: e, alCambiar: _cargar, simbolo: simbolo),
          ],
        ),
      );
    }
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Tu invitación')),
      body: AnimatedSwitcher(duration: Movimiento.largo, child: cuerpo),
    );
  }
}

class _PedirNombre extends StatefulWidget {
  const _PedirNombre({super.key, required this.estado, required this.alGuardar});
  final EstadoSocial estado;
  final Future<void> Function(String) alGuardar;

  @override
  State<_PedirNombre> createState() => _PedirNombreState();
}

class _PedirNombreState extends State<_PedirNombre> {
  final _nombre = TextEditingController();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final n = _nombre.text.trim();
    if (n.isEmpty) return setState(() => _error = 'Escribe tu nombre.');
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.alGuardar(n);
    } catch (e) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = widget.estado;
    final anfitrion = '${e.yo['anfitrion'] ?? ''}';
    return ListView(
      padding: EdgeInsets.fromLTRB(24, aireArriba(context), 24, 24),
      children: [
        Icon(Symbols.celebration_rounded, size: 56, color: p.marcaTexto),
        const SizedBox(height: 16),
        Text(
          '${anfitrion.isEmpty ? 'Te invitaron' : '$anfitrion te invitó'} a ${e.titulo.isEmpty ? 'un evento' : '"${e.titulo}"'}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: p.texto),
        ),
        const SizedBox(height: 8),
        Text(
          'Escribe tu nombre para entrar. No hace falta crear una cuenta.',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textoSecundario),
        ),
        // Llegó después del sorteo del amigo secreto (Victor, 2026-12-06).
        if (e.modulo('amigoSecreto') && e.sorteado) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Text(
              e.modulo('regaloRobado')
                  ? 'El amigo secreto ya se sorteó, así que esta vez no participas en él. Sí puedes participar del regalo robado.'
                  : 'El amigo secreto ya se sorteó, así que esta vez no participas en él.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.sobreSuave),
            ),
          ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _nombre,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: 'Tu nombre', errorText: _error),
          onSubmitted: (_) => _guardar(),
        ),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Entrando…' : 'Entrar'),
        ),
      ],
    );
  }
}

/// Restricciones alimentarias de unx invitadx (Victor, 2026-12-17): se
/// guardan en su enlace y se suman, sin su nombre, a la lista de la comida.
class _RestriccionesInvitado extends StatelessWidget {
  const _RestriccionesInvitado({required this.repo, required this.estado, required this.alCambiar});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  Future<void> _editar(BuildContext context, String actual) async {
    final texto = await abrirFormulario<String>(context, pieFijo: true, builder: (_) => _FormularioRestricciones(actual: actual));
    if (texto == null || !context.mounted) return;
    try {
      await repo.guardarRestricciones(texto);
      alCambiar();
      if (context.mounted) avisarSocial(context, texto.trim().isEmpty ? 'Restricciones borradas.' : 'Restricciones guardadas.');
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  Future<void> _borrar(BuildContext context) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Borrar tus restricciones?'),
        content: const Text('Se quitarán de la lista que ve quien lleva la comida.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await repo.guardarRestricciones('');
      alCambiar();
      if (context.mounted) avisarSocial(context, 'Restricciones borradas.');
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final texto = estado.restricciones.trim();
    return TarjetaSocial(
      titulo: 'Restricciones alimentarias',
      icono: Symbols.no_food_rounded,
      accion: texto.isEmpty ? null : botonRedondoSocial(icono: Symbols.edit_rounded, alTocar: () => _editar(context, texto), tooltip: 'Editar'),
      children: [
        Text(texto.isEmpty ? 'Todavía no agregaste restricciones.' : texto, style: TextStyle(color: texto.isEmpty ? p.textoSecundario : p.texto)),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: texto.isEmpty
              ? TextButton.icon(onPressed: () => _editar(context, ''), icon: const Icon(Symbols.add_rounded), label: const Text('Agregar'))
              : TextButton.icon(onPressed: () => _borrar(context), icon: const Icon(Symbols.delete_outline_rounded), label: const Text('Borrar')),
        ),
      ],
    );
  }
}

class _FormularioRestricciones extends StatefulWidget {
  const _FormularioRestricciones({required this.actual});
  final String actual;

  @override
  State<_FormularioRestricciones> createState() => _FormularioRestriccionesState();
}

class _FormularioRestriccionesState extends State<_FormularioRestricciones> {
  late final _texto = TextEditingController(text: widget.actual);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HojaBase(
      titulo: 'Restricciones alimentarias',
      ayuda: 'Alergias o dietas, por ejemplo lactosa, gluten o vegetariana.',
      hayCambios: _texto.text.trim() != widget.actual.trim(),
      accion: ('Guardar', () => Navigator.of(context).pop(_texto.text.trim())),
      child: TextField(
        controller: _texto,
        autofocus: true,
        maxLength: 300,
        minLines: 2,
        maxLines: 4,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Restricciones', hintText: 'Lactosa, gluten, vegetariana'),
      ),
    );
  }
}
