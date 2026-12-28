import 'app_language.dart';

enum ThemeColor {
  white('白色', 0xFFFFFFFF),
  orange('暖橙', 0xFFFF4D5E),
  rose('玫红', 0xFFE83A6F),
  amber('琥珀', 0xFFF59E0B),
  teal('青绿', 0xFF00B894),
  blue('海蓝', 0xFF2B6BFF),
  indigo('靛蓝', 0xFF1D4ED8),
  violet('蓝紫', 0xFF7C5CFF);

  const ThemeColor(this._label, this.seed);
  final String _label;
  String get label => tr(_label);
  final int seed;

  static ThemeColor? byName(Object? name) =>
      values.where((color) => color.name == name).firstOrNull;
}
