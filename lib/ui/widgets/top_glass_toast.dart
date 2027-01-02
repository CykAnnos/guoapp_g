import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../app_device.dart';
import '../theme/motion.dart';

_ActiveTopToast? _activeTopToast;

class _ActiveTopToast {
  _ActiveTopToast(this.entry, this.dismiss);
  final OverlayEntry entry;
  final VoidCallback dismiss;
}

/// Shows a liquid-glass floating toast anchored to the top safe area on the
/// root [Overlay]. Auto-dismisses cleanly after [duration] (default 3s) even
/// if the originating route is popped immediately.
void showTopGlassToast(
  BuildContext context,
  String message, {
  IconData? icon,
  Color? iconColor,
  Duration duration = const Duration(seconds: 3),
  OverlayState? overlay,
}) {
  final target =
      overlay ??
      Navigator.maybeOf(context, rootNavigator: true)?.overlay ??
      Overlay.maybeOf(context, rootOverlay: true);
  if (target == null || !target.mounted) return;
  showTopGlassToastOnOverlay(
    target,
    message,
    icon: icon,
    iconColor: iconColor,
    duration: duration,
  );
}

void showTopGlassToastOnOverlay(
  OverlayState overlay,
  String message, {
  IconData? icon,
  Color? iconColor,
  Duration duration = const Duration(seconds: 3),
}) {
  if (!overlay.mounted) return;
  _activeTopToast?.dismiss();
  _activeTopToast = null;

  late OverlayEntry entry;
  final key = GlobalKey<_TopGlassToastViewState>();
  var removed = false;

  void removeNow() {
    if (removed) return;
    removed = true;
    if (entry.mounted) entry.remove();
    if (_activeTopToast?.entry == entry) {
      _activeTopToast = null;
    }
  }

  entry = OverlayEntry(
    builder: (context) => _TopGlassToastView(
      key: key,
      message: message,
      icon: icon,
      iconColor: iconColor,
      duration: duration,
      onDismissed: removeNow,
    ),
  );

  _activeTopToast = _ActiveTopToast(entry, () {
    final state = key.currentState;
    if (state != null && state.mounted) {
      state.dismissImmediately();
    } else {
      removeNow();
    }
  });

  overlay.insert(entry);
}

void hideTopGlassToast() {
  _activeTopToast?.dismiss();
  _activeTopToast = null;
}

class _TopGlassToastView extends StatefulWidget {
  const _TopGlassToastView({
    super.key,
    required this.message,
    required this.duration,
    required this.onDismissed,
    this.icon,
    this.iconColor,
  });

  final String message;
  final IconData? icon;
  final Color? iconColor;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_TopGlassToastView> createState() => _TopGlassToastViewState();
}

class _TopGlassToastViewState extends State<_TopGlassToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    reverseDuration: const Duration(milliseconds: 220),
  );
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.forward());
    _timer = Timer(widget.duration, _close);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void dismissImmediately() {
    _timer?.cancel();
    widget.onDismissed();
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    unawaited(
      _controller.reverse().whenComplete(() {
        widget.onDismissed();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final topPadding = MediaQuery.paddingOf(context).top;

    final slideAnim = CurvedAnimation(
      parent: _controller,
      curve: Motion.springFluid,
      reverseCurve: Curves.easeInCubic,
    );
    final fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    final glassFill = dark ? const Color(0xCC1E2028) : const Color(0xD9FFFFFF);
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.08);
    final textColor = dark ? Colors.white : const Color(0xFF1A1C22);

    return Positioned(
      top: topPadding + 12,
      left: 20,
      right: 20,
      child: IgnorePointer(
        ignoring: true,
        child: Align(
          alignment: Alignment.topCenter,
          child: FadeTransition(
            opacity: fadeAnim,
            child: AnimatedBuilder(
              animation: slideAnim,
              builder: (context, child) {
                final t = slideAnim.value;
                return Transform.translate(
                  offset: Offset(0, (1 - t) * -28),
                  child: Transform.scale(
                    scale: 0.94 + 0.06 * t.clamp(0.0, 1.04),
                    child: child,
                  ),
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: dark ? 0.36 : 0.12,
                        ),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(
                      AppDevice.windows11FluentMode ? 8 : 24,
                    ),
                    child: BackdropFilter(
                      enabled: !AppDevice.disableLiquidGlass,
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        decoration: ShapeDecoration(
                          color: glassFill,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(24),
                            side: BorderSide(color: borderColor, width: 0.8),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            if (widget.icon != null)
                              Icon(
                                widget.icon,
                                size: 18,
                                color: widget.iconColor ?? colors.primary,
                              ),
                            Flexible(
                              child: Text(
                                widget.message,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
