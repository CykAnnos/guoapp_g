import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_language.dart';
import '../app_update.dart';
import '../core_bridge.dart';
import '../local_store.dart';
import 'app_scope.dart';
import 'modules/module_update_prompt.dart';
import 'theme/app_theme.dart';
import 'widgets/focus_ring.dart';
import 'widgets/top_glass_toast.dart';

var _backgroundStarted = false;
var _checked = false;
const _manualCooldown = Duration(seconds: 30);
DateTime? _lastManualCheck;
AppUpdate? _lastManualUpdate;

enum _UpdateChoice { mute, skip, dismiss, download, mirrorDownload }

void startBackgroundStartupTasks(BuildContext context, LocalStore store) {
  final repository = AppScope.of(context).repository;
  repository.bundledUpdates.start();
  if (_backgroundStarted) return;
  _backgroundStarted = true;
  if (store.shareUsage) {
    unawaited(
      currentAppVersion()
          .then((current) => repository.reportUsage(current))
          .catchError((_) {}),
    );
  }
}

Future<void> runStartupChecks(
  BuildContext context,
  LocalStore store, {
  bool checkModules = true,
}) async {
  startBackgroundStartupTasks(context, store);
  await _checkAppUpdateAtStartup(context, store);
  if (checkModules && context.mounted) {
    await checkModuleUpdatesAtStartup(context, store);
  }
}

Future<void> _checkAppUpdateAtStartup(
  BuildContext context,
  LocalStore store,
) async {
  if (_checked) return;
  _checked = true;
  final repository = AppScope.of(context).repository;
  final String current;
  final AppUpdate update;
  try {
    current = await currentAppVersion();
    if (!store.checkUpdates) return;
    final latest = await repository.checkUpdate(current);
    if (latest == null) return;
    update = latest;
  } catch (_) {
    return;
  }
  if (update.version == store.ignoredUpdate || !context.mounted) return;
  final choice = await _askUpdate(context, current, update, manual: false);
  switch (choice) {
    case _UpdateChoice.mute:
      await store.setCheckUpdates(false);
    case _UpdateChoice.skip:
      await store.setIgnoredUpdate(update.version);
    case _UpdateChoice.download:
      if (context.mounted) await _openRelease(context, update.url);
    case _UpdateChoice.mirrorDownload:
      if (context.mounted) await _openMirrorDownload(context, update);
    case _UpdateChoice.dismiss || null:
      return;
  }
}

Future<void> checkUpdateManually(BuildContext context) async {
  final repository = AppScope.of(context).repository;
  final overlay =
      Navigator.maybeOf(context, rootNavigator: true)?.overlay ??
      Overlay.maybeOf(context, rootOverlay: true);
  final String current;
  final AppUpdate? update;
  try {
    current = await currentAppVersion();
    final last = _lastManualCheck;
    if (last != null && DateTime.now().difference(last) < _manualCooldown) {
      update = _lastManualUpdate;
    } else {
      update = await repository.checkUpdate(current);
      _lastManualCheck = DateTime.now();
      _lastManualUpdate = update;
    }
  } catch (failure) {
    final msg = switch (failure) {
      AppFailure() when failure.rawMessage.startsWith('检查更新失败：') =>
        failure.message,
      AppFailure() => tr('检查更新失败：{0}', [failure]),
      _ => tr('检查更新失败，请稍后再试'),
    };
    if (overlay != null) {
      showTopGlassToastOnOverlay(
        overlay,
        msg,
        icon: Icons.error_outline_rounded,
      );
    }
    return;
  }
  if (update == null) {
    if (overlay != null) {
      showTopGlassToastOnOverlay(
        overlay,
        tr('已是最新版本'),
        icon: Icons.check_circle_rounded,
        iconColor: const Color(0xFF34C759),
      );
    }
    return;
  }
  if (!context.mounted) return;
  final choice = await _askUpdate(context, current, update, manual: true);
  if (!context.mounted) return;
  if (choice == _UpdateChoice.mirrorDownload) {
    await _openMirrorDownload(context, update);
  } else if (choice == _UpdateChoice.download) {
    await _openRelease(context, update.url);
  }
}

Future<_UpdateChoice?> _askUpdate(
  BuildContext context,
  String current,
  AppUpdate update, {
  required bool manual,
}) {
  final hasDirect = update.downloadUrl.isNotEmpty;
  final notes = update.notes.trim();
  return showDialog<_UpdateChoice>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final colors = theme.colorScheme;
      return AlertDialog(
        shape: smoothShape(AppRadius.card),
        title: Row(
          spacing: 8,
          children: [
            Icon(Icons.system_update_rounded, color: colors.primary),
            Expanded(child: Text(tr('发现新版本 {0}', [update.version]))),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                manual
                    ? tr('当前版本 {0}。', [current])
                    : tr('当前版本 {0}。选「不再提醒」后可在设置 › 关于中重新打开检查更新。', [current]),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (notes.isNotEmpty)
                Container(
                  constraints: const BoxConstraints(maxHeight: 220),
                  padding: const EdgeInsets.all(14),
                  decoration: ShapeDecoration(
                    color: colors.surfaceContainerHighest.withValues(
                      alpha: 0.55,
                    ),
                    shape: smoothShape(14),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          '更新日志',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          notes,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurface.withValues(alpha: 0.88),
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          for (final (choice, label) in [
            if (!manual) (_UpdateChoice.mute, tr('不再提醒')),
            if (!manual) (_UpdateChoice.skip, tr('忽略此版本')),
            (_UpdateChoice.dismiss, tr('稍后')),
            if (hasDirect) (_UpdateChoice.download, tr('转到 GitHub')),
          ])
            FocusRing(
              child: TextButton(
                onPressed: () => Navigator.pop(dialogContext, choice),
                child: Text(label),
              ),
            ),
          FocusRing(
            child: FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(
                dialogContext,
                hasDirect
                    ? _UpdateChoice.mirrorDownload
                    : _UpdateChoice.download,
              ),
              child: Text(hasDirect ? tr('立即加速下载') : tr('前往更新')),
            ),
          ),
        ],
      );
    },
  );
}

Future<void> _openMirrorDownload(BuildContext context, AppUpdate update) async {
  final repository = AppScope.of(context).repository;
  final overlay =
      Navigator.maybeOf(context, rootNavigator: true)?.overlay ??
      Overlay.maybeOf(context, rootOverlay: true);
  if (overlay != null) {
    showTopGlassToastOnOverlay(
      overlay,
      tr('正在选择可用镜像…'),
      icon: Icons.cloud_download_rounded,
    );
  }
  try {
    final resolved = await repository.resolveUpdateDownload(update.downloadUrl);
    if (!context.mounted) return;
    hideTopGlassToast();
    await _openRelease(context, resolved);
  } catch (_) {
    if (!context.mounted) return;
    if (overlay != null) {
      showTopGlassToastOnOverlay(
        overlay,
        tr('镜像暂不可用，已改为打开 GitHub 发布页'),
        icon: Icons.open_in_new_rounded,
      );
    }
    await _openRelease(context, update.url);
  }
}

Future<void> _openRelease(BuildContext context, String url) async {
  final opened = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) {
    showTopGlassToast(context, tr('无法打开浏览器，链接已复制'), icon: Icons.link_rounded);
  }
}
