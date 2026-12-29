import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../theme/motion.dart';

enum PlaybackTransitionStyle { cinema, dock }

class PlaybackTransitionScope extends InheritedWidget {
  const PlaybackTransitionScope({
    super.key,
    required this.animation,
    required this.style,
    required this.instant,
    required super.child,
  });

  static Curve get curve => Motion.springFluid;

  final Animation<double> animation;
  final PlaybackTransitionStyle style;
  final bool instant;

  static PlaybackTransitionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlaybackTransitionScope>();

  static double progressOf(Animation<double> animation) {
    final raw = animation.value.clamp(0.0, 1.0);
    if (animation.status == AnimationStatus.reverse ||
        animation.status == AnimationStatus.dismissed) {
      return 1.0 - curve.transform(1.0 - raw);
    }
    return curve.transform(raw);
  }

  @override
  bool updateShouldNotify(PlaybackTransitionScope oldWidget) =>
      animation != oldWidget.animation ||
      style != oldWidget.style ||
      instant != oldWidget.instant;
}

PlaybackPageRoute<T> buildPlaybackRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  PlaybackTransitionStyle style = PlaybackTransitionStyle.cinema,
  Rect? originRect,
}) {
  final dock = style == PlaybackTransitionStyle.dock;
  return PlaybackPageRoute<T>(
    builder: builder,
    style: style,
    originRect: originRect,
    openDuration: Motion.of(context, Duration(milliseconds: dock ? 380 : 440)),
    closeDuration: Motion.of(context, Duration(milliseconds: dock ? 280 : 340)),
  );
}

class PlaybackPageRoute<T> extends PageRoute<T> {
  PlaybackPageRoute({
    required this.builder,
    required this.openDuration,
    required this.closeDuration,
    this.style = PlaybackTransitionStyle.cinema,
    this.originRect,
  });

  final WidgetBuilder builder;
  final Duration openDuration;
  final Duration closeDuration;
  final PlaybackTransitionStyle style;
  final Rect? originRect;

  double _lastT = 0;
  double _lastOpacity = 0;
  double? _closeStartRaw;
  double _closeStartT = 1;
  double _closeStartOpacity = 1;

  bool get _instant =>
      openDuration == Duration.zero && closeDuration == Duration.zero;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => openDuration;

  @override
  Duration get reverseTransitionDuration => closeDuration;

  @override
  void install() {
    super.install();
    controller?.addStatusListener(_handleStatus);
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _closeStartRaw = null;
    }
  }

  @override
  void dispose() {
    controller?.removeStatusListener(_handleStatus);
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => PlaybackTransitionScope(
    animation: controller ?? animation,
    style: style,
    instant: _instant,
    child: Builder(builder: builder),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (_instant) return child;
    final anim = controller ?? animation;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dock = style == PlaybackTransitionStyle.dock;
    final maxScrim = dark ? 0.65 : 0.42;
    final alignment = dock
        ? const Alignment(0, 0.25)
        : const Alignment(0, -0.06);

    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, page) {
        final raw = anim.value.clamp(0.0, 1.0);
        final closing =
            anim.status == AnimationStatus.reverse ||
            anim.status == AnimationStatus.dismissed;
        final settled = !closing && raw >= 1.0;

        final double t;
        final double pageOpacity;
        final double scrimT;

        if (settled) {
          _lastT = 1;
          _lastOpacity = 1;
          _closeStartRaw = null;
          t = 1;
          pageOpacity = 1;
          scrimT = 0;
        } else if (!closing) {
          _closeStartRaw = null;
          t = PlaybackTransitionScope.curve.transform(raw);
          pageOpacity = Curves.easeOutCubic.transform(
            (raw / 0.52).clamp(0.0, 1.0),
          );
          scrimT = Curves.easeOutCubic.transform((raw / 0.44).clamp(0.0, 1.0));
          _lastT = t;
          _lastOpacity = pageOpacity;
        } else {
          if (_closeStartRaw == null) {
            _closeStartRaw = raw;
            _closeStartT = raw >= 1.0 ? 1.0 : _lastT;
            _closeStartOpacity = raw >= 1.0 ? 1.0 : _lastOpacity;
          }
          final p = _closeStartRaw! > 0
              ? (raw / _closeStartRaw!).clamp(0.0, 1.0)
              : 0.0;
          t =
              _closeStartT *
              (1.0 - PlaybackTransitionScope.curve.transform(1.0 - p));
          pageOpacity =
              _closeStartOpacity *
              Curves.easeOutCubic.transform(
                ((p - 0.08) / 0.92).clamp(0.0, 1.0),
              );
          scrimT = Curves.easeOutCubic.transform(p);
        }

        final active = !settled;
        final scrimColor = active && scrimT > 0.002
            ? Colors.black.withValues(alpha: maxScrim * scrimT)
            : Colors.transparent;

        if (active && originRect != null) {
          final size = MediaQuery.sizeOf(context);
          final fullRect = Offset.zero & size;
          final clampedT = t.clamp(0.0, 1.04);
          final rect = Rect.lerp(originRect, fullRect, clampedT)!;
          final radius = lerpDouble(24.0, 0.0, t.clamp(0.0, 1.0))!;
          final scale = lerpDouble(0.92, 1.0, t.clamp(0.0, 1.0))!;
          final originAlign = Alignment(
            (originRect!.center.dx / size.width) * 2 - 1,
            (originRect!.center.dy / size.height) * 2 - 1,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(child: ColoredBox(color: scrimColor)),
              ExcludeFocus(
                excluding: closing,
                child: IgnorePointer(
                  ignoring: closing,
                  child: Opacity(
                    opacity: pageOpacity.clamp(0.0, 1.0),
                    child: ClipPath(
                      clipper: _RectRevealClipper(rect: rect, radius: radius),
                      child: Transform.scale(
                        scale: scale,
                        alignment: originAlign,
                        child: page,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final scale = active
            ? lerpDouble(dock ? 0.94 : (closing ? 0.90 : 0.88), 1.0, t)!
            : 1.0;
        final dy = active
            ? (dock ? (closing ? 34.0 : 42.0) : (closing ? 28.0 : 38.0)) *
                  (1.0 - t)
            : 0.0;
        final radius = active ? (dock ? 28.0 : 32.0) * (1.0 - t) : 0.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(child: ColoredBox(color: scrimColor)),
            ExcludeFocus(
              excluding: closing,
              child: IgnorePointer(
                ignoring: closing,
                child: Opacity(
                  opacity: pageOpacity.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, dy),
                    child: Transform.scale(
                      scale: scale,
                      alignment: alignment,
                      child: ClipRSuperellipse(
                        borderRadius: BorderRadius.circular(radius),
                        clipBehavior: active ? Clip.antiAlias : Clip.none,
                        child: page,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RectRevealClipper extends CustomClipper<Path> {
  const _RectRevealClipper({required this.rect, required this.radius});

  final Rect rect;
  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius.clamp(0.0, 48.0))),
    );

  @override
  bool shouldReclip(_RectRevealClipper oldClipper) =>
      oldClipper.rect != rect || oldClipper.radius != radius;
}
