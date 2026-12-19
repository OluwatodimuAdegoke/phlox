import 'package:flutter/widgets.dart';

/// The font the icons are in (assets/fonts/TablerIcons.ttf).
const tablerFont = 'TablerIcons';

/// Draws a Tabler icon in widgets.
class TablerGlyph extends StatelessWidget {
  const TablerGlyph(this.code, {super.key, this.size = 20, required this.color});

  final int code;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        String.fromCharCode(code),
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontFamily: tablerFont, fontSize: size, height: 1, color: color),
      );
}
