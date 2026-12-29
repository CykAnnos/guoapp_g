import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../header_preferences.dart';
import '../theme/app_theme.dart';
import 'motion/motion_widgets.dart';

class FrostedPageHeader extends StatelessWidget {
  const FrostedPageHeader({
    super.key,
    required this.child,
    this.topInset = 0,
    this.opacity = headerDefaultOpacity,
    this.feather = 22.0,
  });

  final Widget child;
  final double topInset;
  final double opacity;
  final double feather;

  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final active = TickerMode.valuesOf(context).enabled;
    final clampedOpacity = opacity.clamp(headerOpacityMin, headerOpacityMax);

    if (contrast) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(bottom: BorderSide(color: colors.onSurface, width: 1)),
        ),
        child: Padding(
          padding: EdgeInsets.only(top: topInset),
          child: child,
        ),
      );
    }

    final topAlpha = (clampedOpacity * (dark ? 0.68 : 0.72)).clamp(0.38, 0.78);
    final bottomAlpha = (clampedOpacity * (dark ? 0.48 : 0.54)).clamp(
      0.28,
      0.64,
    );
    final base = dark ? const Color(0xFF141720) : const Color(0xFFFAFBFD);
    final rimColor = (dark ? Colors.white : Colors.black).withValues(
      alpha: dark ? 0.09 : 0.06,
    );

    return ClipRect(
      child: BackdropFilter(
        enabled: active,
        filter: ui.ImageFilter.blur(
          sigmaX: 28,
          sigmaY: 28,
          tileMode: ui.TileMode.clamp,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                base.withValues(alpha: topAlpha),
                base.withValues(alpha: bottomAlpha),
              ],
            ),
            border: Border(bottom: BorderSide(color: rimColor, width: 0.6)),
          ),
          child: Padding(
            padding: EdgeInsets.only(top: topInset),
            child: child,
          ),
        ),
      ),
    );
  }
}

class GlassCircleButton extends StatefulWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 40,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  @override
  State<GlassCircleButton> createState() => _GlassCircleButtonState();
}

class _GlassCircleButtonState extends State<GlassCircleButton> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final enabled = widget.onPressed != null;
    final fill = (dark ? Colors.white : Colors.white).withValues(
      alpha: dark ? (_pressed ? 0.16 : 0.10) : (_pressed ? 0.88 : 0.72),
    );
    final rim = (dark ? Colors.white : Colors.white).withValues(
      alpha: dark ? 0.22 : 0.92,
    );
    final outerBorder = (dark ? Colors.white : Colors.black).withValues(
      alpha: dark ? 0.14 : 0.08,
    );
    Widget button = SpringScale(
      scale: _pressed ? 0.90 : 1.0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed?.call();
              }
            : null,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.28 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.alphaBlend(
                        rim.withValues(alpha: dark ? 0.12 : 0.45),
                        fill,
                      ),
                      fill,
                    ],
                  ),
                  border: Border.all(color: outerBorder, width: 0.9),
                ),
                child: Icon(
                  widget.icon,
                  size: 20,
                  color: enabled
                      ? colors.onSurface.withValues(alpha: 0.88)
                      : colors.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.tooltip case final tip?) {
      button = Tooltip(message: tip, child: button);
    }
    return button;
  }
}

class GlassPillButton extends StatefulWidget {
  const GlassPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.accent = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool accent;

  @override
  State<GlassPillButton> createState() => _GlassPillButtonState();
}

class _GlassPillButtonState extends State<GlassPillButton> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final enabled = widget.onPressed != null;
    final fill = widget.accent
        ? colors.primary.withValues(alpha: dark ? 0.24 : 0.14)
        : (dark ? Colors.white : Colors.white).withValues(
            alpha: dark ? (_pressed ? 0.16 : 0.10) : (_pressed ? 0.90 : 0.72),
          );
    final border = widget.accent
        ? colors.primary.withValues(alpha: dark ? 0.36 : 0.24)
        : (dark ? Colors.white : Colors.black).withValues(
            alpha: dark ? 0.14 : 0.08,
          );
    final fg = !enabled
        ? colors.onSurfaceVariant.withValues(alpha: 0.42)
        : widget.accent
        ? colors.primary
        : colors.onSurface.withValues(alpha: 0.88);
    return SpringScale(
      scale: _pressed ? 0.93 : 1.0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed?.call();
              }
            : null,
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(18),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              height: 34,
              padding: EdgeInsets.symmetric(
                horizontal: widget.icon != null ? 11 : 13,
              ),
              decoration: ShapeDecoration(
                color: fill,
                shape: smoothShape(
                  18,
                  side: BorderSide(color: border, width: 0.8),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  if (widget.icon case final icon?)
                    Icon(icon, size: 15, color: fg),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: fg,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
