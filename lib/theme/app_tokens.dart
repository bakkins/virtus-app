import 'package:flutter/material.dart';

@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    this.spacing = const AppSpacing(),
    this.radius = const AppRadius(),
    this.iconSize = const AppIconSize(),
  });

  final AppSpacing spacing;
  final AppRadius radius;
  final AppIconSize iconSize;

  EdgeInsets get screenPadding => EdgeInsets.all(spacing.lg);
  EdgeInsets get cardMargin =>
      EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg, 0);
  EdgeInsets get cardMarginAll => EdgeInsets.all(spacing.lg);
  EdgeInsets get cardPadding => EdgeInsets.all(spacing.lg);
  BorderRadius get cardRadius => BorderRadius.circular(radius.card);
  BorderRadius get smallRadius => BorderRadius.circular(radius.small);

  @override
  AppTokens copyWith({
    AppSpacing? spacing,
    AppRadius? radius,
    AppIconSize? iconSize,
  }) {
    return AppTokens(
      spacing: spacing ?? this.spacing,
      radius: radius ?? this.radius,
      iconSize: iconSize ?? this.iconSize,
    );
  }

  @override
  AppTokens lerp(AppTokens? other, double t) => this;
}

@immutable
class AppSpacing {
  const AppSpacing({
    this.xs = 4,
    this.sm = 8,
    this.md = 12,
    this.lg = 16,
    this.xl = 24,
  });

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
}

@immutable
class AppRadius {
  const AppRadius({this.tiny = 4, this.small = 8, this.card = 16});

  final double tiny;
  final double small;
  final double card;
}

@immutable
class AppIconSize {
  const AppIconSize({this.small = 16, this.medium = 18, this.large = 20});

  final double small;
  final double medium;
  final double large;
}
