import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../app_scope.dart';

abstract final class MotionOrigin {
  static Rect? _pending;

  static void primeFrom(BuildContext context) {
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return;
    final rect = MatrixUtils.transformRect(
      ro.getTransformTo(null),
      Offset.zero & ro.size,
    );
    if (rect.isEmpty) return;
    _pending = rect;
    scheduleMicrotask(() {
      if (identical(_pending, rect)) _pending = null;
    });
  }

  static Rect? take() {
    final rect = _pending;
    _pending = null;
    return rect;
  }
}

class SpringCurve extends Curve {
  SpringCurve({required this.spring, this.durationSeconds = 0.45})
    : _simulation = SpringSimulation(spring, 0, 1, 0),
      _end = SpringSimulation(spring, 0, 1, 0).x(durationSeconds);

  final SpringDescription spring;
  final double durationSeconds;
  final SpringSimulation _simulation;
  final double _end;

  @override
  double transformInternal(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    final raw = _simulation.x(t * durationSeconds);
    if ((_end - 1).abs() < 1e-4) return raw;
    return raw + (1 - _end) * t * t;
  }
}

abstract final class Motion {
  static const short = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const long = Duration(milliseconds: 360);
  static const pageOpen = Duration(milliseconds: 420);
  static const pageClose = Duration(milliseconds: 340);

  static final fluidSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 320,
    ratio: 0.94,
  );
  static final snappySpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 520,
    ratio: 0.78,
  );
  static final gentleSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 260,
    ratio: 0.96,
  );

  static final Curve springFluid = SpringCurve(
    spring: fluidSpring,
    durationSeconds: 0.44,
  );
  static final Curve springBouncy = SpringCurve(
    spring: snappySpring,
    durationSeconds: 0.36,
  );
  static final Curve springGentle = SpringCurve(
    spring: gentleSpring,
    durationSeconds: 0.48,
  );

  static final Curve enter = springFluid;
  static const exit = Cubic(0.32, 0.0, 0.67, 0.0);
  static final Curve standard = springGentle;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration of(BuildContext context, Duration duration) {
    if (reduced(context)) return Duration.zero;
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    if (scope?.television ?? false) {
      return duration > short ? short : duration;
    }
    return duration;
  }
}

class SecondaryPageRoute<T> extends MaterialPageRoute<T> {
  SecondaryPageRoute({required super.builder, super.settings, Rect? originRect})
    : originRect = originRect ?? MotionOrigin.take();

  final Rect? originRect;
  bool skipExit = false;

  Duration _duration(Duration duration) {
    final context = navigator?.context;
    if (context == null) return duration;
    return Motion.of(context, duration);
  }

  @override
  Duration get transitionDuration => _duration(Motion.pageOpen);

  @override
  Duration get reverseTransitionDuration =>
      skipExit ? Duration.zero : _duration(Motion.pageClose);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final origin = originRect;
    if (origin == null || Motion.reduced(context)) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    final size = MediaQuery.sizeOf(context);
    if (size.isEmpty) return child;
    final full = Offset.zero & size;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final maxScrim = dark ? 0.32 : 0.16;

    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, content) {
        final rawIn = animation.value.clamp(0.0, 1.0);
        final rawOut = secondaryAnimation.value.clamp(0.0, 1.0);
        final inActive = rawIn > 0.0 && rawIn < 1.0;
        final outActive = rawOut > 0.0;
        if (!inActive && !outActive) return content!;

        var current = content!;
        if (inActive) {
          final t = Motion.springFluid.transform(rawIn);
          final rect = Rect.lerp(origin, full, t)!;
          final radius = (22.0 * (1.0 - t)).clamp(0.0, 22.0);
          final opacity = Curves.easeOut.transform(
            (rawIn / 0.28).clamp(0.0, 1.0),
          );
          final scrimAlpha = (maxScrim * t).clamp(0.0, maxScrim);
          current = Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: scrimAlpha),
                ),
              ),
              Positioned(
                left: rect.left,
                top: rect.top,
                width: rect.width,
                height: rect.height,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(radius),
                    ),
                    shadows: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: (dark ? 0.42 : 0.20) * (1.0 - t * 0.5),
                        ),
                        blurRadius: 28 * (1.0 - t * 0.3),
                        offset: Offset(0, 10 * (1.0 - t)),
                      ),
                    ],
                  ),
                  child: ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(radius),
                    clipBehavior: radius > 0.5 ? Clip.antiAlias : Clip.none,
                    child: Opacity(
                      opacity: opacity,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: full.width,
                          height: full.height,
                          child: current,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        if (outActive) {
          final tOut = Motion.springFluid.transform(rawOut);
          final scale = lerpDouble(1.0, 0.955, tOut)!;
          final dx = -0.22 * tOut;
          final radius = (20.0 * tOut).clamp(0.0, 20.0);
          final scrimAlpha = (maxScrim * 0.7 * tOut).clamp(0.0, maxScrim);
          current = FractionalTranslation(
            translation: Offset(dx, 0),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.center,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: radius > 0.5 ? Clip.antiAlias : Clip.none,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    current,
                    if (scrimAlpha > 0.002)
                      IgnorePointer(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: scrimAlpha),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        return current;
      },
    );
  }
}

const pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: ColorOsPageTransitionsBuilder(),
    TargetPlatform.iOS: ColorOsPageTransitionsBuilder(),
    TargetPlatform.macOS: ColorOsPageTransitionsBuilder(),
    TargetPlatform.windows: ColorOsPageTransitionsBuilder(),
    TargetPlatform.linux: ColorOsPageTransitionsBuilder(),
    TargetPlatform.fuchsia: ColorOsPageTransitionsBuilder(),
  },
);

class ColorOsPageTransitionsBuilder extends PageTransitionsBuilder {
  const ColorOsPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Motion.pageOpen;

  @override
  Duration get reverseTransitionDuration => Motion.pageClose;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (Motion.reduced(context)) return child;
    final form = AppScope.formFactorOf(context);
    final compact = form == FormFactor.phone || form == FormFactor.pad;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enterSlide = compact ? 1.0 : 0.32;
    final exitSlide = compact ? -0.24 : -0.08;
    final exitScale = compact ? 0.955 : 0.975;
    final maxRadius = compact ? 24.0 : 16.0;
    final maxScrim = dark ? 0.28 : 0.14;

    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, content) {
        final rawIn = animation.value.clamp(0.0, 1.0);
        final rawOut = secondaryAnimation.value.clamp(0.0, 1.0);
        final inActive = rawIn > 0.0 && rawIn < 1.0;
        final outActive = rawOut > 0.0;
        if (!inActive && !outActive) return content!;

        final tIn = rawIn >= 1.0 ? 1.0 : Motion.springFluid.transform(rawIn);
        final tOut = rawOut <= 0.0 ? 0.0 : Motion.springFluid.transform(rawOut);

        var current = content!;
        if (inActive) {
          final radius = (maxRadius * (1.0 - tIn)).clamp(0.0, maxRadius);
          final dx = enterSlide * (1.0 - tIn);
          final shadowAlpha = ((dark ? 0.45 : 0.18) * (1.0 - tIn * 0.6)).clamp(
            0.0,
            0.5,
          );
          final pageOpacity = compact
              ? 1.0
              : Curves.easeOut.transform((rawIn / 0.35).clamp(0.0, 1.0));
          current = FractionalTranslation(
            translation: Offset(dx, 0),
            child: Opacity(
              opacity: pageOpacity,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radius),
                  ),
                  shadows: [
                    if (shadowAlpha > 0.005)
                      BoxShadow(
                        color: Colors.black.withValues(alpha: shadowAlpha),
                        blurRadius: 24,
                        offset: const Offset(-6, 0),
                      ),
                  ],
                ),
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(radius),
                  clipBehavior: radius > 0.5 ? Clip.antiAlias : Clip.none,
                  child: current,
                ),
              ),
            ),
          );
        }

        if (outActive) {
          final scale = lerpDouble(1.0, exitScale, tOut)!;
          final dx = exitSlide * tOut;
          final radius = (maxRadius * 0.72 * tOut).clamp(0.0, maxRadius);
          final scrimAlpha = (maxScrim * tOut).clamp(0.0, maxScrim);
          current = FractionalTranslation(
            translation: Offset(dx, 0),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.center,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: radius > 0.5 ? Clip.antiAlias : Clip.none,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    current,
                    if (scrimAlpha > 0.002)
                      IgnorePointer(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: scrimAlpha),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        return current;
      },
    );
  }
}
