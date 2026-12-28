import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../header_preferences.dart';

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

    final glassFill = (dark ? const Color(0xFF1A1E28) : Colors.white)
        .withValues(
          alpha: (clampedOpacity * (dark ? 0.78 : 0.84)).clamp(0.45, 0.92),
        );
    final rimColor = Colors.white.withValues(alpha: dark ? 0.14 : 0.75);
    final borderColor = (dark ? Colors.white : Colors.black).withValues(
      alpha: dark ? 0.10 : 0.06,
    );

    return ClipRSuperellipse(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: BackdropFilter(
        enabled: active,
        filter: ui.ImageFilter.blur(
          sigmaX: 22,
          sigmaY: 22,
          tileMode: ui.TileMode.clamp,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(
                  rimColor.withValues(alpha: dark ? 0.08 : 0.32),
                  glassFill,
                ),
                glassFill,
              ],
            ),
            border: Border(bottom: BorderSide(color: borderColor, width: 0.8)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.24 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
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
