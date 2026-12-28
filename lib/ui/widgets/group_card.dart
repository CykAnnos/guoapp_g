import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import 'focus_ring.dart';

class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final desktop = AppScope.formFactorOf(context) == FormFactor.window;
    final dark = colors.brightness == Brightness.dark;
    final localTheme = desktop
        ? context.dependOnInheritedWidgetOfExactType<CardTheme>()?.data
        : null;
    final cardColor = !desktop
        ? colors.surfaceContainer
        : !dark
        ? Colors.white
        : colors.surface == Colors.black
        ? const Color(0xFF18181B)
        : Color.lerp(colors.surface, colors.surfaceContainer, .72)!;
    final side = desktop
        ? BorderSide(
            color: (dark ? Colors.white : Colors.black).withValues(alpha: .075),
          )
        : BorderSide.none;
    return Material(
      color: localTheme?.color ?? cardColor,
      shape:
          localTheme?.shape ??
          smoothShape(desktop ? AppRadius.control : AppRadius.card, side: side),
      clipBehavior: Clip.antiAlias,
      child: ListTileTheme.merge(
        titleTextStyle: Theme.of(context).textTheme.titleSmall,
        child: Column(children: children),
      ),
    );
  }
}

(Color, Color) _badgeGradient(IconData icon, ColorScheme colors) {
  if (icon == Icons.settings_outlined || icon == Icons.settings_rounded) {
    return (const Color(0xFFFF6B57), const Color(0xFFFF3B5C));
  }
  if (icon == Icons.palette_outlined || icon == Icons.palette_rounded) {
    return (const Color(0xFFFF7A45), const Color(0xFFFF4D6D));
  }
  if (icon == Icons.play_arrow_rounded || icon == Icons.download_rounded) {
    return (const Color(0xFF3B82F6), const Color(0xFF2563EB));
  }
  if (icon == Icons.extension_outlined ||
      icon == Icons.keyboard_outlined ||
      icon == Icons.keyboard_rounded) {
    return (const Color(0xFF8B5CF6), const Color(0xFF6366F1));
  }
  if (icon == Icons.subtitles_outlined ||
      icon == Icons.subtitles_rounded ||
      icon == Icons.shield_outlined ||
      icon == Icons.shield_rounded) {
    return (const Color(0xFF10B981), const Color(0xFF059669));
  }
  if (icon == Icons.language_rounded ||
      icon == Icons.info_outline_rounded ||
      icon == Icons.info_rounded) {
    return (const Color(0xFF0EA5E9), const Color(0xFF2563EB));
  }
  if (icon == Icons.storage_rounded) {
    return (const Color(0xFFF59E0B), const Color(0xFFEA580C));
  }
  if (icon == Icons.manage_accounts_outlined ||
      icon == Icons.manage_accounts_rounded) {
    return (const Color(0xFFEC4899), const Color(0xFFE11D48));
  }
  final palette = [
    (const Color(0xFF3B82F6), const Color(0xFF2563EB)),
    (const Color(0xFFFF5E62), const Color(0xFFFF3B5C)),
    (const Color(0xFF10B981), const Color(0xFF059669)),
    (const Color(0xFF8B5CF6), const Color(0xFF6366F1)),
    (const Color(0xFF0EA5E9), const Color(0xFF0284C7)),
    (const Color(0xFFF59E0B), const Color(0xFFEA580C)),
  ];
  return palette[icon.codePoint.abs() % palette.length];
}

Widget _tileIconBadge(
  IconData icon,
  ColorScheme colors, {
  required double size,
  required double iconSize,
  required double radius,
}) {
  final (start, end) = _badgeGradient(icon, colors);
  return Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [start, end],
      ),
      shape: smoothShape(radius),
      shadows: [
        BoxShadow(
          color: end.withValues(alpha: 0.24),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Icon(icon, size: iconSize, color: Colors.white),
  );
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.icon,
    this.value,
    this.trailing,
    this.onTap,
    this.enabled = true,
  });
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final IconData? icon;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    void handleTap() {
      MotionOrigin.primeFrom(context);
      onTap?.call();
    }

    if (AppScope.formFactorOf(context) == FormFactor.window) {
      return InkWell(
        onTap: enabled && onTap != null ? handleTap : null,
        splashFactory: NoSplash.splashFactory,
        overlayColor: AppTheme.overlay(colors.onSurface),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(
              spacing: 14,
              children: [
                if (icon != null)
                  _tileIconBadge(
                    icon!,
                    colors,
                    size: 34,
                    iconSize: 18,
                    radius: 10,
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: !enabled
                              ? colors.onSurfaceVariant
                              : titleColor,
                        ),
                      ),
                      if (subtitle case final subtitle?)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing case final trailing?)
                  trailing
                else if (value != null || onTap != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      if (value case final value?)
                        Text(
                          value,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13.5,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      if (onTap != null)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return TileFocus(
      builder: (focusNode) => ListTile(
        focusNode: focusNode,
        minTileHeight: subtitle == null ? 60 : 72,
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
        horizontalTitleGap: 14,
        leading: icon == null
            ? null
            : _tileIconBadge(
                icon!,
                colors,
                size: 38,
                iconSize: 20,
                radius: AppRadius.control,
              ),
        titleTextStyle:
            ListTileTheme.of(context).titleTextStyle ??
            theme.textTheme.titleSmall,
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing:
            trailing ??
            (value == null && onTap == null
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      if (value case final value?)
                        Text(
                          value,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      if (onTap != null)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.onSurfaceVariant,
                        ),
                    ],
                  )),
        onTap: enabled && onTap != null ? handleTap : null,
        enabled: enabled,
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 8, 0),
  });
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
          if (action != null)
            FocusRing(
              child: TextButton(onPressed: onAction, child: Text(action!)),
            ),
        ],
      ),
    ),
  );
}
