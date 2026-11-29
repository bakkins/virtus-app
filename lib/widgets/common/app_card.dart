import 'package:flutter/material.dart';

import '../../theme/theme_extensions.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.margin,
    this.padding,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: margin ?? const EdgeInsets.all(8),
      color: color ?? scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: tokens.cardRadius),
      child: Padding(
        padding: padding ?? tokens.cardPadding,
        child: child,
      ),
    );
  }
}

class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.margin,
    this.padding,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: margin ?? tokens.cardMargin,
      padding: padding ?? tokens.cardPadding,
      decoration: BoxDecoration(
        borderRadius: tokens.cardRadius,
        color: color ?? scheme.surfaceContainerHighest,
      ),
      child: child,
    );
  }
}
