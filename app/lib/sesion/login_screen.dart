import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../liga/crear_liga_screen.dart';
import '../core/api.dart';
import 'boton_google.dart';
import '../core/iconos_marca.dart';
import '../core/tema.dart';
import 'sesion.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/espacio_barra.dart';
import '../core/asistente.dart' show EstiloBoton;
import '../core/flotante.dart' show BotonAtrasFlotante;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _ocupado = false;
  bool _modoPin = false;
  String? _error;
  final _identificador = TextEditingController();
  final _pin = TextEditingController();

  // Correo (preparado, Victor 2026-11-13): solo aparece si el servidor lo activa.
  bool _correoActivo = false;
  String _modoCorreo = ''; // '' | 'correo' | 'codigo' | 'nueva'
  String? _registroToken;
  final _correo = TextEditingController();
  final _codigo = TextEditingController();
  final _nombre = TextEditingController();
  final _telefono = TextEditingController();

  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleWeb;
  bool _googleWebListo = false;

  @override
  void initState() {
    super.initState();
    widget.sesion.loginCorreoActivo().then((v) {
      if (mounted && v) setState(() => _correoActivo = true);
    });
    if (kIsWeb) _prepararGoogleWeb();
  }

  Future<void> _prepararGoogleWeb() async {
    try {
      final eventos = await widget.sesion.prepararGoogleWeb();
      _googleWeb = eventos.listen(
        (e) {
          if (e is! GoogleSignInAuthenticationEventSignIn) return;
          // El asistente de crear liga está esperando esta cuenta.
          final c = Sesion.capturaGoogle;
          if (c != null) return c(e.user);
          _ejecutar(() => widget.sesion.conCuentaGoogle(e.user));
        },
        onError: (Object _) {
          if (mounted) setState(() => _error = 'No se pudo iniciar sesión con Google.');
        },
      );
      if (mounted) setState(() => _googleWebListo = true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Google no está disponible. Entra con usuario y contraseña.');
    }
  }

  @override
  void dispose() {
    for (final c in [_identificador, _pin, _correo, _codigo, _nombre, _telefono]) {
      c.dispose();
    }
    _googleWeb?.cancel();
    super.dispose();
  }

  Future<void> _ejecutar(Future<void> Function() accion) async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await accion();
    } on LoginFallido catch (e) {
      if (mounted && e.mensaje.isNotEmpty) setState(() => _error = e.mensaje);
    } on ApiException catch (e) {
      // El servidor respondió con un error (por ejemplo "Código incorrecto o
      // vencido."): se muestra tal cual, no como falta de conexión.
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Dentro de «con usuario» o «con correo», atrás vuelve un paso (el botón
  /// redondo flotante y el gesto del sistema hacen lo mismo que el antiguo
  /// «Volver»).
  bool get _enSubpaso => _modoPin || _modoCorreo.isNotEmpty;

  void _volver() => setState(() {
    if (_modoCorreo.isNotEmpty) {
      _modoCorreo = _modoCorreo == 'correo' ? '' : 'correo';
    } else {
      _modoPin = false;
    }
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pivot;
    // Estilo nuevo (punto 27, 2026-12-11): el brillo de `FondoPivot` (lo pone
    // la ruta), atrás redondo flotante, campos y botones redondos de 56.
    return PopScope(
      canPop: !_enSubpaso,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho && !_ocupado) _volver();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 76, 20, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(PivotRadios.grande)),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(PivotRadios.grande),
                              child: Image.asset('assets/logo.png', width: 88, height: 88),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Inicia sesión o crea una cuenta',
                          textAlign: TextAlign.center,
                          style: t.headlineMedium?.copyWith(fontSize: 28, height: 1.15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 32),
                        AnimatedSwitcher(
                          duration: Movimiento.medio,
                          child: _modoCorreo.isNotEmpty ? _formCorreo() : (_modoPin ? _formPin(t) : _botonesInicio()),
                        ),
                        AnimatedSize(
                          duration: Movimiento.corto,
                          child: _error == null
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: p.marcaTexto),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Atrás redondo flotante, solo dentro de un subpaso.
              Positioned(
                left: 16,
                top: 8,
                child: AnimatedOpacity(
                  opacity: _enSubpaso ? 1 : 0,
                  duration: Movimiento.medio,
                  child: IgnorePointer(
                    ignoring: !_enSubpaso,
                    child: BotonAtrasFlotante(alTocar: _ocupado ? () {} : _volver),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Inicio (QA 2026-11-18): todos los botones del mismo ancho, en orden:
  /// Google, correo o usuario y, al final, crear la liga.
  Widget _botonesInicio() {
    return Column(
      key: const ValueKey('inicio'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kIsWeb)
          // Web: el botón oficial de Google (no se puede abrir desde uno
          // propio), con el mismo ancho que los demás.
          // El botón queda montado mientras se espera (QA-008): solo se tapa,
          // así no se vuelve a armar ni parpadea al cancelar.
          LayoutBuilder(
            builder: (context, c) => SizedBox(
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_googleWebListo)
                    AnimatedOpacity(
                      opacity: _ocupado ? 0 : 1,
                      duration: Movimiento.medio,
                      child: IgnorePointer(
                        ignoring: _ocupado,
                        child: Center(child: botonGoogleWeb(ancho: c.maxWidth)),
                      ),
                    ),
                  AnimatedOpacity(
                    opacity: _googleWebListo && !_ocupado ? 0 : 1,
                    duration: Movimiento.medio,
                    child: const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
                  ),
                ],
              ),
            ),
          )
        else
          FilledButton.icon(
            style: EstiloBoton.principal,
            onPressed: _ocupado ? null : () => _ejecutar(widget.sesion.conGoogle),
            icon: _ocupado ? null : Icon(IconosMarca.google, size: 18),
            label: _ocupado
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: context.pivot.sobreMarca))
                : const Text('Continuar con Google'),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          style: EstiloBoton.secundario(context.pivot),
          onPressed: _ocupado ? null : () => setState(() => _modoPin = true),
          child: const Text('Iniciar sesión con correo o nombre de usuario', textAlign: TextAlign.center),
        ),
        const SizedBox(height: 28),
        // Crear una liga (Victor, 2026-11-17).
        Text(
          '¿Tu liga todavía no está en Pivot?',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.pivot.textoSecundario),
        ),
        const SizedBox(height: 8),
        // Mismo tamaño y formato que «Iniciar sesión con correo…» (Victor, 2026-12-03).
        OutlinedButton.icon(
          style: EstiloBoton.secundario(context.pivot),
          onPressed: _ocupado ? null : () => Navigator.of(context).push(RutaPivot<void>(builder: (_) => CrearLigaScreen(sesion: widget.sesion))),
          icon: const Icon(Symbols.add_circle_outline_rounded),
          label: const Text('Crea tu liga'),
        ),
      ],
    );
  }

  /// Card del código enviado (Victor, 2026-12-16): fondo informativo, ícono y
  /// texto legible; el aviso de vencimiento va dentro de la misma card.
  Widget _avisoCodigo() {
    final p = context.pivot;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.mark_email_read_rounded, size: 20, color: p.sobreSuave),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Te enviamos un código a ${_correo.text.trim()}.',
                  style: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w600, color: p.sobreSuave),
                ),
                const SizedBox(height: 4),
                Text('Vence en 10 minutos y tienes 5 intentos.', style: TextStyle(fontSize: 13, height: 1.4, color: p.sobreSuave)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _formCorreo() {
    final boton = _ocupado
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: context.pivot.sobreMarca))
        : Text(switch (_modoCorreo) {
            'correo' => 'Enviarme un código',
            'codigo' => 'Entrar',
            _ => 'Crear cuenta',
          });
    return Column(
      key: ValueKey('correo-$_modoCorreo'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_modoCorreo == 'correo')
          TextField(
            controller: _correo,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Tu correo'),
            onSubmitted: (_) => _siguienteCorreo(),
          ),
        if (_modoCorreo == 'codigo') ...[
          _avisoCodigo(),
          const SizedBox(height: 12),
          TextField(
            controller: _codigo,
            autofocus: true,
            keyboardType: TextInputType.number,
            // El largo lo define Supabase (6 dígitos como mínimo).
            maxLength: 10,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 4, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(counterText: ''),
            onSubmitted: (_) => _siguienteCorreo(),
          ),
        ],
        if (_modoCorreo == 'nueva') ...[
          const Text('Ese correo no tiene cuenta. Créala en un paso:', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Tu nombre'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _telefono,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Tu teléfono', prefixText: '+593 '),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(style: EstiloBoton.principal, onPressed: _ocupado ? null : _siguienteCorreo, child: boton),
      ],
    );
  }

  void _siguienteCorreo() {
    final s = widget.sesion;
    switch (_modoCorreo) {
      case 'correo':
        if (!_correo.text.contains('@')) {
          setState(() => _error = 'Escribe tu correo.');
          return;
        }
        _ejecutar(() async {
          await s.enviarCodigoCorreo(_correo.text);
          if (mounted) setState(() => _modoCorreo = 'codigo');
        });
      case 'codigo':
        _ejecutar(() async {
          final t = await s.verificarCodigoCorreo(_correo.text, _codigo.text);
          if (t != null && mounted) {
            setState(() {
              _registroToken = t;
              _modoCorreo = 'nueva';
            });
          }
        });
      default:
        if (_nombre.text.trim().isEmpty || _telefono.text.trim().isEmpty) {
          setState(() => _error = 'Escribe tu nombre y tu teléfono.');
          return;
        }
        _ejecutar(
          () => s.crearCuentaCorreo(email: _correo.text, registroToken: _registroToken ?? '', nombre: _nombre.text, prefijo: '593', telefono: _telefono.text),
        );
    }
  }

  Widget _formPin(TextTheme t) {
    return Column(
      key: const ValueKey('pin'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _identificador,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Tu nombre de usuario o correo'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pin,
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Contraseña o PIN'),
          onSubmitted: (_) => _entrarConPin(),
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: EstiloBoton.principal,
          onPressed: _ocupado ? null : _entrarConPin,
          child: _ocupado
              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: context.pivot.sobreMarca))
              : const Text('Entrar'),
        ),
        // Código por correo (solo si el servidor lo activa): vive aquí para que
        // el inicio tenga dos botones parejos (QA 2026-11-18).
        if (_correoActivo) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            style: EstiloBoton.secundario(context.pivot),
            onPressed: _ocupado
                ? null
                : () => setState(() {
                    _modoPin = false;
                    _modoCorreo = 'correo';
                    _error = null;
                  }),
            child: const Text('Entrar o crear cuenta con un código por correo', textAlign: TextAlign.center),
          ),
        ],
      ],
    );
  }

  void _entrarConPin() {
    if (_identificador.text.trim().isEmpty || _pin.text.isEmpty) {
      setState(() => _error = 'Escribe tu usuario y tu contraseña o PIN.');
      return;
    }
    _ejecutar(() => widget.sesion.conPin(_identificador.text, _pin.text));
  }
}
