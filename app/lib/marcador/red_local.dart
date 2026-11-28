// Marcador en red local (etapa 3): un teléfono hace de anfitrión en el Wi-Fi
// del lugar y los demás se conectan a su IP. Solo en la app (no en la web:
// el navegador no deja hablar con http desde una página https).
export 'red_local_stub.dart' if (dart.library.io) 'red_local_io.dart';
