bool get redLocalDisponible => false;

Future<Map<String, dynamic>> pedirLocal(String host, Map<String, Object?> cuerpo) => throw UnsupportedError('Solo en la app');

class ServidorMarcadorLocal {
  ServidorMarcadorLocal({required this.nube, required this.ahora, required this.partido});
  final Future<Map<String, dynamic>> Function(int desde, List<Map<String, Object?>> eventos) nube;
  final DateTime Function() ahora;
  final Map<String, dynamic> Function() partido;
  String? ip;
  int puerto = 8787;
  String codigo = '';
  bool nubeConectada = false;
  int get sinSubir => 0;
  Future<void> iniciar() => throw UnsupportedError('Solo en la app');
  Future<void> detener() async {}
  Map<String, dynamic> procesar(Map datos) => const {'exito': false};
}
