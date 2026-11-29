import 'package:flutter/material.dart';

enum SectionTitleStyle { large, compact }

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.text, {
    super.key,
    this.style = SectionTitleStyle.large,
  });

  final String text;
  final SectionTitleStyle style;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final textStyle = switch (style) {
      SectionTitleStyle.large => textTheme.titleLarge,
      SectionTitleStyle.compact => const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    };

    return Text(text, style: textStyle);
  }
}
