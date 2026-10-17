import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../utils/image_url.dart';

/// Krug sa slikom korisnika; dok slika ne stigne (ili ako je nema) prikazuje inicijale.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.imageUrl, this.radius = 16});

  final String name;
  final String? imageUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = _InitialsText(name: name, radius: radius);
    final resolvedUrl = resolveImageUrl(imageUrl);
    if (resolvedUrl == null) {
      return CircleAvatar(radius: radius, child: initials);
    }
    return CircleAvatar(
      radius: radius,
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: resolvedUrl,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          placeholder: (_, _) => initials,
          errorWidget: (_, _, _) => initials,
        ),
      ),
    );
  }
}

class _InitialsText extends StatelessWidget {
  const _InitialsText({required this.name, required this.radius});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    final String initials;
    if (parts.isEmpty) {
      initials = '?';
    } else if (parts.length == 1) {
      initials = parts.first[0].toUpperCase();
    } else {
      initials = (parts.first[0] + parts.last[0]).toUpperCase();
    }
    return Center(child: Text(initials, style: TextStyle(fontSize: radius * 0.75)));
  }
}
