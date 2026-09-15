import '../services/api_client.dart';

/// Slike sa API-ja dolaze kao relativan put (npr. "/images/uploads/menu-items/x.jpg") -
/// treba ih spojiti sa baznim URL-om API-ja da bi se prikazale u Image.network/CachedNetworkImage.
String? resolveImageUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  return '${ApiClient.baseUrl}$url';
}
