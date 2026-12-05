import 'package:flutter/material.dart';

import '../../theme/theme_extensions.dart';

class ProgressRow extends StatelessWidget {
  const ProgressRow({
    super.key,
    required this.icon,
    required this.label,
    required this.display,
    required this.progress,
  });

  final IconData icon;
  final String label;
  final String display;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Row(
      children: [
        Icon(icon, size: tokens.iconSize.medium),
        SizedBox(width: tokens.spacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  Text(display, style: const TextStyle(fontSize: 12)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: tokens.smallRadius,
                child: LinearProgressIndicator(value: progress, minHeight: 8),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
