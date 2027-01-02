import 'package:flutter/material.dart';

import '../../app_device.dart';
import '../app_scope.dart';
import '../theme/app_theme.dart';
import 'focus_ring.dart';

class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final desktop = AppScope.formFactorOf(context) == FormFactor.window;
    final dark = colors.brightness == Brightness.dark;
    if (AppDevice.androidMaterialYouMode && !desktop) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: dark ? 0.35 : 0.55),
            width: 0.8,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ListTileTheme.merge(
            titleTextStyle: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w500,
              fontSize: 15.5,
              color: colors.onSurface,
            ),
            subtitleTextStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 0.8,
                      thickness: 0.8,
                      indent: 16,
                      endIndent: 16,
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      );
    }
    if (AppDevice.windows11FluentMode) {
      final winCard = dark ? const Color(0xFF2B2B2B) : Colors.white;
      final winBorder = dark
          ? const Color(0xFF3A3A3A)
          : const Color(0xFFE5E5E5);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: winCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: winBorder, width: 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: winBorder.withValues(alpha: 0.75),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      );
    }
    if (AppDevice.ios15NativeMode && !desktop) {
      final ios15Card = dark ? const Color(0xFF1C1C1E) : Colors.white;
      final ios15Sep = dark ? const Color(0xFF38383A) : const Color(0xFFC6C6C8);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: ios15Card,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: ListTileTheme.merge(
            titleTextStyle: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w500,
              fontSize: 15.5,
              color: dark ? Colors.white : const Color(0xFF000000),
            ),
            subtitleTextStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 12.5,
              color: const Color(0xFF8E8E93),
            ),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 0.5,
                      thickness: 0.5,
                      indent: 56,
                      endIndent: 0,
                      color: ios15Sep,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      );
    }
    final localTheme = desktop
        ? context.dependOnInheritedWidgetOfExactType<CardTheme>()?.data
        : null;
    final cardColor = !desktop
        ? colors.surfaceContainer.withValues(alpha: dark ? 0.72 : 0.78)
        : !dark
        ? Colors.white.withValues(alpha: 0.84)
        : colors.surface == Colors.black
        ? const Color(0xFF18181B)
        : Color.lerp(
            colors.surface,
            colors.surfaceContainer,
            .72,
          )!.withValues(alpha: 0.78);
    final side = BorderSide(
      color: (dark ? Colors.white : Colors.white).withValues(
        alpha: dark ? 0.13 : 0.72,
      ),
      width: 0.85,
    );
    final radius = desktop ? AppRadius.control : AppRadius.card;
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? [
              cardColor.withValues(alpha: 0.74),
              cardColor.withValues(alpha: 0.60),
            ]
          : [
              Colors.white.withValues(alpha: 0.82),
              cardColor.withValues(alpha: 0.72),
            ],
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: localTheme?.color == null ? gradient : null,
        color: localTheme?.color,
        shape: localTheme?.shape ?? smoothShape(radius, side: side),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.20 : 0.045),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: localTheme?.shape ?? smoothShape(radius, side: side),
        clipBehavior: Clip.antiAlias,
        child: ListTileTheme.merge(
          titleTextStyle: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.15,
            color: colors.onSurface.withValues(alpha: dark ? 0.94 : 0.90),
          ),
          subtitleTextStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant.withValues(
              alpha: dark ? 0.82 : 0.78,
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 0.6,
                    thickness: 0.6,
                    indent: desktop ? 64 : 60,
                    endIndent: 16,
                    color: (dark ? Colors.white : Colors.black).withValues(
                      alpha: dark ? 0.08 : 0.06,
                    ),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Color _badgeAccent(IconData icon, ColorScheme colors) {
  if (icon == Icons.settings_outlined ||
      icon == Icons.settings_rounded ||
      icon == Icons.palette_outlined ||
      icon == Icons.palette_rounded) {
    return const Color(0xFFEF4444);
  }
  if (icon == Icons.play_arrow_rounded ||
      icon == Icons.download_rounded ||
      icon == Icons.history_rounded ||
      icon == Icons.language_rounded ||
      icon == Icons.info_outline_rounded ||
      icon == Icons.info_rounded) {
    return const Color(0xFF2667FF);
  }
  if (icon == Icons.subtitles_outlined ||
      icon == Icons.subtitles_rounded ||
      icon == Icons.shield_outlined ||
      icon == Icons.shield_rounded) {
    return const Color(0xFF10B981);
  }
  if (icon == Icons.storage_rounded) {
    return const Color(0xFFF59E0B);
  }
  if (icon == Icons.extension_outlined ||
      icon == Icons.keyboard_outlined ||
      icon == Icons.keyboard_rounded ||
      icon == Icons.manage_accounts_outlined ||
      icon == Icons.manage_accounts_rounded) {
    return const Color(0xFF4F46E5);
  }
  return colors.primary;
}

Widget _tileIconBadge(
  IconData icon,
  ColorScheme colors, {
  required double size,
  required double iconSize,
  required double radius,
}) {
  final dark = colors.brightness == Brightness.dark;
  final accent = _badgeAccent(icon, colors);
  if (AppDevice.androidMaterialYouMode) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Icon(icon, size: 19, color: colors.onSecondaryContainer),
    );
  }
  if (AppDevice.windows11FluentMode) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: dark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, size: 18, color: colors.primary),
    );
  }
  if (AppDevice.ios15NativeMode) {
    return Container(
      width: 29,
      height: 29,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(icon, size: 17, color: Colors.white),
    );
  }
  final start = Color.lerp(accent, Colors.white, dark ? 0.14 : 0.18)!;
  final end = Color.lerp(accent, Colors.black, dark ? 0.16 : 0.08)!;
  return Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [start, end],
      ),
      shape: smoothShape(
        radius,
        side: BorderSide(
          color: Colors.white.withValues(alpha: dark ? 0.18 : 0.35),
          width: 0.7,
        ),
      ),
      shadows: [
        BoxShadow(
          color: accent.withValues(alpha: dark ? 0.30 : 0.26),
          blurRadius: 10,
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
    if (AppScope.formFactorOf(context) == FormFactor.window) {
      return InkWell(
        onTap: enabled ? onTap : null,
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
        onTap: onTap,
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
