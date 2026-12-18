import 'dart:ui';

/// What a skin's boards are made of.
enum SkinMaterial { wood, stone, marble }

/// What hangs on a skin's frames.
enum SkinDecor { vines, chains, laurel, festive }

/// A look for every menu and the in-game HUD. Dungeon stone is free and every
/// hero starts with it; the others are bought with Aperon in the shop.
class UiSkin {
  const UiSkin({
    required this.id,
    required this.name,
    required this.blurb,
    required this.price,
    required this.material,
    required this.decor,
    required this.board,
    required this.boardLight,
    required this.boardDark,
    required this.frame,
    required this.frameLight,
    required this.frameDark,
    required this.trim,
    required this.trimLight,
    required this.trimDark,
    required this.text,
    required this.textDim,
    required this.title,
    required this.inset,
    required this.backdropTop,
    required this.backdropBottom,
    required this.glow,
    required this.leaf,
  });

  final String id;
  final String name;
  final String blurb;

  /// Aperon; 0 = owned from the start.
  final int price;
  final SkinMaterial material;
  final SkinDecor decor;

  /// The board (panel) surface.
  final Color board, boardLight, boardDark;

  /// Thick frame around boards and buttons.
  final Color frame, frameLight, frameDark;

  /// Metal trim: gold for wood, iron for stone, bronze for marble.
  final Color trim, trimLight, trimDark;

  /// Body text on boards, and dimmer secondary text.
  final Color text, textDim;

  /// Title lettering.
  final Color title;

  /// Sunken fields and slots.
  final Color inset;

  /// Screen background behind the boards.
  final Color backdropTop, backdropBottom;

  /// Torch / candle glow and embers.
  final Color glow;

  /// Leaves on vines (or holly / pine needles).
  final Color leaf;

  bool get isLight => material == SkinMaterial.marble;
}

const kWoodSkin = UiSkin(
  id: 'wood',
  name: 'Oakwood',
  blurb: 'Carved oak, gold fittings and creeping ivy.',
  price: 400,
  material: SkinMaterial.wood,
  decor: SkinDecor.vines,
  board: Color(0xFF54341F),
  boardLight: Color(0xFF6C4428),
  boardDark: Color(0xFF2A190C),
  frame: Color(0xFF5C381D),
  frameLight: Color(0xFF83552E),
  frameDark: Color(0xFF1C1007),
  trim: Color(0xFFBF8D38),
  trimLight: Color(0xFFE8CB86),
  trimDark: Color(0xFF664313),
  text: Color(0xFFEAD6AE),
  textDim: Color(0xFFBCA27A),
  title: Color(0xFFF0BE58),
  inset: Color(0xFF1D1209),
  backdropTop: Color(0xFF1B140D),
  backdropBottom: Color(0xFF060403),
  glow: Color(0xFFEE912C),
  leaf: Color(0xFF46762A),
);

const kStoneSkin = UiSkin(
  id: 'stone',
  name: 'Dungeon Stone',
  blurb: 'Cold granite blocks bound with iron and chains.',
  price: 0,
  material: SkinMaterial.stone,
  decor: SkinDecor.chains,
  board: Color(0xFF403D39),
  boardLight: Color(0xFF58544E),
  boardDark: Color(0xFF1E1C1A),
  frame: Color(0xFF35322F),
  frameLight: Color(0xFF5A5650),
  frameDark: Color(0xFF100F0E),
  trim: Color(0xFF7E8285),
  trimLight: Color(0xFFC2C5C6),
  trimDark: Color(0xFF2A2D30),
  text: Color(0xFFE4DAC6),
  textDim: Color(0xFFA79E8D),
  title: Color(0xFFE2AE4C),
  inset: Color(0xFF131211),
  backdropTop: Color(0xFF1B1917),
  backdropBottom: Color(0xFF040404),
  glow: Color(0xFFE07E28),
  leaf: Color(0xFF4E5A2C),
);

const kMarbleSkin = UiSkin(
  id: 'marble',
  name: 'Ancient Marble',
  blurb: 'Sunlit temple marble with bronze and a meander frieze.',
  price: 600,
  material: SkinMaterial.marble,
  decor: SkinDecor.laurel,
  board: Color(0xFFD3C7B1),
  boardLight: Color(0xFFE9E0CF),
  boardDark: Color(0xFF9A8B71),
  frame: Color(0xFFBBAC90),
  frameLight: Color(0xFFE4DAC5),
  frameDark: Color(0xFF6A5C46),
  trim: Color(0xFFB0834A),
  trimLight: Color(0xFFE6C48C),
  trimDark: Color(0xFF6B4A22),
  text: Color(0xFF4A3524),
  textDim: Color(0xFF7A6248),
  title: Color(0xFF8A5A2A),
  inset: Color(0xFFCBBDA3),
  backdropTop: Color(0xFF8E826C),
  backdropBottom: Color(0xFF2E271D),
  glow: Color(0xFFFFB347),
  leaf: Color(0xFF677538),
);

const kFrostSkin = UiSkin(
  id: 'frost',
  name: 'Winter Feast',
  blurb: 'Snow-capped oak, holly, ribbons and warm string lights.',
  price: 800,
  material: SkinMaterial.wood,
  decor: SkinDecor.festive,
  board: Color(0xFF59361F),
  boardLight: Color(0xFF724729),
  boardDark: Color(0xFF2C1A0C),
  frame: Color(0xFF5E3A1E),
  frameLight: Color(0xFF86582F),
  frameDark: Color(0xFF1C1007),
  trim: Color(0xFFC99C40),
  trimLight: Color(0xFFEED493),
  trimDark: Color(0xFF7A5218),
  text: Color(0xFFEFDDBC),
  textDim: Color(0xFFC5AC84),
  title: Color(0xFFF4C866),
  inset: Color(0xFF2A1A0F),
  backdropTop: Color(0xFF0F1A2C),
  backdropBottom: Color(0xFF02050B),
  glow: Color(0xFFFFD27A),
  leaf: Color(0xFF2A6634),
);

const kUiSkins = [kStoneSkin, kWoodSkin, kMarbleSkin, kFrostSkin];

UiSkin skinById(String? id) =>
    kUiSkins.firstWhere((s) => s.id == id, orElse: () => kStoneSkin);
