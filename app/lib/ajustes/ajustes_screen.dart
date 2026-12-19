import '../core/plan_pro.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../equipo/inventario_asistentes.dart' show ModoPrestamo, PrestamoAsistente;
import '../equipo/inventario_modelos.dart' show InventarioRepo;
import '../equipo/inventario_screen.dart' show LoQueTienesDeLaLiga, MiEquipamientoScreen;

import 'package:image_picker/image_picker.dart';

import '../coach/coach_screen.dart';
import '../core/actualizacion.dart';
import '../core/campo_busqueda.dart';
import '../core/config_liga.dart';
import '../core/datos_pendientes.dart';
import '../core/fechas.dart';
import '../core/tema.dart';
import '../core/navegacion.dart';
import '../equipo/equipo_repo.dart';
import '../equipo/persona_screen.dart';
import '../eventos/anticipada_screen.dart';
import '../eventos/eventos_repo.dart';
import '../sesion/sesion.dart';
import 'comentarios.dart';
import 'componentes.dart';
import 'campos.dart';
import '../core/deporte.dart';
import 'excepciones_panel.dart';
import 'datos_screens.dart';
import 'cuenta.dart';
import 'identidad_screen.dart';
import 'privacidad_screen.dart';
import 'salud_screen.dart';
import 'notificaciones_screen.dart';
import 'pagos_screen.dart';
import '../finanzas/transparencia_screen.dart';
import 'recorte_foto.dart';
import '../push/avisos_obligatorios.dart';
import '../reservas/reservas_repo.dart' show ReservasRepo, TipoReserva;
import '../pivots/buscador_liga.dart' show BuscadorLigaScreen, EntradaAjuste, entradasPerfil;
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';
import '../core/vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/toast.dart';

/// Pestaña Ajustes (rediseño de Victor, 2026-11-07/08): como en la web, solo
/// ajustes de la app, de seguridad y de emergencia; lo que ve el resto del
/// equipo se edita en tu ficha de Equipo. Sin títulos de grupo: los bloques
/// bastan. Íconos con degradados de la marca y un punto rojo en lo que falta.
/// "Mis pagos y reservas" solo aparece si hay algo que mostrar.
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key, required this.sesion, required this.eventos});
  final Sesion sesion;
  final EventosRepo eventos;

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  Sesion get sesion => widget.sesion;
  EventosRepo get eventos => widget.eventos;
  final _scroll = ScrollController();
  // Solo para mostrar el buscador de la barra; al tocarlo se abre la búsqueda
  // (Victor, 2026-12-15).
  final _busqueda = TextEditingController();

  /// Inventario ya cargado para esta sesión: de aquí salen la regla de
  /// préstamo y las listas de equipamiento con las que se decide la fila de
  /// Equipamiento (Victor, 2026-12-17).
  InventarioRepo? _inventario;

  /// Equipamiento se pide al abrir Mi perfil y la fila sale desde el primer
  /// cuadro, sin esperar la respuesta (Victor, 2026-12-16): antes la fila se
  /// armaba con la regla de préstamo que solo se recordaba en memoria, así que
  /// al abrir la app de nuevo esperaba un pedido (y si fallaba, no salía).
  /// Al llegar la respuesta se decide si la fila es «Equipamiento», la de
  /// emergencia o si no se muestra (Victor, 2026-12-17).
  void _cargarEquipamiento() {
    LoQueTienesDeLaLiga.cargar(sesion).then((repo) {
      if (!mounted) return;
      setState(() => _inventario = repo);
    });
  }

  void _subir() {
    if (Navegacion.arriba.value.$1 == 'Mi perfil' && _scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Movimiento.curva);
    }
  }

  @override
  void dispose() {
    Navegacion.arriba.removeListener(_subir);
    _scroll.dispose();
    _busqueda.dispose();
    super.dispose();
  }

  /// Lupa de Mi perfil (Victor, 2026-11-22): encuentra un ajuste, aunque esté
  /// dentro de una subsección, y lo abre. Si el resultado es un dato, abre
  /// directo su edición (Victor, 2026-12-11).
  Future<void> _buscar() async {
    final e = await Navigator.of(context).push<EntradaAjuste>(
      MaterialPageRoute(
        builder: (_) => BuscadorLigaScreen(
          // Sin "Excepción de cuota" si no paga cuota mensual (Victor, 2026-12-10).
          entradas: [
            for (final e in entradasPerfil)
              if (e.dentro != 'excepcion' || _muestraExcepcion) e,
          ],
          donde: 'perfil',
        ),
      ),
    );
    if (e == null || !mounted) return;
    if (e.campo != null) {
      await _editarDato(e.campo!);
      return;
    }
    final Widget? pantalla = switch (e.dentro) {
      'pagos' => PagosScreen(repo: eventos),
      'transparencia' => TransparenciaScreen(sesion: sesion),
      'excepcion' => ExcepcionesPanelScreen(sesion: sesion),
      'salud' => SaludEmergenciaScreen(sesion: sesion),
      'identidad' => IdentidadScreen(sesion: sesion),
      'privacidad' => PrivacidadScreen(sesion: sesion),
      'notificaciones' => NotificacionesScreen(sesion: sesion),
      'cuenta' => CuentaScreen(sesion: sesion),
      _ => null,
    };
    if (pantalla != null) {
      SubAjustes.abrir(context, pantalla);
    } else if (e.id == 'comentarios') {
      enviarComentarios(context);
    } else if (_scroll.hasClients) {
      // Lo de tu perfil está arriba; el equipo técnico, abajo.
      _scroll.animateTo(e.id == 'coach' ? _scroll.position.maxScrollExtent : 0, duration: const Duration(milliseconds: 400), curve: Movimiento.curva);
    }
  }

  /// Abre la edición del dato elegido en el buscador (Victor, 2026-12-11).
  Future<void> _editarDato(String campo) async {
    final s = sesion;
    switch (campo) {
      case 'foto':
        await cambiarFoto(context, s);
      case 'nombreDerby':
        await editarCampo(context, s, 'nombreDerby', Deporte.apodo, maxLength: 40);
      case 'numeroDerby':
        await editarCampo(context, s, 'numeroDerby', Deporte.numero, maxLength: 4, teclado: TextInputType.number);
      case 'pronombres':
        await elegirCampo(context, s, 'pronombres', 'Pronombres', const ['Ella', 'Él', 'Elle'], multi: true, ayuda: 'Elige todos los que apliquen.');
      case 'telefono':
        await editarTelefono(context, s, 'prefijo', 'telefono', 'Teléfono');
      case 'roles':
        await editarRolesPerfil(context, s);
      case 'fechaIngreso':
        await elegirFechaCampo(context, s, 'fechaIngreso', ayuda: 'Cuándo entraste al equipo', desde: DateTime(2010));
      case 'equipamiento':
        await SubAjustes.abrir(context, MiEquipamientoScreen(sesion: s));
      case 'usuario':
        await CuentaScreen.editarUsuario(context, s);
      case 'contrasena':
        await CuentaScreen.editarContrasena(context, s);
      default:
        final i = campo.indexOf(':');
        final grupo = i < 0 ? campo : campo.substring(0, i), clave = i < 0 ? '' : campo.substring(i + 1);
        switch (grupo) {
          case 'salud':
            await SaludEmergenciaScreen.editarDato(context, s, clave);
          case 'identidad':
            await IdentidadScreen.editarDato(context, s, clave);
          case 'privacidad':
            await PrivacidadScreen.editarFechaNacimiento(context, s);
        }
    }
  }

  /// Excepción de cuota solo para quien paga cuota mensual (Victor, 2026-12-10):
  /// según el cobro de su equipo y su equipamiento, nunca exentx ni personal de liga.
  bool get _muestraExcepcion {
    final d = sesion.datos;
    return d['exenta_cuota'] != true && d['personalLiga'] != true && ReservasRepo(sesion).opciones.contains(TipoReserva.mes);
  }

  /// Si el asistente de emergencia tiene al menos una lista de equipamiento
  /// activa para ofrecer (Victor, 2026-12-17): sin listas no se abre vacío.
  bool get _hayListaEquipamiento => _inventario?.listas.any((l) => l.activa && l.seccion == 'equipamiento') ?? false;

  /// Fila de Equipamiento en Mi perfil (Victor, 2026-12-17): la regla de
  /// préstamo del equipo decide si es la solicitud de emergencia (solo casos
  /// excepcionales); si se presta o no se sabe todavía, se queda como siempre.
  bool get _filaEmergencia {
    final repo = _inventario;
    return repo != null && repo.reglaPrestamo == 'excepcional' && _hayListaEquipamiento;
  }

  /// Si la liga no presta equipamiento, la fila no se muestra (Victor,
  /// 2026-12-17). Mientras la regla no llegó se muestra como siempre.
  bool get _muestraEquipamiento {
    final repo = _inventario;
    return repo == null || repo.reglaPrestamo != 'no';
  }

  /// Pide equipamiento de emergencia sin pasar por Equipamiento (Victor,
  /// 2026-12-17): carga el inventario si hace falta, abre el asistente de uso
  /// y, al enviarlo, avisa y actualiza lo que se tiene de la liga.
  Future<void> _pedirEquipamientoEmergencia() async {
    final s = sesion;
    final repo = _inventario ?? InventarioRepo(s);
    if (repo.listas.isEmpty) {
      try {
        await repo.cargar();
      } catch (_) {}
    }
    if (!mounted) return;
    // Si ya no hay listas de equipamiento, no se abre un asistente vacío:
    // se entra a Mi equipamiento como siempre.
    if (!repo.listas.any((l) => l.activa && l.seccion == 'equipamiento')) {
      await SubAjustes.abrir(context, MiEquipamientoScreen(sesion: s));
      if (mounted) setState(() {});
      return;
    }
    final ok = await SubAjustes.abrir<bool>(context, PrestamoAsistente(repo: repo, equipo: EquipoRepo.de(s), modo: ModoPrestamo.uso));
    if (ok != true || !mounted) return;
    Avisos(context).mostrar('Pedido enviado. Un Pivot decidirá por cuánto tiempo.');
    final actualizado = await LoQueTienesDeLaLiga.cargar(s, forzar: true);
    if (mounted) setState(() => _inventario = actualizado);
  }

  @override
  void initState() {
    super.initState();
    // Todo Mi perfil se precarga al abrir, en paralelo (Victor, 2026-12-16):
    // cuota y pagos, saldo, notificaciones, cuentas de la liga, excepciones,
    // equipamiento (inventario y lo que usas de la liga), tu ficha de Equipo,
    // reglas de la liga e identidad y dirección (país del equipo, pin del
    // mapa). Así las secciones abren con sus datos puestos y sin repetir
    // pedidos.
    if (eventos.cuota == null) unawaited(eventos.recargarCuota());
    unawaited(NotificacionesScreen.precargar(sesion.api));
    Navegacion.arriba.addListener(_subir);
    unawaited(revisarTransparencia(sesion));
    _cargarEquipamiento();
    unawaited(EquipoRepo.de(sesion).cargar());
    ConfigLiga.de(sesion);
    unawaited(sesion.cargarPaisEquipo());
    unawaited(IdentidadScreen.precargar(sesion));
    if (sesion.datos.isNotEmpty) {
      unawaited(PagosScreen.precargar(sesion));
      unawaited(sesion.precargarMiEquipoLiga());
      unawaited(ExcepcionesPanelScreen.precargar(sesion));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Barra de vidrio: el contenido pasa por detrás (Victor, 2026-11-13).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        // Buscador a todo el ancho de la barra (Victor, 2026-11-27).
        // Sin alto propio (Victor, 2026-12-16): el campo de 58 va centrado en
        // los 72 de `BarraPivot`, como las pills de las otras secciones.
        title: Semantics(
          button: true,
          label: 'Buscar un ajuste',
          // El mismo buscador que Calendario (Victor, 2026-12-15): alto 58,
          // texto 16.5, ícono 26 y el fondo del buscador. Es un botón: al
          // tocarlo abre la búsqueda de Mi perfil.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _buscar,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CampoBusquedaBarra(controller: _busqueda, hint: 'Buscar en perfil', autofocus: false),
              ),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([sesion, eventos, transparenciaActiva, ConfigLiga.de(sesion)]),
        builder: (context, _) {
          final d = sesion.datos;
          final conFicha = d.isNotEmpty; // admins "puros" no tienen fila en Equipo
          final faltan = DatosPendientes.calcular(d, pro: esPro(sesion)).map((x) => x.titulo).toSet();
          bool falta(String t) => conFicha && faltan.contains(t);
          final c = eventos.cuota;
          final pagos = PagosScreen.tieneAlgo(c);
          final debe = c != null && c.pagaCuotaMensual && !c.alDia;
          // Excepción de cuota solo para quien paga cuota mensual (Victor, 2026-11-12);
          // por el cobro de su equipo, no por la categoría (Victor, 2026-12-10).
          final pagaCuota = _muestraExcepcion;
          // Sin Pro: salud, identidad y privacidad con candado (Victor, 19-12-2026).
          final pro = esPro(sesion);
          return ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
            children: [
              // Mi perfil (Victor, 2026-11-12): arriba quién eres y tus datos
              // de la ficha; después pagos y datos personales; al final, la app.

              BannerAvisos(api: sesion.api),
              if (conFicha) MiPerfilEditable(sesion: sesion),
              // Lo que llevas como entrenadorx este mes (Victor, 2026-11-27: antes en Entreno).
              // Herramientas de la liga salió de Mi perfil (Victor, 2026-11-22):
              // todo está en Liga; los interruptores, en Mi Liga.

              GrupoAjustes(
                filas: [
                  // Pagos y cuota son de Finanzas (Pro): sin Pro no se muestran
                  // (Victor, 19-12-2026).
                  if (pagos && pro)
                    FilaAjuste(
                      icono: Symbols.receipt_long_rounded,
                      seccion: 'reservas',
                      titulo: 'Mis pagos y reservas',
                      valor: debe ? 'Tienes la cuota pendiente' : 'Recibos, reservas y cuota',
                      pendiente: debe,
                      alTocar: () => SubAjustes.abrir(context, PagosScreen(repo: eventos)),
                    ),
                  if (conFicha && pagaCuota && pro)
                    FilaAjuste(
                      icono: Symbols.volunteer_activism_rounded,
                      seccion: 'cuota',
                      titulo: 'Excepción de cuota',
                      valor: 'Tus excepciones y solicitudes',
                      alTocar: () => SubAjustes.abrir(context, ExcepcionesPanelScreen(sesion: sesion)),
                    ),
                  // Avisar que estarás fuera (Victor, 2026-12-09): enfermedad,
                  // viaje o lesión desde Mi perfil. Abre directo el asistente
                  // de ausencias, sin lista ni «Asistiré» (Victor,
                  // 2026-12-16). Al cerrarlo vuelve a Mi perfil; si la liga
                  // pide aprobación, queda como pedido para un Pivot en
                  // Notificaciones.
                  if (conFicha && !pro)
                    FilaAjuste(
                      icono: Symbols.event_busy_rounded,
                      seccion: 'salud',
                      titulo: 'Avisar que estarás fuera',
                      valor: 'Disponible en Pro',
                      derecha: const EtiquetaPro(),
                      alTocar: () => abrirCandadoPro(context, FuncionPro.anticipada, sesion: sesion),
                    ),
                  if (conFicha && pro)
                    FilaAjuste(
                      icono: Symbols.event_busy_rounded,
                      seccion: 'salud',
                      titulo: 'Avisar que estarás fuera',
                      valor: 'Viaje, enfermedad, lesión u otro motivo',
                      alTocar: () async {
                        final guardado = await SubAjustes.abrir<bool>(context, AnticipadaScreen(repo: eventos, soloAusencias: true));
                        if (guardado == true && mounted) {
                          Avisos(this.context).mostrar('Asistencia anticipada aplicada.');
                        }
                      },
                    ),
                  // Sección Equipamiento (Victor, 2026-12-07): adentro, tu
                  // equipamiento o la roja de emergencia, y lo que tienes de la
                  // liga. Sale con ficha, sin esperar el pedido (Victor,
                  // 2026-12-16). Con la regla de préstamo ya cargada, si la
                  // liga solo presta en casos excepcionales la fila pide
                  // directo el equipamiento de emergencia; si no presta, no se
                  // muestra (Victor, 2026-12-17).
                  // Equipamiento de la liga: Inventario (Pro).
                  if (conFicha && _muestraEquipamiento && pro)
                    FilaAjuste(
                      icono: _filaEmergencia ? Symbols.inventory_2_rounded : Symbols.roller_skating_rounded,
                      seccion: 'equipamiento',
                      titulo: _filaEmergencia ? 'Solicita equipamiento de emergencia' : 'Equipamiento',
                      valor: _filaEmergencia
                          ? 'Si se te rompió o estás haciendo mantenimiento a tu equipamiento.'
                          : MiEquipamientoScreen.hayPendiente()
                          ? 'Tienes algo que devolver a la liga'
                          : 'Tu equipamiento y lo que tienes de la liga',
                      pendiente: MiEquipamientoScreen.hayPendiente(),
                      alTocar: _filaEmergencia
                          ? _pedirEquipamientoEmergencia
                          : () async {
                              await SubAjustes.abrir(context, MiEquipamientoScreen(sesion: sesion));
                              if (mounted) setState(() {});
                            },
                    ),
                  // Mi equipamiento se movió al Inventario (Victor, 2026-11-13).
                  // Cuentas de la liga, si Finanzas las hace visibles (2026-11-27).
                  if (transparenciaActiva.value)
                    FilaAjuste(
                      icono: Symbols.account_balance_wallet_rounded,
                      seccion: 'recaudacion',
                      titulo: 'Cuentas de la liga',
                      valor: 'Totales por mes y cierres de año',
                      alTocar: () => SubAjustes.abrir(context, TransparenciaScreen(sesion: sesion)),
                    ),
                ],
              ),
              if (conFicha)
                GrupoAjustes(
                  filas: [
                    FilaAjuste(
                      icono: Symbols.emergency_rounded,
                      seccion: 'salud',
                      titulo: 'Salud y emergencia',
                      valor: pro ? 'Contactos, seguro y ficha médica' : 'Disponible en Pro',
                      pendiente: pro && (falta('Contacto de emergencia') || falta('Ficha de salud')),
                      derecha: pro ? null : const EtiquetaPro(),
                      alTocar: () =>
                          pro ? SubAjustes.abrir(context, SaludEmergenciaScreen(sesion: sesion)) : abrirCandadoPro(context, FuncionPro.salud, sesion: sesion),
                    ),
                    FilaAjuste(
                      icono: Symbols.badge_rounded,
                      seccion: 'identidad',
                      titulo: 'Identidad y dirección',
                      valor: pro ? 'Documento y dónde vives' : 'Disponible en Pro',
                      pendiente: pro && (falta('Identidad legal') || falta('Dirección')),
                      derecha: pro ? null : const EtiquetaPro(),
                      alTocar: () =>
                          pro ? SubAjustes.abrir(context, IdentidadScreen(sesion: sesion)) : abrirCandadoPro(context, FuncionPro.identidad, sesion: sesion),
                    ),
                  ],
                ),

              GrupoAjustes(
                filas: [
                  if (conFicha)
                    FilaAjuste(
                      icono: Symbols.lock_rounded,
                      seccion: 'privacidad',
                      titulo: 'Privacidad',
                      valor: pro ? 'Qué ve el resto del equipo' : 'Disponible en Pro',
                      pendiente: pro && (falta('Opciones de privacidad') || falta('Fecha de nacimiento')),
                      derecha: pro ? null : const EtiquetaPro(),
                      alTocar: () =>
                          pro ? SubAjustes.abrir(context, PrivacidadScreen(sesion: sesion)) : abrirCandadoPro(context, FuncionPro.privacidad, sesion: sesion),
                    ),
                  if (conFicha)
                    FilaAjuste(
                      icono: Symbols.notifications_rounded,
                      seccion: 'notificaciones',
                      titulo: 'Notificaciones',
                      valor: 'Qué avisos recibes',
                      alTocar: () => SubAjustes.abrir(context, NotificacionesScreen(sesion: sesion)),
                    ),
                  // Dejar de ser entrenadorx está solo en Entreno (Victor, 2026-11-27).
                  // Equipo técnico: Pro (Victor, 19-12-2026).
                  if (conFicha && sesion.coachEstado != 'aprobado' && pro) FilaSerCoach(sesion: sesion),
                  FilaAjuste(
                    icono: Symbols.manage_accounts_rounded,
                    seccion: 'cuenta',
                    titulo: 'Cuenta y acceso',
                    valor: 'Usuario, contraseña, cerrar sesión',
                    pendiente: conFicha && d['tienePassword'] == false,
                    alTocar: () => SubAjustes.abrir(context, CuentaScreen(sesion: sesion)),
                  ),
                  FilaAjuste(
                    icono: Symbols.forum_rounded,
                    seccion: 'cuenta',
                    titulo: 'Enviar comentarios',
                    valor: 'Un error, una idea o una duda',
                    alTocar: () => enviarComentarios(context),
                  ),
                ],
              ),
              const VersionApp(),
            ],
          );
        },
      ),
    );
  }
}

/// "Usas de la liga: 2 listas" o "Todo propio" (Victor, 2026-11-17: las
/// listas las arma cada liga; los nombres se ven al abrir).
String textoEquipamiento(Map<String, dynamic> d) {
  final eq = d['equipoLiga'];
  if (eq is Map) {
    if (eq.isEmpty) return 'Todo propio';
    return eq.length == 1 ? 'Usas 1 cosa de la liga' : 'Usas ${eq.length} cosas de la liga';
  }
  final pat = '${d['necesitaPatines'] ?? ''}' == 'Sí';
  final talla = '${d['talla'] ?? ''}'.trim();
  final pro = '${d['necesitaProtecciones'] ?? ''}'.trim();
  final patTxt = pat ? 'Patines del equipo${talla.isEmpty ? '' : ' ($talla)'}' : 'Patines propios';
  final proTxt = pro.isEmpty || pro == 'No' ? 'protecciones propias' : (pro == 'Sí' ? 'protecciones del equipo' : 'del equipo: ${pro.toLowerCase()}');
  return '$patTxt · $proTxt';
}

/// Fecha "aaaa-mm-dd" → "14 de diciembre de 1995".
String fechaLarga(Object? iso) {
  final f = Fechas.desdeIso(iso);
  return f == null ? '' : '${f.day} de ${Fechas.mes(f)} de ${f.year}';
}

/// Galería, cámara o quitar. La imagen se reduce antes de subirla.
Future<void> cambiarFoto(BuildContext context, Sesion sesion) async {
  final tiene = sesion.fotoPerfil.isNotEmpty;
  final opcion = await abrirHoja<String>(
    context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: const Icon(Symbols.photo_library_rounded), title: const Text('Elegir de la galería'), onTap: () => Navigator.of(c).pop('galeria')),
          ListTile(leading: const Icon(Symbols.photo_camera_rounded), title: const Text('Tomar una foto'), onTap: () => Navigator.of(c).pop('camara')),
          if (tiene)
            ListTile(
              leading: Icon(Symbols.delete_outline_rounded, color: c.pivot.marcaTexto),
              title: Text('Quitar foto', style: TextStyle(color: c.pivot.marcaTexto)),
              onTap: () => Navigator.of(c).pop('quitar'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (opcion == null || !context.mounted) return;
  if (opcion == 'quitar') {
    await guardarConAviso(context, () => sesion.subirFoto(null), ok: 'Foto quitada');
  } else {
    final XFile? img;
    try {
      img = await ImagePicker().pickImage(
        source: opcion == 'camara' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
        preferredCameraDevice: CameraDevice.front,
      );
    } catch (_) {
      if (context.mounted) Avisos(context).mostrar('No se pudo abrir la cámara o la galería.', error: true);
      return;
    }
    if (img == null || !context.mounted) return;
    final original = await img.readAsBytes();
    if (!context.mounted) return;
    // Lienzo para encuadrar, como en la web.
    final bytes = await RecorteFotoScreen.abrir(context, original);
    if (bytes == null || !context.mounted) return;
    await guardarConAviso(context, () => sesion.subirFoto(bytes), ok: 'Foto actualizada');
  }
  EquipoRepo.de(sesion).cargar(forzar: true);
}

/// Desde el recordatorio "Completa tu perfil": abre la pantalla del dato.
/// Lo que ve el equipo (foto, teléfono, nombre…) se completa en tu ficha.
void abrirPendiente(BuildContext context, Sesion sesion, String clave) {
  final Widget? pantalla = switch (clave) {
    'contactos' || 'salud' => SaludEmergenciaScreen(sesion: sesion),
    'privacidad' => PrivacidadScreen(sesion: sesion),
    'identidad' => IdentidadScreen(sesion: sesion),
    _ => null,
  };
  if (clave == 'foto') {
    cambiarFoto(context, sesion);
  } else if (clave == 'datos') {
    PersonaScreen.abrir(context, EquipoRepo.de(sesion), sesion.nombre ?? '');
  } else if (pantalla != null) {
    SubAjustes.abrir(context, pantalla);
  }
}
