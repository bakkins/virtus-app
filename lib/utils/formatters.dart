import 'package:flutter/material.dart';

/// Formats a number without an unnecessary trailing `.0`.
String formatNumber(double value, {int decimals = 1}) {
  if (value % 1 == 0) return value.toInt().toString();
  return value.toStringAsFixed(decimals);
}

String formatWeight(double value) => formatNumber(value);

String formatVolume(double value) => formatNumber(value);

/// Volume summaries are usually whole kilograms.
String formatWholeVolume(double value) => formatNumber(value, decimals: 0);

String formatDate(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatMediumDate(date);
