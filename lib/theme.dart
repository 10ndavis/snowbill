import 'package:material_ui/material_ui.dart';

/// Snowbill's colors, kept from the original design.
class SnowbillColors {
  static const Color background = Color.fromRGBO(38, 42, 62, 1);
  static const Color surface = Color.fromRGBO(52, 56, 76, 1);
  static const Color raised = Color.fromRGBO(64, 69, 92, 1);
  static const Color accent = Color.fromRGBO(89, 207, 206, 1);
  static const Color owed = Colors.redAccent;
  static const Color saved = Colors.greenAccent;

  /// Colors for one debt each in charts, starting from the accent.
  static const List<Color> series = [
    accent,
    Color(0xFF7FA8F5),
    Color(0xFFB39DDB),
    Color(0xFFF2B866),
    Color(0xFFE57A9A),
    Color(0xFF8BD17C),
  ];

  static Color forIndex(int index) => series[index % series.length];
}
