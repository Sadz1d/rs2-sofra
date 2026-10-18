import '../services/api_client.dart';

/// Slike sa API-ja dolaze kao relativan put (npr. "/images/seed/menu/x.png") - spajaju se s baznim URL-om API-ja
/// da bi ih CachedNetworkImage mogao dohvatiti. Vraca null kad slike nema.
String? resolveImageUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  return '${ApiClient.baseUrl}${url.startsWith('/') ? url : '/$url'}';
}
