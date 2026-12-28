import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../app_scope.dart';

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
  static const short = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 280);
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
  SecondaryPageRoute({required super.builder, super.settings});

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
    final compact = form == FormFactor.phone;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enterSlide = compact ? 0.26 : 0.14;
    final exitSlide = compact ? -0.09 : -0.05;
    final enterScale = compact ? 0.965 : 0.982;
    final exitScale = compact ? 0.945 : 0.968;
    final maxRadius = compact ? 28.0 : 18.0;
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
          final opacity = Curves.easeOut.transform(
            (rawIn / 0.36).clamp(0.0, 1.0),
          );
          final radius = (maxRadius * (1.0 - tIn)).clamp(0.0, maxRadius);
          final scale = lerpDouble(enterScale, 1.0, tIn)!;
          final dx = enterSlide * (1.0 - tIn);
          current = FractionalTranslation(
            translation: Offset(dx, 0),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.centerRight,
              child: Opacity(
                opacity: opacity,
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
