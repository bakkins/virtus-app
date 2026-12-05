import 'dart:typed_data';

import 'package:flutter/material.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.url,
    required this.initials,
    this.radius = 20,
    this.bytes,
  });

  final String? url;
  final String initials;
  final double radius;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Text(
      initials,
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontSize: radius * 0.7,
        fontWeight: FontWeight.bold,
      ),
    );

    final ImageProvider<Object>? image = bytes != null
        ? MemoryImage(bytes!)
        : (url != null && url!.isNotEmpty ? NetworkImage(url!) : null);

    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: image == null
          ? fallback
          : ClipOval(
              child: Image(
                image: image,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
            ),
    );
  }
}
