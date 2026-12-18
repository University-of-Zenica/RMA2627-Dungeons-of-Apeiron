import 'dart:ui';

/// The touch controls a player can move around.
enum HudControl {
  attack('Attack', 42, Offset(82, 70)),
  ability('Ability', 30, Offset(146, 124)),
  dodge('Dodge', 30, Offset(168, 50));

  const HudControl(this.label, this.radius, this.home);
  final String label;

  /// Radius at 100 % button size.
  final double radius;

  /// Default centre, measured from the bottom-right corner (bottom-left
  /// when left-handed).
  final Offset home;
}

/// How the in-game controls are arranged. Pure data, set in the settings.
class HudLayout {
  const HudLayout({
    this.buttonScale = 1,
    this.leftHanded = false,
    this.shake = true,
    this.vibration = true,
    this.positions = const {},
  });

  /// Size of the action buttons, 0.8-1.4.
  final double buttonScale;

  /// Buttons on the left, joystick on the right.
  final bool leftHanded;

  /// Screen shake on hits and explosions.
  final bool shake;

  /// A short buzz when the hero is hit.
  final bool vibration;

  /// Moved buttons: centre from the bottom corner on the buttons' side.
  final Map<HudControl, Offset> positions;

  Offset centreOf(HudControl c) => positions[c] ?? c.home;
  double radiusOf(HudControl c) => c.radius * buttonScale;

  HudLayout copyWith({
    double? buttonScale,
    bool? leftHanded,
    bool? shake,
    bool? vibration,
    Map<HudControl, Offset>? positions,
  }) => HudLayout(
    buttonScale: buttonScale ?? this.buttonScale,
    leftHanded: leftHanded ?? this.leftHanded,
    shake: shake ?? this.shake,
    vibration: vibration ?? this.vibration,
    positions: positions ?? this.positions,
  );

  Map<String, Object> toMap() => {
    'buttonScale': buttonScale,
    'leftHanded': leftHanded,
    'shake': shake,
    'vibration': vibration,
    for (final MapEntry(key: c, value: o) in positions.entries)
      'pos.${c.name}': [o.dx, o.dy],
  };

  static HudLayout fromMap(Map<String, Object?> m) {
    final positions = <HudControl, Offset>{};
    for (final c in HudControl.values) {
      final p = m['pos.${c.name}'];
      if (p is List && p.length == 2 && p[0] is num && p[1] is num) {
        positions[c] = Offset(
          (p[0] as num).toDouble(),
          (p[1] as num).toDouble(),
        );
      }
    }
    final scale = m['buttonScale'];
    return HudLayout(
      buttonScale: scale is num ? scale.toDouble().clamp(.8, 1.4) : 1,
      leftHanded: m['leftHanded'] == true,
      shake: m['shake'] != false,
      vibration: m['vibration'] != false,
      positions: positions,
    );
  }
}
