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
  String? _manifestJson;
  String? _moduleId;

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

  String _makeId(String host, String name) {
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
      final res = await req.close().timeout(const Duration(seconds: 12));
      final bytes = await res.fold<BytesBuilder>(BytesBuilder(copy: false), (
        b,
        chunk,
      ) {
        if (b.length < 512 * 1024) b.add(chunk);
        return b;
      });
      final body = utf8.decode(bytes.takeBytes(), allowMalformed: true);
      return (status: res.statusCode, body: body);
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> _probeMacCmsApi(Uri origin, Uri input) async {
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
          return candidate.replace(queryParameters: null).toString();
        }
      } catch (_) {}
    }
    return null;
  }

  Future<String?> _askAiScript({
    required Uri origin,
    required String siteName,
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
- catalogPage(page, category) -> {items: [{id, sourceId, title, cover, episodes, category, desc}], hasMore}
- search(page, query) -> {items, hasMore}
- detail(sourceId) -> {drama: {id, sourceId, title, cover, category, desc, episodes}, chapters: [{id, title, currentEpisode, videoUrl, pageUrl, referer}]}
- resolveMedia(task) -> host.finishMedia({url, referer}) (read URL from task.chapter.videoUrl || task.chapter.pageUrl)

Target site: $siteName (${origin.toString()})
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
      _status = '正在探测目标网站接口与结构…';
      _isError = false;
    });
    try {
      final origin = Uri(
        scheme: uri.scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
      );
      final cmsApi = await _probeMacCmsApi(origin, uri);
      String pageSample = '';
      String detectedName = _name.text.trim();
      if (detectedName.isEmpty) {
        try {
          final home = await _httpGet(origin);
          pageSample = home.body;
          final titleMatch = RegExp(
            r'<title[^>]*>([^<]+)</title>',
            caseSensitive: false,
          ).firstMatch(home.body);
          if (titleMatch != null) {
            final clean = titleMatch
                .group(1)!
                .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
                .split(RegExp(r'[-_|·—]'))
                .first
                .trim();
            if (clean.isNotEmpty) detectedName = clean;
          }
        } catch (_) {}
      }
      if (detectedName.isEmpty) detectedName = uri.host;
      if (_name.text.trim().isEmpty) _name.text = detectedName;

      final id = _makeId(uri.host, detectedName);
      final hostWildcard = uri.host.split('.').length >= 2
          ? '*.${uri.host.split('.').sublist(uri.host.split('.').length - 2).join('.')}'
          : uri.host;
      final hosts = <String>{uri.host, hostWildcard}.toList();

      String js;
      String modeDesc;
      if (_aiKey.text.trim().isNotEmpty) {
        setState(() => _status = '正在调用 AI 生成站源脚本…');
        if (pageSample.isEmpty) {
          try {
            pageSample = (await _httpGet(uri)).body;
          } catch (_) {}
        }
        final aiJs = await _askAiScript(
          origin: origin,
          siteName: detectedName,
          sample: cmsApi != null
              ? 'MacCMS API: $cmsApi\n$pageSample'
              : pageSample,
        );
        if (aiJs != null && aiJs.contains('module.exports')) {
          js = aiJs;
          modeDesc = 'AI 已生成站源脚本，可微调后一键安装';
        } else {
          js = cmsApi != null
              ? _macCmsTemplate(cmsApi, origin.toString())
              : _genericHtmlTemplate(origin.toString());
          modeDesc = 'AI 输出未命中规范，已回退内置模板生成';
        }
      } else if (cmsApi != null) {
        js = _macCmsTemplate(cmsApi, origin.toString());
        modeDesc = '已识别标准苹果 CMS 接口，支持分类、搜索与直连播放';
      } else {
        js = _genericHtmlTemplate(origin.toString());
        modeDesc = '已生成通用网页解析模块（支持链接与 m3u8 探测，可下方微调）';
      }

      final manifest = const JsonEncoder.withIndent('  ').convert({
        'id': id,
        'name': detectedName,
        'version': '1.0.0',
        'description': '由网址生成器自动创建（${uri.host}）',
        'runtime': 'js',
        'api': 1,
        'adult': false,
        'hosts': hosts,
        'baseUrl': origin.toString(),
        'capabilities': ['search'],
      });

      if (!mounted) return;
      setState(() {
        _moduleId = id;
        _manifestJson = manifest;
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
    final manifest = _manifestJson;
    final id = _moduleId;
    final js = _script.text.trim();
    if (manifest == null || id == null || js.isEmpty) return;
    setState(() {
      _busy = true;
      _status = '正在打包模块压缩包…';
      _isError = false;
    });
    try {
      final zipBytes = _buildZip({
        'manifest.json': utf8.encode(manifest),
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
    final ready = _manifestJson != null && _script.text.isNotEmpty;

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
              if (ready)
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

String _genericHtmlTemplate(String origin) =>
    'const ORIGIN = ${jsonEncode(origin)};\n'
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
  for (let i = 0; i < children.length; i++) {
    out += collectText(children[i]);
  }
  return out;
}

function findMediaUrl(html) {
  const raw = String(html || '');
  const unescaped = raw.replace(/\\\//g, '/');
  const m = unescaped.match(/https?:\/\/[^"'\s<>\\]+\.(?:m3u8|mp4)(?:\?[^"'\s<>\\]*)?/i);
  return m ? m[0] : '';
}

module.exports = {
  categories: function () {
    return [{ id: 'all', name: '全部' }];
  },
  catalogPage: function (page) {
    if ((page || 1) > 1) return { items: [], hasMore: false };
    const html = fetchBody(ORIGIN, ORIGIN + '/');
    const root = host.parseHtml(html);
    const items = [];
    const seen = {};
    walk(root, function (node) {
      if (node.tag !== 'a' || !node.attrs || !node.attrs.href) return;
      let img = null;
      walk(node, function (child) {
        if (!img && child.tag === 'img' && child.attrs) img = child.attrs;
      });
      if (!img) return;
      const href = host.resolveUrl(ORIGIN, node.attrs.href);
      const title = (node.attrs.title || img.alt || collectText(node) || '').replace(/\s+/g, ' ').trim();
      const rawCover = img['data-original'] || img['data-src'] || img.src || '';
      const cover = rawCover ? host.resolveUrl(ORIGIN, rawCover) : '';
      if (!title || !href || seen[href]) return;
      seen[href] = true;
      items.push({
        id: host.dramaId(href),
        sourceId: href,
        title: title,
        cover: cover,
        category: '全部',
        episodes: 1
      });
    });
    return { items: items.slice(0, 48), hasMore: false };
  },
  search: function () {
    return { items: [], hasMore: false };
  },
  detail: function (sourceId) {
    const html = fetchBody(sourceId, ORIGIN + '/');
    const media = findMediaUrl(html);
    const titleMatch = html.match(/<title[^>]*>([^<]+)<\/title>/i);
    const title = titleMatch ? titleMatch[1].replace(/\s+/g, ' ').trim() : String(sourceId);
    const chapter = {
      id: host.chapterId(String(sourceId), '1'),
      currentEpisode: 1,
      title: '第 1 集',
      videoUrl: media || String(sourceId),
      pageUrl: String(sourceId),
      referer: String(sourceId)
    };
    return {
      drama: {
        id: host.dramaId(String(sourceId)),
        sourceId: String(sourceId),
        title: title,
        category: '全部',
        episodes: 1
      },
      chapters: [chapter]
    };
  },
  resolveMedia: function (task) {
    const ch = (task && task.chapter) || {};
    const url = String(ch.videoUrl || ch.pageUrl || '');
    if (/\.m3u8|\.mp4/i.test(url)) {
      return host.finishMedia({ url: url, referer: ch.referer || (ORIGIN + '/') });
    }
    const html = fetchBody(url, ORIGIN + '/');
    const found = findMediaUrl(html);
    if (!found) throw new Error('未能从播放页自动提取直链，请微调脚本规则');
    return host.finishMedia({ url: found, referer: url });
  }
};
''';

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
