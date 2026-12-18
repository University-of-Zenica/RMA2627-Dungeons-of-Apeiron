import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'icons.dart';

/// Sprites dropped into `assets/images/gen/` (made outside the code, see
/// docs/SPRITE_LIST.md). Every one is optional: when a file is missing the
/// game draws its own artwork instead.
abstract final class GenArt {
  static const _root = 'assets/images/gen/';
  static final _images = <String, ui.Image>{};

  /// Image for [name] such as `weapons/w_knight` or `skills/hurl_axe`.
  static ui.Image? image(String name) => _images[name];

  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final path in manifest.listAssets()) {
        if (!path.startsWith(_root) || !path.endsWith('.png')) continue;
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final name = path.substring(_root.length, path.length - 4);
        _images[name] = (await codec.getNextFrame()).image;
      }
    } catch (_) {
      // No generated art (tests, or none added yet): built-in art is used.
    }
    for (final icon in UiIcon.values) {
      final img = _images['icons/${icon.name}'];
      if (img != null) UiIcons.overrides[icon] = img;
    }
  }
}
