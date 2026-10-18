/// Sirov dogadjaj sa bilo kojeg huba - provideri (narudzbe, rezervacije, stolovi) filtriraju ga po hubu i metodi.
class SignalREvent {
  SignalREvent({required this.hub, required this.method, required this.data})
      : receivedAt = DateTime.now();

  final String hub;
  final String method;
  final dynamic data;
  final DateTime receivedAt;
}
