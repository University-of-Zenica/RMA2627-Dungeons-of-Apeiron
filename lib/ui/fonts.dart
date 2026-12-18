import 'dart:ui';

/// Bundled typefaces (SIL Open Font License, see `assets/fonts/`).
///
/// Cinzel, carved Roman capitals, is for big titles, which are drawn on the
/// interface's pixel grid ([GoldTitle]) so they look hand-pixelled.
/// Pixelify Sans, a pixel face, is for everything else: labels, numbers and
/// running text. Both are variable fonts: weights are [FontVariation]s.
abstract final class UiFont {
  static const title = 'Cinzel';
  static const pixel = 'Pixelify';

  /// Running text (was IM Fell; now the pixel face as well).
  static const body = pixel;

  /// Pixelify only goes from 400 to 700.
  static List<FontVariation> pixelWeight(FontWeight? w) => [
    FontVariation('wght', (w?.value ?? 400).clamp(400, 700).toDouble()),
  ];

  static const w400 = [FontVariation('wght', 400)];
  static const w500 = [FontVariation('wght', 500)];
  static const w600 = [FontVariation('wght', 600)];
  static const w700 = [FontVariation('wght', 700)];
  static const w800 = [FontVariation('wght', 800)];
  static const w900 = [FontVariation('wght', 900)];

  static List<FontVariation> weight(FontWeight w) => [
    FontVariation('wght', w.value.clamp(400, 900).toDouble()),
  ];
}
