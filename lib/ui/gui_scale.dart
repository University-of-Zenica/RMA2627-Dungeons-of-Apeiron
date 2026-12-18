import 'package:flutter/widgets.dart';

/// Makes the whole interface bigger or smaller (the "GUI size" setting):
/// the child is laid out on a smaller or larger logical screen and drawn
/// scaled to fill the real one, so every screen keeps its proportions.
class GuiScale extends StatelessWidget {
  const GuiScale({super.key, required this.scale, required this.child});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if ((scale - 1).abs() < .001) return child;
    final mq = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth / scale, box.maxHeight / scale);
        return MediaQuery(
          data: mq.copyWith(
            size: size,
            padding: mq.padding / scale,
            viewPadding: mq.viewPadding / scale,
            viewInsets: mq.viewInsets / scale,
          ),
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: size.width,
            maxWidth: size.width,
            minHeight: size.height,
            maxHeight: size.height,
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.topLeft,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Undoes [GuiScale] for a child that sizes itself (the dungeon view has
/// its own button-size setting).
class GuiUnscaled extends StatelessWidget {
  const GuiUnscaled({super.key, required this.scale, required this.child});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      GuiScale(scale: 1 / scale, child: child);
}
