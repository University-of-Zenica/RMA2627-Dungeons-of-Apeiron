import 'dart:ui';

/// `Gradient.linear` / `Gradient.radial` that spread any number of colours
/// evenly when no stops are given.
Shader uiLinear(
  Offset from,
  Offset to,
  List<Color> colors, [
  List<double>? stops,
]) => Gradient.linear(from, to, colors, stops ?? _even(colors.length));

Shader uiRadial(
  Offset centre,
  double radius,
  List<Color> colors, [
  List<double>? stops,
]) => Gradient.radial(centre, radius, colors, stops ?? _even(colors.length));

List<double>? _even(int n) =>
    n == 2 ? null : [for (var i = 0; i < n; i++) i / (n - 1)];
