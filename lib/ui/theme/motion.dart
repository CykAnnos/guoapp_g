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
  static const short = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const long = Duration(milliseconds: 360);
  static const pageOpen = Duration(milliseconds: 380);
  static const pageClose = Duration(milliseconds: 320);

  static final fluidSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 350,
    ratio: 0.96,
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
    durationSeconds: 0.40,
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
    final compact = form == FormFactor.phone || form == FormFactor.pad;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enterSlide = compact ? 1.0 : 0.24;
    final exitSlide = compact ? -0.28 : -0.07;
    final maxScrim = dark ? 0.28 : 0.12;
    final shadowPeak = dark ? 0.34 : 0.14;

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
          final tIn = Motion.springFluid.transform(rawIn).clamp(0.0, 1.0);
          final dx = enterSlide * (1.0 - tIn);
          final edgeAlpha = (shadowPeak * (1.0 - tIn * 0.45)).clamp(0.0, 0.5);
          if (!compact) {
            final opacity = Curves.easeOut.transform(
              (rawIn / 0.35).clamp(0.0, 1.0),
            );
            current = Opacity(opacity: opacity, child: current);
          }
          current = FractionalTranslation(
            translation: Offset(dx, 0),
            transformHitTests: false,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                if (edgeAlpha > 0.005)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: -16,
                    width: 16,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: edgeAlpha),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                current,
              ],
            ),
          );
        }

        if (outActive) {
          final tOut = Motion.springFluid.transform(rawOut).clamp(0.0, 1.0);
          final dx = exitSlide * tOut;
          final scrimAlpha = (maxScrim * tOut).clamp(0.0, maxScrim);
          current = FractionalTranslation(
            translation: Offset(dx, 0),
            transformHitTests: false,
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
          );
        }

        return current;
      },
    );
  }
}
