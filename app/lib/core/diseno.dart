/// Sistema de diseño de Pivot (Victor, 2026-12-05). Un solo import para las
/// piezas compartidas: si se cambia una aquí, cambia en toda la app.
/// El mapa completo (qué usar y cuándo) está en DISENO.md, en la raíz del repo.
library;

export '../ajustes/componentes.dart' show GrupoAjustes, FilaAjuste, SubAjustes, abrirFormulario;
export 'asistente.dart' show Asistente, EncabezadoPasos;
export 'banner_ayuda.dart' show BannerAyuda;
export 'desplegable.dart' show SeccionDesplegable;
export 'encabezado_seccion.dart' show EncabezadoSeccion, TituloSeccion, TarjetaCrear;
export 'movimiento.dart' show Movimiento;
export 'tema.dart' show PivotPaleta, PivotRadios, PivotEstilos, BordesDifuminados;
export 'toast.dart' show Avisos, mostrarToast, ocultarToast, ObservadorToast;
