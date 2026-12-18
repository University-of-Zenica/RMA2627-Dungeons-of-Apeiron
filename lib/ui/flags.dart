import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small painted flag of a country (simplified, no coats of arms).
class CountryFlag extends StatelessWidget {
  const CountryFlag(this.country, {super.key, this.height = 16});
  final String country;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: height * 1.5,
    height: height,
    child: CustomPaint(painter: _FlagPainter(country)),
  );
}

class _FlagPainter extends CustomPainter {
  _FlagPainter(this.country);
  final String country;

  static const _red = Color(0xFFD22F27), _white = Color(0xFFF4F4F4);
  static const _blue = Color(0xFF1F3F94), _gold = Color(0xFFF2C230);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    void stripes(List<Color> cols, {bool vertical = false}) {
      for (final (i, c) in cols.indexed) {
        canvas.drawRect(
          vertical
              ? Rect.fromLTWH(
                  r.width * i / cols.length,
                  0,
                  r.width / cols.length + .5,
                  r.height,
                )
              : Rect.fromLTWH(
                  0,
                  r.height * i / cols.length,
                  r.width,
                  r.height / cols.length + .5,
                ),
          Paint()..color = c,
        );
      }
    }

    switch (country) {
      case 'Croatia':
        stripes(const [_red, _white, _blue]);
        _checker(canvas, r.center, r.height * .42);
      case 'Serbia':
        stripes(const [_red, Color(0xFF0C4076), _white]);
      case 'Slovenia':
        stripes(const [_white, Color(0xFF005CE5), _red]);
      case 'Austria':
        stripes(const [Color(0xFFC8102E), _white, Color(0xFFC8102E)]);
      case 'Germany':
        stripes(const [
          Color(0xFF151515),
          Color(0xFFDD0000),
          Color(0xFFFFCE00),
        ]);
      case 'Montenegro':
        canvas.drawRect(r, Paint()..color = const Color(0xFFC40308));
        canvas.drawRect(
          r.deflate(r.height * .06),
          Paint()..color = const Color(0xFFC40308),
        );
        canvas.drawRect(
          r.deflate(r.height * .03),
          Paint()
            ..color = const Color(0xFFD3AE3B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r.height * .07,
        );
        canvas.drawCircle(
          r.center,
          r.height * .2,
          Paint()..color = const Color(0xFFD3AE3B),
        );
      case 'North Macedonia':
        canvas.drawRect(r, Paint()..color = const Color(0xFFD20000));
        final sun = Paint()..color = const Color(0xFFFFE600);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawPath(
            Path()
              ..moveTo(r.center.dx, r.center.dy)
              ..lineTo(
                r.center.dx + math.cos(a - .12) * r.width,
                r.center.dy + math.sin(a - .12) * r.width,
              )
              ..lineTo(
                r.center.dx + math.cos(a + .12) * r.width,
                r.center.dy + math.sin(a + .12) * r.width,
              )
              ..close(),
            sun,
          );
        }
        canvas.drawCircle(
          r.center,
          r.height * .18,
          Paint()..color = const Color(0xFFD20000),
        );
        canvas.drawCircle(r.center, r.height * .14, sun);
      case 'Bosnia and Herzegovina':
        canvas.drawRect(r, Paint()..color = const Color(0xFF002395));
        canvas.drawPath(
          Path()
            ..moveTo(r.width * .28, 0)
            ..lineTo(r.width * .78, 0)
            ..lineTo(r.width * .78, r.height)
            ..close(),
          Paint()..color = const Color(0xFFFECB00),
        );
        for (var i = 0; i < 7; i++) {
          canvas.drawCircle(
            Offset(r.width * (.2 + i * .085), r.height * (.02 + i * .155)),
            r.height * .05,
            Paint()..color = _white,
          );
        }
      default:
        stripes(const [Color(0xFF5A4630), Color(0xFF8A6A3A)]);
        canvas.drawCircle(r.center, r.height * .25, Paint()..color = _gold);
    }
    canvas.drawRect(
      r,
      Paint()
        ..color = const Color(0xFF1A1008)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, r.width, r.height * .45),
      Paint()..color = Colors.white.withValues(alpha: .12),
    );
  }

  void _checker(Canvas canvas, Offset c, double h) {
    final cell = h / 4;
    final box = Rect.fromCenter(center: c, width: cell * 4, height: h);
    canvas.drawRect(box, Paint()..color = _white);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 4; x++) {
        if ((x + y).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(box.left + x * cell, box.top + y * cell, cell, cell),
            Paint()..color = _red,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.country != country;
}
