import 'dart:async';
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/cupertino.dart'
    show
        CupertinoActionSheet,
        CupertinoActionSheetAction,
        showCupertinoModalPopup;
import 'package:flutter/material.dart';

import '../../app_device.dart';
import '../../app_language.dart';
import '../../local_store.dart';
import '../../models.dart';
import '../app_scope.dart';
import '../detail/detail_page.dart';
import '../downloads/download_picker_page.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import 'cover_image.dart';
import 'focus_ring.dart';
import 'motion/motion_widgets.dart';

abstract final class DramaMenuOrigin {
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

Future<void> _toggle(BuildContext context, LocalStore store, Drama drama) =>
    store.toggleFavorite(drama).catchError((Object failure) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$failure')));
      }
    });

Future<void> quickFollow(
  BuildContext context,
  LocalStore store,
  Drama drama,
) async {
  unawaited(AppDevice.taptic('medium'));
  final origin = DramaMenuOrigin.take();
  final _DramaMenuAction? action;
  if (AppDevice.ios15NativeMode) {
    final followed = store.isFavorite(drama.id);
    action = await showCupertinoModalPopup<_DramaMenuAction>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(drama.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () =>
                Navigator.pop(sheetContext, _DramaMenuAction.openDetail),
            child: Text(tr('打开详情')),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: followed,
            onPressed: () =>
                Navigator.pop(sheetContext, _DramaMenuAction.toggleFollow),
            child: Text(followed ? tr('取消追剧') : tr('添加到追剧')),
          ),
          CupertinoActionSheetAction(
            onPressed: () =>
                Navigator.pop(sheetContext, _DramaMenuAction.download),
            child: Text(tr('下载视频')),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(sheetContext),
          child: Text(tr('取消')),
        ),
      ),
    );
  } else if (AppDevice.androidMaterialYouMode) {
    final followed = store.isFavorite(drama.id);
    action = await showModalBottomSheet<_DramaMenuAction>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text(
                    drama.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.info_outline_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                  title: Text(tr('打开详情')),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () =>
                      Navigator.pop(sheetContext, _DramaMenuAction.openDetail),
                ),
                ListTile(
                  leading: Icon(
                    followed
                        ? Icons.bookmark_remove_outlined
                        : Icons.bookmark_add_outlined,
                    color: followed ? colors.error : colors.primary,
                  ),
                  title: Text(
                    followed ? tr('取消追剧') : tr('添加到追剧'),
                    style: followed ? TextStyle(color: colors.error) : null,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () => Navigator.pop(
                    sheetContext,
                    _DramaMenuAction.toggleFollow,
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.download_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                  title: Text(tr('下载视频')),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () =>
                      Navigator.pop(sheetContext, _DramaMenuAction.download),
                ),
              ],
            ),
          ),
        );
      },
    );
  } else if (AppDevice.windows11FluentMode) {
    final followed = store.isFavorite(drama.id);
    final screenSize = MediaQuery.sizeOf(context);
    final anchor =
        origin?.center ?? Offset(screenSize.width / 2, screenSize.height / 2);
    final left = (anchor.dx - 110).clamp(
      12.0,
      (screenSize.width - 232).clamp(12.0, double.infinity),
    );
    final top = (anchor.dy - 20).clamp(
      12.0,
      (screenSize.height - 190).clamp(12.0, double.infinity),
    );
    action = await showGeneralDialog<_DramaMenuAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (dialogContext, _, _) {
        final dark = Theme.of(dialogContext).brightness == Brightness.dark;
        final bg = dark ? const Color(0xEE2C2C2C) : const Color(0xF5FCFCFC);
        final border = dark ? const Color(0xFF454545) : const Color(0xFFDCDCDC);
        final fg = dark ? Colors.white : const Color(0xFF1A1A1A);
        Widget item(
          IconData icon,
          String label,
          _DramaMenuAction value, {
          Color? color,
        }) => InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => Navigator.pop(dialogContext, value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              spacing: 10,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: color ?? fg.withValues(alpha: 0.85),
                ),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: color ?? fg,
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: 220,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Material(
                    color: bg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: border, width: 1),
                    ),
                    elevation: 12,
                    shadowColor: Colors.black.withValues(
                      alpha: dark ? 0.45 : 0.16,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          item(
                            Icons.open_in_new_rounded,
                            tr('打开详情'),
                            _DramaMenuAction.openDetail,
                          ),
                          item(
                            followed
                                ? Icons.bookmark_remove_outlined
                                : Icons.bookmark_add_outlined,
                            followed ? tr('取消追剧') : tr('添加到追剧'),
                            _DramaMenuAction.toggleFollow,
                            color: followed ? const Color(0xFFE81123) : null,
                          ),
                          Divider(
                            height: 9,
                            thickness: 1,
                            color: border.withValues(alpha: 0.65),
                          ),
                          item(
                            Icons.download_rounded,
                            tr('下载视频'),
                            _DramaMenuAction.download,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  } else {
    final screenSize = MediaQuery.sizeOf(context);
    final delta = origin == null || screenSize.isEmpty
        ? Offset.zero
        : origin.center - Offset(screenSize.width / 2, screenSize.height / 2);
    action = await showGeneralDialog<_DramaMenuAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.36),
      transitionDuration: Motion.of(context, Motion.long),
      pageBuilder: (dialogContext, _, _) =>
          _DramaContextMenu(drama: drama, followed: store.isFavorite(drama.id)),
      transitionBuilder: (dialogContext, animation, _, child) {
        final reverse = animation.status == AnimationStatus.reverse;
        final t = reverse
            ? Motion.springFluid.transform(animation.value)
            : Motion.springBouncy.transform(animation.value);
        final opacity = Curves.easeOut.transform(
          (animation.value / 0.55).clamp(0.0, 1.0),
        );
        final offset = Offset.lerp(
          delta * 0.72,
          Offset.zero,
          t.clamp(0.0, 1.05),
        )!;
        final scale = lerpDouble(0.56, 1.0, t)!;
        return BackdropFilter(
          enabled: !AppDevice.ios15NativeMode,
          filter: ImageFilter.blur(sigmaX: 16 * opacity, sigmaY: 16 * opacity),
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: offset,
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
    );
  }
  if (!context.mounted || action == null) return;
  switch (action) {
    case _DramaMenuAction.toggleFollow:
      final messenger = ScaffoldMessenger.of(context);
      final followed = store.isFavorite(drama.id);
      try {
        await store.toggleFavorite(drama);
      } catch (failure) {
        messenger.showSnackBar(SnackBar(content: Text('$failure')));
        return;
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            content: Text(
              followed
                  ? tr('已取消追剧「{0}」', [drama.title])
                  : tr('已追剧「{0}」', [drama.title]),
            ),
            action: SnackBarAction(
              label: tr('撤销'),
              onPressed: () => store
                  .toggleFavorite(drama)
                  .catchError(
                    (Object failure) => messenger.showSnackBar(
                      SnackBar(content: Text('$failure')),
                    ),
                  ),
            ),
          ),
        );
    case _DramaMenuAction.download:
      final repository = AppScope.of(context).repository;
      final messenger = ScaffoldMessenger.of(context);
      if (!repository.supportsDownloads || !store.canDownload) {
        messenger.showSnackBar(SnackBar(content: Text(tr('当前设备暂不支持下载'))));
        return;
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('正在获取剧集列表…'),
            duration: Duration(seconds: 2),
          ),
        );
      try {
        final detail = await repository.detail(drama);
        if (!context.mounted) return;
        messenger.hideCurrentSnackBar();
        if (detail.episodes.isEmpty) {
          messenger.showSnackBar(SnackBar(content: Text(tr('暂无可下载剧集'))));
          return;
        }
        await Navigator.of(context, rootNavigator: true).push<void>(
          MaterialPageRoute(
            builder: (_) => DownloadPickerPage(store: store, detail: detail),
          ),
        );
      } catch (failure) {
        if (!context.mounted) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('获取剧集失败：$failure')));
      }
    case _DramaMenuAction.openDetail:
      await openDramaDetail(context, store, drama);
  }
}

enum _DramaMenuAction { toggleFollow, download, openDetail }

class _DramaContextMenu extends StatelessWidget {
  const _DramaContextMenu({required this.drama, required this.followed});

  final Drama drama;
  final bool followed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final glassBg = (dark ? const Color(0xFF1F2430) : Colors.white).withValues(
      alpha: dark ? 0.86 : 0.92,
    );
    final glassBorder = (dark ? Colors.white : Colors.black).withValues(
      alpha: dark ? 0.12 : 0.08,
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: glassBg,
                shape: smoothShape(24, side: BorderSide(color: glassBorder)),
                clipBehavior: Clip.antiAlias,
                elevation: 10,
                shadowColor: Colors.black.withValues(alpha: 0.28),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    spacing: 14,
                    children: [
                      SizedBox(
                        width: 68,
                        height: 102,
                        child: DramaCover(
                          drama: drama,
                          radius: 14,
                          details: false,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Text(
                              drama.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium,
                            ),
                            if (drama.episodes > 0)
                              Text(
                                tr('{0}集', [drama.episodes]),
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Material(
                color: glassBg,
                shape: smoothShape(22, side: BorderSide(color: glassBorder)),
                clipBehavior: Clip.antiAlias,
                elevation: 10,
                shadowColor: Colors.black.withValues(alpha: 0.28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: Icon(
                        followed
                            ? Icons.bookmark_remove_rounded
                            : Icons.bookmark_add_rounded,
                        color: const Color(0xFFFF4D5E),
                      ),
                      title: Text(followed ? '取消收藏' : '添加收藏'),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(_DramaMenuAction.toggleFollow),
                    ),
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: glassBorder,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.download_rounded,
                        color: Color(0xFF10B981),
                      ),
                      title: const Text('下载视频'),
                      onTap: () =>
                          Navigator.of(context).pop(_DramaMenuAction.download),
                    ),
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: glassBorder,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.open_in_new_rounded,
                        color: Color(0xFF2B6BFF),
                      ),
                      title: const Text('打开详情'),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(_DramaMenuAction.openDetail),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FollowPill extends StatelessWidget {
  const FollowPill({
    super.key,
    required this.store,
    required this.drama,
    this.height = 40,
    this.radius,
    this.desktopToolbar = false,
    this.detail = false,
    this.onToggled,
    this.focusNode,
  });
  final LocalStore store;
  final Drama drama;
  final double height;
  final double? radius;
  final bool desktopToolbar;
  final bool detail;
  final VoidCallback? onToggled;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final followed = store.isFavorite(drama.id);
      final corner = radius ?? height / 2;
      final button = FilledButton.tonalIcon(
        key: const ValueKey('follow-toggle'),
        focusNode: focusNode,
        onPressed: () {
          _toggle(context, store, drama);
          onToggled?.call();
        },
        style: FilledButton.styleFrom(
          minimumSize: Size(0, height),
          visualDensity: desktopToolbar || detail
              ? VisualDensity.standard
              : null,
          backgroundColor: detail
              ? Theme.of(context).colorScheme.secondaryContainer
              : null,
          foregroundColor: detail
              ? Theme.of(context).colorScheme.onSecondaryContainer
              : null,
          tapTargetSize: desktopToolbar
              ? MaterialTapTargetSize.shrinkWrap
              : null,
          padding: EdgeInsets.fromLTRB(height / 4, 0, height * 0.35, 0),
          shape: smoothShape(corner),
          splashFactory: desktopToolbar ? NoSplash.splashFactory : null,
          iconSize: height * 0.45,
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: height >= 44 ? 15 : 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        icon: ToggleIconSwitcher(
          child: Icon(
            followed ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            key: ValueKey(followed),
          ),
        ),
        label: Stack(
          alignment: Alignment.center,
          children: [
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Text(tr('已追剧')),
            ),
            FadeSwitcher(
              duration: Motion.short,
              child: Text(
                followed ? tr('已追剧') : tr('追剧'),
                key: ValueKey(followed),
              ),
            ),
          ],
        ),
      );
      return desktopToolbar ? button : FocusRing(radius: corner, child: button);
    },
  );
}

class FollowIcon extends StatelessWidget {
  const FollowIcon({
    super.key,
    required this.store,
    required this.drama,
    required this.color,
    required this.activeColor,
    this.size = 24,
    this.extent = 48,
  });
  final LocalStore store;
  final Drama drama;
  final Color color;
  final Color activeColor;
  final double size;
  final double extent;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final followed = store.isFavorite(drama.id);
      return Semantics(
        label: followed ? tr('已追剧，轻点取消') : tr('追剧'),
        button: true,
        excludeSemantics: true,
        child: IconButton(
          key: const ValueKey('follow-toggle'),
          onPressed: () => _toggle(context, store, drama),
          style: IconButton.styleFrom(fixedSize: Size.square(extent)),
          icon: ToggleIconSwitcher(
            child: Icon(
              followed ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
              key: ValueKey(followed),
              size: size,
              color: followed ? activeColor : color,
            ),
          ),
        ),
      );
    },
  );
}
