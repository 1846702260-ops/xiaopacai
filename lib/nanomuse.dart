import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'network.dart';

/// Client of the standalone nanoMuse runtime. No cloud relay credentials.
class NanoMuse {
  final String root, token;
  NanoMuse(this.root, this.token);
  Future<dynamic> request(
    String path, {
    Packet? body,
    List<int>? bytes,
    String? method,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      if (token.isEmpty) throw const FormatException('请填写 nanoMuse 服务令牌');
      final req = await client.openUrl(
        method ?? (body == null && bytes == null ? 'GET' : 'POST'),
        Uri.parse('$root/api/$path'),
      );
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      if (bytes != null) {
        req.headers.set('Content-Type', 'image/jpeg');
        req.add(bytes);
      } else if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(
        Duration(seconds: path == 'connections/llm/test' ? 55 : 35),
      );
      if ([401, 403].contains(res.statusCode))
        throw const FormatException('服务令牌无效或权限不足');
      if (res.statusCode >= 300)
        throw FormatException('nanoMuse 请求失败（${res.statusCode}），请检查地址和服务版本');
      final data = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 20));
      return jsonDecode(data);
    } finally {
      client.close(force: true);
    }
  }

  static String providerBase(String endpoint) {
    gatewayRoot(endpoint);
    final uri = Uri.parse(endpoint.trim());
    const suffix = '/chat/completions';
    if (!uri.path.endsWith(suffix)) {
      throw const FormatException('仅支持 Chat Completions 模型');
    }
    return uri
        .replace(path: uri.path.substring(0, uri.path.length - suffix.length))
        .toString();
  }

  Future<Packet> serverModel() async {
    final value = (await request('connections'))['llm'];
    if (value is! Packet || value['model'] is! String) {
      throw const FormatException('服务未返回模型配置，请确认 nanoMuse 版本');
    }
    return value;
  }

  Future<Packet> setServerModel(
    String endpoint,
    String model,
    String key,
  ) async {
    gatewayRoot(root);
    if (key.trim().isEmpty || model.trim().isEmpty) {
      throw const FormatException('请先在手机端配置模型和密钥');
    }
    final base = providerBase(endpoint);
    final result = await request(
      'connections/llm',
      method: 'PUT',
      body: {
        'provider': 'openai',
        'base_url': base,
        'model': model.trim(),
        'api_key': key.trim(),
        'proxy': '',
        'tool_mode': 'auto',
      },
    );
    if (result is! Packet ||
        result['model'] != model.trim() ||
        result['key_source'] != 'vault') {
      throw const FormatException('未能确认密钥已保存，请刷新后核对');
    }
    return result;
  }

  Future<int> testServerModel() async {
    final test = await request('connections/llm/test', method: 'POST');
    if (test is! Packet ||
        test['ok'] != true ||
        (test['reply'] ?? '').toString().trim().isEmpty) {
      throw const FormatException('模型没有正常回复，请检查小主机网络、模型权限或余额');
    }
    return test['ms'] as int;
  }

  Future<List> threads() async => await request('threads') as List;
  Future<String> create(String title) async =>
      (await request('threads', body: {'title': title}))['id'];
  String path(String id) => 'threads/${ApiClient.segment(id)}';
  Future<void> rename(String id, String title) async {
    await request(path(id), method: 'PATCH', body: {'title': title});
  }

  Future<Packet> timeline(String id) async =>
      await request('${path(id)}/events?limit=100');
  Future<String> send(String id, String text, List<String> images) async {
    final files = <String>[];
    for (final data in images) {
      final upload = await request(
        'files/upload?name=pacai-${DateTime.now().microsecondsSinceEpoch}.jpg',
        bytes: base64Decode(data),
      );
      files.add(upload['path']);
    }
    final result = await request(
      '${path(id)}/send',
      body: {'text': text, 'language': 'zh', 'files': files},
    );
    return result['event']['id'];
  }

  Future<void> decide(String id, bool approved) async {
    await request(
      'approvals/${ApiClient.segment(id)}',
      body: {'approved': approved, 'scope': 'once'},
    );
  }
}
