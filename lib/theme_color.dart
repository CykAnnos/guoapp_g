import 'app_language.dart';

enum ThemeColor {
  white('白色', 0xFFFFFFFF),
  orange('暖橙', 0xFFEF4444),
  rose('玫红', 0xFFE11D48),
  amber('琥珀', 0xFFF97316),
  teal('青绿', 0xFF10B981),
  blue('海蓝', 0xFF2667FF),
  indigo('靛蓝', 0xFF1D4ED8),
  violet('蓝紫', 0xFF7C3AED);

  const ThemeColor(this._label, this.seed);
  final String _label;
  String get label => tr(_label);
  final int seed;

  static ThemeColor? byName(Object? name) =>
      values.where((color) => color.name == name).firstOrNull;
}
