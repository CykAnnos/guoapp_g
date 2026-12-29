import 'dart:async';
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../../app_language.dart';
import '../../local_store.dart';
import '../../models.dart';
import '../app_scope.dart';
import '../modules/modules_page.dart';
import '../search/search_page.dart';
import '../shell/app_shell.dart';
import '../theme/motion.dart';
import '../widgets/choice_panel.dart';

abstract final class SearchExpandOrigin {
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

class SearchExpandRoute<T> extends PageRoute<T> {
  SearchExpandRoute({
    required this.builder,
    required this.originRect,
    required this.openDuration,
    required this.closeDuration,
  });

  final WidgetBuilder builder;
  final Rect originRect;
  final Duration openDuration;
  final Duration closeDuration;

  @override
  bool get opaque => false;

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
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Builder(builder: builder);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (openDuration == Duration.zero && closeDuration == Duration.zero) {
      return child;
    }
    final size = MediaQuery.sizeOf(context);
    if (size.isEmpty) return child;
    final full = Offset.zero & size;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, content) {
        final raw = animation.value.clamp(0.0, 1.0);
        if (raw >= 1.0) return content!;
        final t = Motion.springFluid.transform(raw).clamp(0.0, 1.0);
        final rect = Rect.lerp(originRect, full, t)!;
        final radius = lerpDouble(
          originRect.shortestSide / 2,
          0.0,
          t,
        )!.clamp(0.0, 32.0);
        final contentOpacity = Curves.easeOut.transform(
          (raw / 0.36).clamp(0.0, 1.0),
        );
        final blurSigma = (14.0 * t).clamp(0.0, 14.0);
        final scrimAlpha = ((dark ? 0.32 : 0.14) * t).clamp(0.0, 0.4);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (blurSigma > 0.2)
              IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  ),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: scrimAlpha),
                  ),
                ),
              ),
            Positioned.fromRect(
              rect: rect,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: radius > 0.5 ? Clip.antiAlias : Clip.none,
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: full.width,
                  maxWidth: full.width,
                  minHeight: full.height,
                  maxHeight: full.height,
                  child: Opacity(opacity: contentOpacity, child: content),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Future<void> pickSource(BuildContext anchor, LocalStore store) async {
  final value = await showChoicePanel<String>(
    context: anchor,
    title: tr('全部站源'),
    options: [
      for (final source in store.sources) ChoiceOption(source.id, source.name),
    ],
    selected: store.source,
    grid: ChoiceGrid.sources,
    action: store.profile.admin
        ? (
            label: tr('管理站源'),
            icon: Icons.tune_rounded,
            onPressed: () =>
                openPage<void>(anchor, (_) => ModulesPage(store: store)),
          )
        : null,
  );
  if (value == null || value == store.source) return;
  try {
    await store.setSource(value);
  } catch (_) {
    if (!anchor.mounted) return;
    ScaffoldMessenger.maybeOf(
      anchor,
    )?.showSnackBar(SnackBar(content: Text(tr('未能切换站源，请重试'))));
  }
}

Future<void> openSearch(
  BuildContext context,
  LocalStore store,
  SourceSite source, {
  String query = '',
}) {
  final origin = SearchExpandOrigin.take();
  if (origin != null && !Motion.reduced(context)) {
    final form = AppScope.formFactorOf(context);
    return Navigator.of(
      context,
      rootNavigator: switch (form) {
        FormFactor.phone || FormFactor.television => true,
        FormFactor.pad || FormFactor.window => false,
      },
    ).push<void>(
      SearchExpandRoute<void>(
        originRect: origin,
        openDuration: Motion.of(context, Motion.pageOpen),
        closeDuration: Motion.of(context, Motion.pageClose),
        builder: (_) => SearchPage(store: store, source: source, query: query),
      ),
    );
  }
  return openPage<void>(
    context,
    (_) => SearchPage(store: store, source: source, query: query),
  );
}
