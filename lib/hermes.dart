import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef Packet = Map<String, dynamic>;
String gatewayRoot(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment)
    throw const FormatException('请填写 HTTPS 网关地址，不含密钥或查询参数');
  return uri
      .toString()
      .replaceFirst(RegExp(r'/+$'), '')
      .replaceFirst(RegExp(r'/v1(?:/chat/completions|/runs)?$'), '');
}

String friendly(Object e) {
  if (e is SocketException) return '无法连接网关，请检查网络、地址与端口';
  if (e is HandshakeException) return '证书校验失败，请使用受信任的 HTTPS 地址';
  if (e is TimeoutException) return '网关响应超时，请检查服务或稍后刷新';
  if (e is FormatException) return e.message;
  if (e is HttpException) return e.message;
  return '服务没有返回有效数据';
}

class Hermes {
  final String root, key;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12);
  Hermes(this.root, this.key);
  void close() => _client.close(force: true);
  static String segment(String value) {
    if (value.isEmpty || value == '.' || value == '..')
      throw const FormatException('无效的资源编号');
    return Uri.encodeComponent(value);
  }

  Future<HttpClientResponse> _open(
    String path, {
    Packet? body,
    String? requestId,
    bool events = false,
  }) async {
    if (key.isEmpty) throw const FormatException('请先填写网关密钥 API_SERVER_KEY');
    final req = await _client.openUrl(
      body == null ? 'GET' : 'POST',
      Uri.parse('$root$path'),
    );
    req.followRedirects = false;
    req.headers.set('Authorization', 'Bearer $key');
    req.headers.set(
      'Accept',
      events ? 'text/event-stream' : 'application/json',
    );
    if (requestId != null) req.headers.set('Idempotency-Key', requestId);
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(body)));
    }
    final response = await req.close().timeout(const Duration(seconds: 35));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final code = response.statusCode;
      final message = switch (code) {
        400 || 422 => '请求参数不受支持，请检查模型 ID 或使用默认思考强度',
        402 => '账号余额不足',
        401 || 403 => '密钥无效或当前账号没有权限',
        404 => '未找到接口或资源，请核对服务地址和模型 ID',
        409 => '会话正被占用，或任务状态已改变',
        429 => '已达限流或配额，请稍后重试',
        >= 300 && < 400 => '拒绝转发密钥，请直接填写最终地址',
        _ => '服务请求失败，请检查服务状态',
      };
      throw HttpException('$code · $message');
    }
    return response;
  }

  Future<Packet> request(String path, {Packet? body, String? requestId}) async {
    final res = await _open(path, body: body, requestId: requestId);
    final raw = await utf8.decoder
        .bind(res)
        .join()
        .timeout(const Duration(seconds: 30));
    if (raw.trim().isEmpty) return {};
    dynamic obj;
    try {
      obj = jsonDecode(raw);
    } on FormatException {
      throw const HttpException('未返回有效 JSON，请核对 API 地址');
    }
    if (obj is Map && obj['error'] != null)
      throw const HttpException('服务返回错误，请核对模型、权限和参数');
    if (obj is! Packet) throw const HttpException('服务未返回 JSON 对象');
    return obj;
  }

  Future<Packet> probe() async {
    final models = await request('/v1/models');
    if (models['data'] is! List) throw const HttpException('请检查模型接口');
    final result = await request('/v1/capabilities');
    final features = result['features'];
    if (features is! Map || features['run_status'] != true)
      throw const HttpException('该网关不支持 Runs，请升级 Hermes 或使用通用模式');
    return result;
  }

  Future<List<Packet>> list(String path) async {
    final res = await request(path);
    if (res['data'] is! List) throw const HttpException('无法读取资源列表');
    return (res['data'] as List).whereType<Packet>().toList();
  }

  String path(String id) => '/v1/runs/${segment(id)}';
  Future<Packet> control(String id, String action, Packet body) =>
      request('${path(id)}/$action', body: body);
  Stream<Packet> events(String id) async* {
    final res = await _open('${path(id)}/events', events: true);
    await for (final line
        in res
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .timeout(const Duration(seconds: 65))) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data == '[DONE]') return;
      if (data.isNotEmpty) yield jsonDecode(data) as Packet;
    }
  }
}
