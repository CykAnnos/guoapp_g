import 'package:flutter/material.dart';

import '../app_build.dart';
import '../app_language.dart';
import '../local_store.dart';
import 'app_scope.dart';
import 'theme/app_theme.dart';
import 'widgets/focus_ring.dart';

const termsVersion = 2;

List<({String title, String body})> get _sections => [
  (
    title: '一、软件性质与定位',
    body: '$appName 是一款面向个人自用、学习与技术研究的多端影视聚合播放器，免费开源，不收取任何费用，不提供任何付费会员或充值服务。',
  ),
  (
    title: '二、第三方站源与内容免责',
    body:
        '$appName 本身不存储、不上传、不分发任何视频或影视资源。所有片源均由内置模块、个人在线仓库或你通过「网址生成站源」等工具自行导入的第三方站点提供，内容版权归原权利人所有。第三方站点中的广告、外链、二维码、联系方式等信息均与本软件无关，请自行辨别真伪，切勿轻信任何充值、博彩、兼职或转账信息。',
  ),
  (
    title: '三、模块导入与内容分级',
    body:
        '你可通过专属在线仓库、网址生成器或本地安装包管理站源模块。自定义导入的外部模块未经第三方审核，请仅添加可信来源，并合理使用内容分级与安全过滤设置；因导入第三方模块产生的一切后果由使用者自行承担。',
  ),
  (
    title: '四、本地隐私与数据同步',
    body:
        '你的追剧收藏、观看记录、本地下载及设置偏好均优先保存在本设备本地。仅当你主动配置 WebDAV 网盘同步时，相关备份数据才会同步至你个人指定的网盘空间；应用内软件更新仅用于检测并获取你个人仓库的新版本安装包。',
  ),
  (
    title: '五、合规使用声明',
    body:
        '通过本应用浏览或缓存的内容仅供个人试看与学习交流，请支持正版影视作品，切勿将本应用用于任何违法或商业用途。本应用按「现状」提供，如不同意以上条款，请立即停止使用并卸载本应用。',
  ),
];

class TermsPage extends StatefulWidget {
  const TermsPage({super.key, required this.store});
  final LocalStore store;

  @override
  State<TermsPage> createState() => _TermsPageState();
}

class _TermsPageState extends State<TermsPage> {
  var _busy = false;

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await widget.store.setAcceptedTerms(termsVersion);
    } catch (failure) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('保存失败：{0}', [failure]))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final television = AppScope.of(context).television;
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      height: 1.7,
      color: colors.onSurface.withValues(alpha: 0.88),
    );
    final sectionTitleStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.primary,
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: television
                        ? const EdgeInsets.symmetric(
                            horizontal: televisionInset,
                            vertical: 27,
                          )
                        : const EdgeInsets.fromLTRB(20, 32, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 42,
                          color: colors.primary,
                        ),
                        Semantics(
                          header: true,
                          child: Text(
                            tr('{0} 使用条款', [appName]),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '请下滑浏览以下使用条款，点击底部按钮即表示同意并开始使用。',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Material(
                          color: colors.surfaceContainer,
                          shape: smoothShape(AppRadius.card),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 18,
                              children: [
                                for (final section in _sections)
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    spacing: 6,
                                    children: [
                                      Text(
                                        section.title,
                                        style: sectionTitleStyle,
                                      ),
                                      Text(section.body, style: bodyStyle),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: television
                      ? const EdgeInsets.fromLTRB(
                          televisionInset,
                          8,
                          televisionInset,
                          24,
                        )
                      : const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: FocusRing(
                    child: FilledButton(
                      autofocus: television,
                      style: const ButtonStyle(
                        minimumSize: WidgetStatePropertyAll(
                          Size.fromHeight(50),
                        ),
                      ),
                      onPressed: _busy ? null : _accept,
                      child: Text(tr('同意并继续')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
