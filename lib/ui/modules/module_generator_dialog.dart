import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../theme/app_theme.dart';
import '../widgets/form_text_field.dart';

Future<String?> showModuleGeneratorDialog(BuildContext context) =>
    showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _ModuleGeneratorDialog(),
    );

class _CrawledCategory {
  const _CrawledCategory({
    required this.id,
    required this.name,
    required this.url,
  });

  final String id;
  final String name;
  final String url;

  Map<String, String> toJson() => {'id': id, 'name': name, 'url': url};
}

class _ModuleGeneratorDialog extends StatefulWidget {
  const _ModuleGeneratorDialog();

  @override
  State<_ModuleGeneratorDialog> createState() => _ModuleGeneratorDialogState();
}

class _ModuleGeneratorDialogState extends State<_ModuleGeneratorDialog> {
  final _url = TextEditingController();
  final _name = TextEditingController();
  final _aiEndpoint = TextEditingController(
    text: 'https://api.openai.com/v1/chat/completions',
  );
  final _aiKey = TextEditingController();
  final _aiModel = TextEditingController(text: 'gpt-4o-mini');
  final _script = TextEditingController();

  var _showAi = false;
  var _busy = false;
  String? _status;
  var _isError = false;
  Map<String, Object?>? _manifestData;
  String? _moduleId;
  var _isAdult = false;
  var _adultAutoDetected = false;
  List<String> _detectedCategories = const [];
  String _detectedDesc = '';

  @override
  void dispose() {
    _url.dispose();
    _name.dispose();
    _aiEndpoint.dispose();
    _aiKey.dispose();
    _aiModel.dispose();
    _script.dispose();
    super.dispose();
  }

  Uri? _parseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }

  String _makeId(String host) {
    final base = host
        .toLowerCase()
        .replaceFirst(RegExp(r'^www\.'), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final candidate = base.isNotEmpty ? 'gen_$base' : 'gen_site';
    return candidate.length > 32 ? candidate.substring(0, 32) : candidate;
  }

  Future<({int status, String body})> _httpGet(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36',
      );
      req.headers.set(
        HttpHeaders.acceptLanguageHeader,
        'zh-CN,zh;q=0.9,en;q=0.6',
      );
      final res = await req.close().timeout(const Duration(seconds: 12));
      final bytes = await res.fold<BytesBuilder>(BytesBuilder(copy: false), (
        b,
        chunk,
      ) {
        if (b.length < 768 * 1024) b.add(chunk);
        return b;
      });
      final body = utf8.decode(bytes.takeBytes(), allowMalformed: true);
      return (status: res.statusCode, body: body);
    } finally {
      client.close(force: true);
    }
  }

  Future<({String api, List<String> categories})?> _probeMacCmsApi(
    Uri origin,
    Uri input,
  ) async {
    final candidates = <Uri>[
      if (input.path.contains('provide/vod'))
        input.replace(queryParameters: {'ac': 'list', 'pg': '1'}),
      origin.resolve('/api.php/provide/vod/?ac=list&pg=1'),
      origin.resolve('/api.php/provide/vod/at/json/?ac=list&pg=1'),
    ];
    for (final candidate in candidates) {
      try {
        final res = await _httpGet(candidate);
        if (res.status != 200) continue;
        final decoded = jsonDecode(res.body);
        if (decoded is Map &&
            (decoded['list'] is List || decoded['class'] is List)) {
          final cats = <String>[];
          if (decoded['class'] is List) {
            for (final item in decoded['class'] as List) {
              if (item is Map && item['type_name'] != null) {
                final name = '${item['type_name']}'.trim();
                if (name.isNotEmpty) cats.add(name);
              }
            }
          }
          return (
            api: candidate.replace(queryParameters: null).toString(),
            categories: cats,
          );
        }
      } catch (_) {}
    }
    return null;
  }

  String _decodeEntities(String text) => text
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _extractMeta(String html, List<String> keys) {
    for (final key in keys) {
      final escaped = RegExp.escape(key);
      final p1 = RegExp(
        '<meta[^>]+(?:name|property)=["\']$escaped["\'][^>]+content=["\']([^"\']+)["\']',
        caseSensitive: false,
      ).firstMatch(html);
      if (p1 != null) {
        final v = _decodeEntities(p1.group(1)!);
        if (v.isNotEmpty) return v;
      }
      final p2 = RegExp(
        '<meta[^>]+content=["\']([^"\']+)["\'][^>]+(?:name|property)=["\']$escaped["\']',
        caseSensitive: false,
      ).firstMatch(html);
      if (p2 != null) {
        final v = _decodeEntities(p2.group(1)!);
        if (v.isNotEmpty) return v;
      }
    }
    return '';
  }

  List<_CrawledCategory> _extractCategories(String html, Uri origin) {
    final navBlocks = <String>[];
    for (final pattern in [
      RegExp(r'<nav\b[^>]*>([\s\S]*?)</nav>', caseSensitive: false),
      RegExp(r'<header\b[^>]*>([\s\S]*?)</header>', caseSensitive: false),
      RegExp(
        r'''<(?:ul|div)[^>]+(?:class|id)=["'][^"']*(?:nav|menu|channel|category|cate|type|tab)[^"']*["'][^>]*>([\s\S]*?)</(?:ul|div)>''',
        caseSensitive: false,
      ),
    ]) {
      for (final match in pattern.allMatches(html)) {
        final chunk = match.group(1);
        if (chunk != null && chunk.length < 30000) navBlocks.add(chunk);
      }
    }
    final searchPool = navBlocks.isNotEmpty
        ? navBlocks.join('\n')
        : (html.length > 60000 ? html.substring(0, 60000) : html);

    final ignoreText = RegExp(
      r'^(?:首页|主页|home|index|登录|注册|登入|退出|留言|求片|反馈|帮助|关于|下载|app|客户端|收藏|历史|记录|排行|热榜|专题|搜索|更多|全部|next|prev|login|register|signup|contact|dmca|privacy|terms)$',
      caseSensitive: false,
    );
    final ignoreHref = RegExp(
      r'(?:javascript:|mailto:|tel:|login|register|signin|signup|user|member|account|comment|gbook|feedback|about|privacy|terms|dmca|download|app\.html|#)',
      caseSensitive: false,
    );
    final linkPattern = RegExp(
      r'''<a\b[^>]*href=["']([^"']+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );

    final result = <_CrawledCategory>[];
    final seenUrls = <String>{};
    final seenNames = <String>{};

    for (final match in linkPattern.allMatches(searchPool)) {
      final rawHref = match.group(1)!.trim();
      if (rawHref.isEmpty || rawHref == '/' || ignoreHref.hasMatch(rawHref)) {
        continue;
      }
      final label = _decodeEntities(
        match.group(2)!.replaceAll(RegExp(r'<[^>]+>'), ' '),
      );
      if (label.isEmpty ||
          label.length > 14 ||
          ignoreText.hasMatch(label) ||
          RegExp(r'^\d+$').hasMatch(label)) {
        continue;
      }
      final resolved = origin.resolve(rawHref);
      if (resolved.host != origin.host) continue;
      final urlStr = resolved.toString();
      if (urlStr == origin.toString() || urlStr == '${origin.toString()}/') {
        continue;
      }
      if (!seenUrls.add(urlStr) || !seenNames.add(label)) continue;
      result.add(
        _CrawledCategory(
          id: 'cat_${result.length + 1}',
          name: label,
          url: urlStr,
        ),
      );
      if (result.length >= 16) break;
    }
    return result;
  }

  String _detectSearchTemplate(String html, Uri origin) {
    final formMatch = RegExp(
      r'<form\b([^>]*)>([\s\S]*?)</form>',
      caseSensitive: false,
    ).allMatches(html);
    for (final match in formMatch) {
      final attrs = match.group(1) ?? '';
      final body = match.group(2) ?? '';
      final inputMatch = RegExp(
        r'''<input\b[^>]*name=["'](wd|q|keyword|keywords|search|s|key|query)["']''',
        caseSensitive: false,
      ).firstMatch(body);
      if (inputMatch == null) continue;
      final param = inputMatch.group(1)!;
      final actionMatch = RegExp(
        r'''action=["']([^"']*)["']''',
        caseSensitive: false,
      ).firstMatch(attrs);
      final action = actionMatch?.group(1)?.trim() ?? '';
      final resolved = action.isEmpty ? origin : origin.resolve(action);
      final sep = resolved.hasQuery ? '&' : '?';
      return '${resolved.toString()}$sep$param={query}';
    }
    return '${origin.toString()}/index.php/vod/search.html?wd={query}';
  }

  bool _detectAdult({
    required Uri uri,
    required String title,
    required String description,
    required String keywords,
    required List<String> categories,
    required String htmlSample,
  }) {
    final strongPattern = RegExp(
      r'(?:18\+|18禁|成人视频|成人影视|成人动漫|色情|无码|有码|中文字幕av|国产自拍|日韩无码|欧美色情|伦理片|情色|里番|禁漫|吃瓜网|麻豆|杏吧|抖阴|草榴|91porn|pornhub|xvideos|xhamster|xnxx|missav|jable|hanime|hentai|javhd|javbus|av女优|未满18|满18岁|nsfw|xxx|adult\s*video|porn)',
      caseSensitive: false,
    );
    final combined = [
      uri.host,
      uri.path,
      title,
      description,
      keywords,
      categories.join(' '),
    ].join(' ');
    if (strongPattern.hasMatch(combined)) return true;

    final snippet = htmlSample.length > 16000
        ? htmlSample.substring(0, 16000)
        : htmlSample;
    final matches = strongPattern.allMatches(snippet).length;
    return matches >= 2;
  }

  Future<String?> _askAiScript({
    required Uri origin,
    required String siteName,
    required List<_CrawledCategory> categories,
    required String sample,
  }) async {
    final endpoint = Uri.tryParse(_aiEndpoint.text.trim());
    final apiKey = _aiKey.text.trim();
    if (endpoint == null || apiKey.isEmpty) return null;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(endpoint);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      final catList = categories.map((c) => '${c.name}: ${c.url}').join('\n');
      final prompt =
          '''
Write a CommonJS JavaScript module (main.js) for guoapp (runs inside Go goja, NOT browser/Node, no fetch/URL/Buffer).
Global object `host` provides synchronous methods:
- host.fetch(req) -> {status, headers, body, url}
- host.fetchText(req) -> {body, url}
- host.parseHtml(html) -> {tag, attrs, text, children}
- host.resolveUrl(base, ref) -> string
- host.dramaId(sourceId), host.chapterId(sourceId, key)
- host.finishMedia({url, referer}) -> media

Export synchronously via module.exports:
- categories(force) -> [{id, name}]
- validCategory(category) -> boolean
- catalogPage(page, category) -> {items: [{id, sourceId, title, cover, episodes, category, desc}], hasMore}
- search(page, query) -> {items, hasMore}
- detail(sourceId) -> {drama: {id, sourceId, title, cover, category, desc, episodes}, chapters: [{id, title, currentEpisode, videoUrl, pageUrl, referer}]}
- resolveMedia(task) -> host.finishMedia({url, referer}) (read URL from task.chapter.videoUrl || task.chapter.pageUrl)

Target site: $siteName (${origin.toString()})
Detected categories:
$catList
Sample response snippet:
${sample.length > 4000 ? sample.substring(0, 4000) : sample}

Return ONLY raw JavaScript code for main.js with no markdown fences.
''';
      req.add(
        utf8.encode(
          jsonEncode({
            'model': _aiModel.text.trim().isEmpty
                ? 'gpt-4o-mini'
                : _aiModel.text.trim(),
            'messages': [
              {'role': 'user', 'content': prompt},
            ],
            'temperature': 0.2,
          }),
        ),
      );
      final res = await req.close().timeout(const Duration(seconds: 45));
      final raw = await utf8.decoder.bind(res).join();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('AI 接口返回 HTTP ${res.statusCode}');
      }
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final choices = decoded['choices'] as List?;
      final content =
          (choices?.firstOrNull as Map?)?['message']?['content'] as String?;
      if (content == null || content.trim().isEmpty) return null;
      return content
          .trim()
          .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _generate() async {
    final uri = _parseUrl(_url.text);
    if (uri == null) {
      setState(() {
        _status = '请输入有效的 http / https 网站地址';
        _isError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _status = '正在深度探测目标网站分类、简介与分级信息…';
      _isError = false;
    });
    try {
      final origin = Uri(
        scheme: uri.scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
      );
      final cmsResult = await _probeMacCmsApi(origin, uri);
      String pageSample = '';
      try {
        final home = await _httpGet(uri);
        pageSample = home.body;
      } catch (_) {
        try {
          pageSample = (await _httpGet(origin)).body;
        } catch (_) {}
      }

      final titleMatch = RegExp(
        r'<title[^>]*>([^<]+)</title>',
        caseSensitive: false,
      ).firstMatch(pageSample);
      final rawTitle = titleMatch != null
          ? _decodeEntities(titleMatch.group(1)!)
          : '';
      var detectedName = _name.text.trim();
      if (detectedName.isEmpty && rawTitle.isNotEmpty) {
        final clean = rawTitle.split(RegExp(r'[-_|·—]')).first.trim();
        if (clean.isNotEmpty) detectedName = clean;
      }
      if (detectedName.isEmpty) detectedName = uri.host;
      if (_name.text.trim().isEmpty) _name.text = detectedName;

      final metaDesc = _extractMeta(pageSample, [
        'description',
        'og:description',
      ]);
      final metaKeywords = _extractMeta(pageSample, ['keywords']);
      final crawledCategories = _extractCategories(pageSample, origin);
      final searchTemplate = _detectSearchTemplate(pageSample, origin);

      final catNames = cmsResult != null && cmsResult.categories.isNotEmpty
          ? cmsResult.categories
          : [for (final c in crawledCategories) c.name];

      final isAdult = _detectAdult(
        uri: uri,
        title: rawTitle,
        description: metaDesc,
        keywords: metaKeywords,
        categories: catNames,
        htmlSample: pageSample,
      );

      final descParts = <String>[];
      if (catNames.isNotEmpty) {
        descParts.add('分类：${catNames.take(8).join(' · ')}');
      }
      if (metaDesc.isNotEmpty) {
        final clipped = metaDesc.length > 90
            ? '${metaDesc.substring(0, 90)}…'
            : metaDesc;
        descParts.add(clipped);
      }
      if (descParts.isEmpty) {
        descParts.add('由网址生成器自动创建（${uri.host}）');
      }
      final fullDescription = descParts.join(' | ');

      final id = _makeId(uri.host);
      final hostWildcard = uri.host.split('.').length >= 2
          ? '*.${uri.host.split('.').sublist(uri.host.split('.').length - 2).join('.')}'
          : uri.host;
      final hosts = <String>{uri.host, hostWildcard}.toList();

      String js;
      String modeDesc;
      if (_aiKey.text.trim().isNotEmpty) {
        setState(() => _status = '正在调用 AI 生成站源脚本…');
        final aiJs = await _askAiScript(
          origin: origin,
          siteName: detectedName,
          categories: crawledCategories,
          sample: cmsResult != null
              ? 'MacCMS API: ${cmsResult.api}\n$pageSample'
              : pageSample,
        );
        if (aiJs != null && aiJs.contains('module.exports')) {
          js = aiJs;
          modeDesc = 'AI 已生成站源脚本（提取到 ${catNames.length} 个分类）';
        } else {
          js = cmsResult != null
              ? _macCmsTemplate(cmsResult.api, origin.toString())
              : _genericHtmlTemplate(
                  origin.toString(),
                  crawledCategories,
                  searchTemplate,
                );
          modeDesc = 'AI 输出未命中规范，已回退深度抓取模板';
        }
      } else if (cmsResult != null) {
        js = _macCmsTemplate(cmsResult.api, origin.toString());
        modeDesc = '已识别苹果 CMS 接口：提取 ${catNames.length} 个分类，支持简介、搜索与直连播放';
      } else {
        js = _genericHtmlTemplate(
          origin.toString(),
          crawledCategories,
          searchTemplate,
        );
        modeDesc = '已深度抓取 ${crawledCategories.length} 个分类与站点简介，支持分集、搜索与直链探测';
      }

      final manifestData = <String, Object?>{
        'id': id,
        'name': detectedName,
        'version': '1.0.0',
        'description': fullDescription,
        'runtime': 'js',
        'api': 1,
        'adult': isAdult,
        'hosts': hosts,
        'baseUrl': origin.toString(),
        'capabilities': ['search'],
      };

      if (!mounted) return;
      setState(() {
        _moduleId = id;
        _manifestData = manifestData;
        _isAdult = isAdult;
        _adultAutoDetected = isAdult;
        _detectedCategories = catNames;
        _detectedDesc = fullDescription;
        _script.text = js;
        _status = modeDesc;
        _isError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = '探测失败：$error';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _packAndInstall() async {
    final manifestData = _manifestData;
    final id = _moduleId;
    final js = _script.text.trim();
    if (manifestData == null || id == null || js.isEmpty) return;
    setState(() {
      _busy = true;
      _status = '正在打包模块压缩包…';
      _isError = false;
    });
    try {
      final finalManifest = const JsonEncoder.withIndent('  ').convert({
        ...manifestData,
        'name': _name.text.trim().isEmpty
            ? manifestData['name']
            : _name.text.trim(),
        'adult': _isAdult,
      });
      final zipBytes = _buildZip({
        'manifest.json': utf8.encode(finalManifest),
        'main.js': utf8.encode(js),
      });
      final cacheDir = await getApplicationCacheDirectory();
      final outPath = path.join(cacheDir.path, 'generated-$id.zip');
      await File(outPath).writeAsBytes(zipBytes, flush: true);
      if (!mounted) return;
      Navigator.of(context).pop(outPath);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = '打包失败：$error';
        _isError = true;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ready = _manifestData != null && _script.text.isNotEmpty;

    Widget labeled(String label, Widget field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        field,
      ],
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: smoothShape(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(Icons.auto_awesome_rounded, color: colors.primary),
                  Expanded(
                    child: Text('网址生成站源模块', style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
              labeled(
                '视频网站地址',
                FormTextField(
                  controller: _url,
                  url: true,
                  enabled: !_busy,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'https://example.com',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              labeled(
                '站源名称（选填，留空自动获取）',
                FormTextField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    hintText: '例如：我的动漫站',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _showAi = !_showAi),
                child: Row(
                  spacing: 4,
                  children: [
                    Icon(
                      _showAi
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_right_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                    Text(
                      'AI 辅助生成配置（选填，用于非标准网站）',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_showAi) ...[
                labeled(
                  'OpenAI 兼容接口地址',
                  FormTextField(
                    controller: _aiEndpoint,
                    url: true,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                labeled(
                  'API Key',
                  FormTextField(
                    controller: _aiKey,
                    obscure: true,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      hintText: 'sk-...',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                labeled(
                  '模型名称',
                  FormTextField(
                    controller: _aiModel,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      hintText: 'gpt-4o-mini',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
              ],
              if (_status case final message?)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: ShapeDecoration(
                    color: (_isError ? colors.error : colors.primary)
                        .withValues(alpha: 0.10),
                    shape: smoothShape(12),
                  ),
                  child: Text(
                    message,
                    style: TextStyle(
                      color: _isError ? colors.error : colors.primary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              if (ready) ...[
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  decoration: ShapeDecoration(
                    color: (_isAdult ? colors.error : colors.surfaceContainer)
                        .withValues(alpha: _isAdult ? 0.12 : 0.7),
                    shape: smoothShape(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _isAdult
                                ? Icons.warning_amber_rounded
                                : Icons.verified_user_outlined,
                            size: 18,
                            color: _isAdult ? colors.error : colors.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _isAdult
                                  ? (_adultAutoDetected
                                        ? '内容分级：限制级（18+，已自动识别）'
                                        : '内容分级：限制级（18+，手动标记）')
                                  : '内容分级：非限制级',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: _isAdult
                                    ? colors.error
                                    : colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: _isAdult,
                            onChanged: _busy
                                ? null
                                : (v) => setState(() => _isAdult = v),
                          ),
                        ],
                      ),
                      if (_detectedDesc.isNotEmpty)
                        Text(
                          _detectedDesc,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      if (_detectedCategories.isNotEmpty)
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final cat in _detectedCategories.take(10))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: ShapeDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  shape: smoothShape(8),
                                ),
                                child: Text(
                                  cat,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                labeled(
                  '生成的 main.js 脚本（可直接微调）',
                  TextField(
                    controller: _script,
                    enabled: !_busy,
                    maxLines: 7,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      height: 1.4,
                    ),
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.all(12),
                    ),
                  ),
                ),
              ],
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : _generate,
                      child: Text(
                        _busy && !ready
                            ? '探测生成中…'
                            : ready
                            ? '重新生成'
                            : '探测并生成',
                      ),
                    ),
                  ),
                  if (ready)
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : _packAndInstall,
                        child: Text(_busy ? '打包中…' : '打包并安装'),
                      ),
                    ),
                ],
              ),
              TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: const Text('取消'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _macCmsTemplate(String apiBase, String origin) =>
    'const API = ${jsonEncode(apiBase)};\n'
    'const ORIGIN = ${jsonEncode(origin)};\n'
    r'''
function getJson(params) {
  const qs = Object.keys(params)
    .filter(function (k) { return params[k] !== undefined && params[k] !== ''; })
    .map(function (k) { return encodeURIComponent(k) + '=' + encodeURIComponent(String(params[k])); })
    .join('&');
  const res = host.fetchText({
    url: API + (API.indexOf('?') >= 0 ? '&' : '?') + qs,
    referer: ORIGIN + '/'
  });
  const text = typeof res === 'string' ? res : String((res && res.body) || '');
  return JSON.parse(host.preserveIntegers(text));
}

function mapDrama(item) {
  const sid = String(item.vod_id || '');
  return {
    id: host.dramaId(sid),
    sourceId: sid,
    title: String(item.vod_name || ''),
    cover: String(item.vod_pic || ''),
    category: String(item.type_name || ''),
    desc: String(item.vod_remarks || item.vod_blurb || ''),
    episodes: 0
  };
}

function parseChapters(vod) {
  const sid = String(vod.vod_id || '');
  const raw = String(vod.vod_play_url || '');
  const groups = raw.split('$$$');
  let best = [];
  for (let g = 0; g < groups.length; g++) {
    const parts = groups[g].split('#').filter(Boolean);
    const list = [];
    for (let i = 0; i < parts.length; i++) {
      const seg = parts[i].split('$');
      const title = seg.length > 1 ? seg[0] : ('第' + (i + 1) + '集');
      const url = seg.length > 1 ? seg[1] : seg[0];
      if (!url) continue;
      list.push({
        id: host.chapterId(sid, g + ':' + i),
        currentEpisode: i + 1,
        title: title,
        videoUrl: url,
        pageUrl: url,
        referer: ORIGIN + '/'
      });
    }
    if (list.some(function (e) { return /\.m3u8|\.mp4/i.test(e.videoUrl); }) && list.length >= best.length) {
      best = list;
    } else if (best.length === 0 && list.length > 0) {
      best = list;
    }
  }
  return best;
}

module.exports = {
  validCategory: function (category) {
    return typeof category === 'string' && category.trim().length > 0;
  },
  categories: function () {
    const data = getJson({ ac: 'list', pg: 1 });
    const list = Array.isArray(data.class) ? data.class : [];
    const items = list.map(function (c) {
      return { id: String(c.type_id), name: String(c.type_name) };
    });
    return items.length > 0 ? items : [{ id: 'all', name: '全部' }];
  },
  catalogPage: function (page, category) {
    const params = { ac: 'videolist', pg: page || 1 };
    if (category && category !== 'all') params.t = category;
    const data = getJson(params);
    const items = (Array.isArray(data.list) ? data.list : []).map(mapDrama);
    const pageCount = Number(data.pagecount || 1);
    return { items: items, hasMore: (page || 1) < pageCount };
  },
  search: function (page, query) {
    const data = getJson({ ac: 'videolist', pg: page || 1, wd: query });
    const items = (Array.isArray(data.list) ? data.list : []).map(mapDrama);
    const pageCount = Number(data.pagecount || 1);
    return { items: items, hasMore: (page || 1) < pageCount };
  },
  detail: function (sourceId) {
    const data = getJson({ ac: 'detail', ids: sourceId });
    const vod = Array.isArray(data.list) && data.list.length > 0 ? data.list[0] : {};
    const chapters = parseChapters(vod);
    return {
      drama: {
        id: host.dramaId(String(sourceId)),
        sourceId: String(sourceId),
        title: String(vod.vod_name || ''),
        cover: String(vod.vod_pic || ''),
        category: String(vod.type_name || ''),
        desc: String(vod.vod_content || vod.vod_blurb || '').replace(/<[^>]+>/g, '').trim(),
        episodes: chapters.length
      },
      chapters: chapters
    };
  },
  resolveMedia: function (task) {
    const ch = (task && task.chapter) || {};
    const url = String(ch.videoUrl || ch.pageUrl || '');
    if (!url) throw new Error('未找到可播放地址');
    return host.finishMedia({ url: url, referer: ch.referer || (ORIGIN + '/') });
  }
};
''';

String _genericHtmlTemplate(
  String origin,
  List<_CrawledCategory> categories,
  String searchTemplate,
) {
  final catJson = jsonEncode([
    {'id': 'all', 'name': '首页', 'url': origin},
    for (final c in categories) c.toJson(),
  ]);
  return 'const ORIGIN = ${jsonEncode(origin)};\n'
      'const CATEGORIES = $catJson;\n'
      'const SEARCH_URL = ${jsonEncode(searchTemplate)};\n'
      r'''
function fetchBody(url, referer) {
  const res = host.fetchText({ url: url, referer: referer || (ORIGIN + '/') });
  return typeof res === 'string' ? res : String((res && res.body) || '');
}

function walk(node, visit) {
  if (!node) return;
  visit(node);
  const children = node.children || [];
  for (let i = 0; i < children.length; i++) walk(children[i], visit);
}

function collectText(node) {
  if (!node) return '';
  let out = node.text ? String(node.text) : '';
  const children = node.children || [];
  for (let i = 0; i < children.length; i++) out += collectText(children[i]);
  return out;
}

function decodeHtml(s) {
  return String(s || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function extractMeta(html, name) {
  const re1 = new RegExp('<meta[^>]+(?:name|property)=["\']' + name + '["\'][^>]+content=["\']([^"\']+)["\']', 'i');
  const m1 = html.match(re1);
  if (m1) return decodeHtml(m1[1]);
  const re2 = new RegExp('<meta[^>]+content=["\']([^"\']+)["\'][^>]+(?:name|property)=["\']' + name + '["\']', 'i');
  const m2 = html.match(re2);
  return m2 ? decodeHtml(m2[1]) : '';
}

function extractCover(node, base) {
  let raw = '';
  walk(node, function (child) {
    if (raw) return;
    if (child.tag === 'img' && child.attrs) {
      raw = child.attrs['data-original'] || child.attrs['data-src'] || child.attrs['data-lazy-src'] || child.attrs.src || '';
    } else if (child.attrs && child.attrs.style) {
      const m = String(child.attrs.style).match(/url\(["']?([^"')]+)["']?\)/i);
      if (m) raw = m[1];
    }
  });
  return raw ? host.resolveUrl(base, raw) : '';
}

function parseCards(html, base, categoryName) {
  const root = host.parseHtml(html);
  const items = [];
  const seen = {};
  walk(root, function (node) {
    if (node.tag !== 'a' || !node.attrs || !node.attrs.href) return;
    const rawHref = String(node.attrs.href || '').trim();
    if (!rawHref || rawHref === '#' || /^javascript:/i.test(rawHref)) return;
    const cover = extractCover(node, base);
    if (!cover) return;
    const href = host.resolveUrl(base, rawHref);
    if (!href || seen[href]) return;
    const text = decodeHtml(collectText(node));
    const title = decodeHtml(node.attrs.title || text);
    if (!title || title.length < 1) return;
    seen[href] = true;
    const epMatch = text.match(/(?:更新至|全|共)\s*(\d+)\s*[集话期]/);
    items.push({
      id: host.dramaId(href),
      sourceId: href,
      title: title,
      cover: cover,
      category: categoryName || '全部',
      desc: text && text !== title ? text.slice(0, 60) : '',
      episodes: epMatch ? Number(epMatch[1]) : 0
    });
  });
  return items;
}

function pageUrl(baseUrl, page) {
  if (!page || page <= 1) return baseUrl;
  if (/\.html?$/i.test(baseUrl)) {
    if (/-\d+\.html?$/i.test(baseUrl)) {
      return baseUrl.replace(/-\d+(\.html?)$/i, '-' + page + '$1');
    }
    return baseUrl.replace(/(\.html?)$/i, '-' + page + '$1');
  }
  return baseUrl + (baseUrl.indexOf('?') >= 0 ? '&' : '?') + 'page=' + page;
}

function findMediaUrl(html) {
  const raw = String(html || '');
  const playerMatch = raw.match(/player_aaaa\s*=\s*(\{[\s\S]*?\})\s*[;<]/i) || raw.match(/player_data\s*=\s*(\{[\s\S]*?\})\s*[;<]/i);
  if (playerMatch) {
    try {
      const obj = JSON.parse(playerMatch[1]);
      if (obj && obj.url) {
        let u = String(obj.url);
        if (obj.encrypt == 1) u = decodeURIComponent(u);
        else if (obj.encrypt == 2) u = decodeURIComponent(host.utf8Decode(host.base64Decode(u)));
        if (/^https?:\/\//i.test(u)) return u;
      }
    } catch (_) {}
  }
  const unescaped = raw.replace(/\\\//g, '/');
  const m = unescaped.match(/https?:\/\/[^"'\s<>\\]+\.(?:m3u8|mp4)(?:\?[^"'\s<>\\]*)?/i);
  return m ? m[0] : '';
}

module.exports = {
  validCategory: function (category) {
    if (!category || category === 'all') return true;
    return CATEGORIES.some(function (c) { return c.id === category; });
  },
  categories: function () {
    return CATEGORIES.map(function (c) { return { id: c.id, name: c.name }; });
  },
  catalogPage: function (page, category) {
    const target = CATEGORIES.find(function (c) { return c.id === category; }) || CATEGORIES[0];
    const url = pageUrl(target.url, page || 1);
    const html = fetchBody(url, ORIGIN + '/');
    const items = parseCards(html, url, target.name);
    return { items: items.slice(0, 60), hasMore: items.length >= 12 && (page || 1) < 20 };
  },
  search: function (page, query) {
    if (!query || (page || 1) > 1) return { items: [], hasMore: false };
    const url = SEARCH_URL.replace('{query}', encodeURIComponent(String(query)));
    const html = fetchBody(url, ORIGIN + '/');
    const items = parseCards(html, url, '搜索');
    return { items: items.slice(0, 48), hasMore: false };
  },
  detail: function (sourceId) {
    const url = String(sourceId);
    const html = fetchBody(url, ORIGIN + '/');
    const root = host.parseHtml(html);
    const ogTitle = extractMeta(html, 'og:title');
    const titleMatch = html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/i) || html.match(/<title[^>]*>([^<]+)<\/title>/i);
    const title = ogTitle || (titleMatch ? decodeHtml(titleMatch[1].replace(/<[^>]+>/g, ' ')) : url);
    const desc = extractMeta(html, 'og:description') || extractMeta(html, 'description');
    let cover = extractMeta(html, 'og:image');
    if (cover) cover = host.resolveUrl(url, cover);
    const chapters = [];
    const seen = {};
    walk(root, function (node) {
      if (node.tag !== 'a' || !node.attrs || !node.attrs.href) return;
      const rawHref = String(node.attrs.href || '').trim();
      if (!rawHref || rawHref === '#' || /^javascript:/i.test(rawHref)) return;
      const label = decodeHtml(collectText(node));
      const isEp = /play|watch|ep|episode|vodplay/i.test(rawHref) || /^(?:第?\s*\d+\s*[集话期]?|正片|HD|BD|全集|TC|TS|国语|中字)$/i.test(label);
      if (!isEp || !label || label.length > 24) return;
      const href = host.resolveUrl(url, rawHref);
      if (!href || seen[href]) return;
      seen[href] = true;
      chapters.push({
        id: host.chapterId(url, String(chapters.length + 1)),
        currentEpisode: chapters.length + 1,
        title: label,
        videoUrl: href,
        pageUrl: href,
        referer: url
      });
    });
    if (chapters.length === 0) {
      const media = findMediaUrl(html);
      chapters.push({
        id: host.chapterId(url, '1'),
        currentEpisode: 1,
        title: '正片',
        videoUrl: media || url,
        pageUrl: url,
        referer: url
      });
    }
    return {
      drama: {
        id: host.dramaId(url),
        sourceId: url,
        title: title,
        cover: cover || '',
        category: '全部',
        desc: desc || '',
        episodes: chapters.length
      },
      chapters: chapters
    };
  },
  resolveMedia: function (task) {
    const ch = (task && task.chapter) || {};
    const url = String(ch.videoUrl || ch.pageUrl || '');
    if (/\.m3u8|\.mp4/i.test(url)) {
      return host.finishMedia({ url: url, referer: ch.referer || (ORIGIN + '/') });
    }
    const html = fetchBody(url, ch.referer || (ORIGIN + '/'));
    const found = findMediaUrl(html);
    if (found) return host.finishMedia({ url: found, referer: url });
    const iframeMatch = html.match(/<iframe[^>]+src=["']([^"']+)["']/i);
    if (iframeMatch) {
      const iframeUrl = host.resolveUrl(url, iframeMatch[1]);
      const nested = findMediaUrl(fetchBody(iframeUrl, url));
      if (nested) return host.finishMedia({ url: nested, referer: iframeUrl });
    }
    throw new Error('未能从播放页自动提取直链，请微调脚本规则');
  }
};
''';
}

Uint8List _buildZip(Map<String, List<int>> files) {
  final out = BytesBuilder(copy: false);
  final central = BytesBuilder(copy: false);
  var count = 0;

  void u16(BytesBuilder b, int v) => b.add([v & 0xff, (v >> 8) & 0xff]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);

  for (final entry in files.entries) {
    final nameBytes = utf8.encode(entry.key);
    final data = entry.value;
    final crc = _crc32(data);
    final offset = out.length;

    u32(out, 0x04034b50);
    u16(out, 20);
    u16(out, 0x0800);
    u16(out, 0);
    u16(out, 0);
    u16(out, 0);
    u32(out, crc);
    u32(out, data.length);
    u32(out, data.length);
    u16(out, nameBytes.length);
    u16(out, 0);
    out.add(nameBytes);
    out.add(data);

    u32(central, 0x02014b50);
    u16(central, 20);
    u16(central, 20);
    u16(central, 0x0800);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, crc);
    u32(central, data.length);
    u32(central, data.length);
    u16(central, nameBytes.length);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, offset);
    central.add(nameBytes);
    count++;
  }

  final centralOffset = out.length;
  final centralBytes = central.takeBytes();
  out.add(centralBytes);

  u32(out, 0x06054b50);
  u16(out, 0);
  u16(out, 0);
  u16(out, count);
  u16(out, count);
  u32(out, centralBytes.length);
  u32(out, centralOffset);
  u16(out, 0);
  return out.takeBytes();
}

int _crc32(List<int> data) {
  var crc = 0xffffffff;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  return crc ^ 0xffffffff;
}
