part of 'main.dart';

const presets = <(String, String, String)>[
  ('Hermes Agent', '', ''),
  (
    'OpenAI · GPT-5 mini',
    'https://api.openai.com/v1/chat/completions',
    'gpt-5-mini',
  ),
  (
    'OpenAI · GPT-4.1 mini',
    'https://api.openai.com/v1/chat/completions',
    'gpt-4.1-mini',
  ),
  (
    'DeepSeek · V4 Flash',
    'https://api.deepseek.com/chat/completions',
    'deepseek-v4-flash',
  ),
  (
    'DeepSeek · V4 Pro',
    'https://api.deepseek.com/chat/completions',
    'deepseek-v4-pro',
  ),
  (
    '通义千问 · Plus',
    'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions',
    'qwen-plus',
  ),
  (
    'Google · Gemini 2.5 Flash',
    'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
    'gemini-2.5-flash',
  ),
  (
    'OpenRouter · Claude Sonnet 4.6',
    'https://openrouter.ai/api/v1/chat/completions',
    'anthropic/claude-sonnet-4.6',
  ),
  ('自定义兼容接口', '', ''),
];
const effortNames = {
  'auto': '默认',
  'none': '关闭',
  'low': '低',
  'medium': '中',
  'high': '高',
  'max': '极高',
};
List<String> levels(String type, String model) {
  if (type == 'hermes') return ['auto', 'none', 'low', 'medium', 'high', 'max'];
  if (model.startsWith('deepseek-v4')) return ['auto', 'none', 'high', 'max'];
  if (model.startsWith('gpt-5') ||
      RegExp(r'^o[134]').hasMatch(model) ||
      type == 'custom')
    return ['auto', 'low', 'medium', 'high'];
  return ['auto'];
}

Data optionsFor(Map profile) {
  final effort = profile['effort'] ?? 'auto';
  if (profile['mode'] == 'hermes') {
    return {
      if ((profile['route'] ?? '').isNotEmpty) 'model': profile['route'],
      if (effort != 'auto')
        'model_options': {
          'reasoning': {
            'enabled': effort != 'none',
            if (effort != 'none') 'effort': effort,
          },
        },
    };
  }
  if (effort == 'auto') return {};
  if (profile['model'].toString().startsWith('deepseek-v4'))
    return {
      'thinking': {'type': effort == 'none' ? 'disabled' : 'enabled'},
      if (effort != 'none') 'reasoning_effort': effort,
    };
  return {'reasoning_effort': effort};
}

extension Profiles on _StudioState {
  List get profiles => config['profiles'] ?? [];
  String profileLabel(Map p) => p['name'] ?? p['model'] ?? '离线体验';
  Future<void> switchProfile(Map row, {bool remove = false}) async {
    if (busy || saving) {
      notice('请先结束当前操作');
      return;
    }
    if (remove && !await confirm('移除「${profileLabel(row)}」及其密钥？')) return;
    saving = true;
    await call(remove ? 'remove' : 'activate', {'id': row['id']});
  }

  Widget profileTile(Map row, BuildContext c) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      row['id'] == config['id'] ? Icons.check_circle : Icons.circle_outlined,
      color: lime,
    ),
    title: Text(
      profileLabel(row),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Text(
      '${Uri.tryParse(row["url"])?.host}  ·  思考${effortNames[row["effort"] ?? "auto"]}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    onTap: () {
      Navigator.pop(c);
      if (row['id'] != config['id']) switchProfile(row);
    },
    trailing: PopupMenuButton<String>(
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'edit', child: Text('编辑与测试')),
        const PopupMenuItem(value: 'remove', child: Text('移除连接')),
      ],
      onSelected: (v) {
        Navigator.pop(c);
        if (v == 'edit') {
          editModel(row);
        } else {
          switchProfile(row, remove: true);
        }
      },
    ),
  );
  void models() {
    if (busy || saving) {
      notice('请先结束当前操作');
      return;
    }
    sheet(
      '模型与连接',
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profiles.isNotEmpty) ...[
            Text('已保存 · 轻点切换并新建对话', style: style(13, muted)),
            for (final p in profiles) profileTile(p, c),
            gap,
          ],
          Text('添加连接', style: style(14, lime, FontWeight.w600)),
          const SizedBox(height: 6),
          for (final (i, p) in presets.indexed)
            ListTile(
              leading: Icon(
                i == 0 ? Icons.hub_outlined : Icons.auto_awesome_outlined,
                color: i == 0 ? lime : Colors.white70,
              ),
              contentPadding: EdgeInsets.zero,
              title: Text(p.$1),
              trailing: const Icon(Icons.add_circle_outline),
              onTap: () {
                Navigator.pop(c);
                editModel(null, i);
              },
            ),
          Text('预设只包含地址与模型名。需使用自己的密钥，模型可用性以服务商为准。', style: style(12, muted)),
        ],
      ),
    );
  }

  void editModel(Map? old, [int index = 0]) {
    final preset = presets[index];
    final agent = old == null ? index == 0 : old['mode'] == 'hermes';
    final mode = agent ? 'hermes' : 'chat';
    var name =
        old?['name'] ??
        (old != null
            ? profileLabel(old)
            : index == presets.length - 1
            ? ''
            : preset.$1);
    var address = old?['url']?.toString() ?? preset.$2;
    String model = old == null
        ? preset.$3
        : agent
        ? old['route'] ?? ''
        : old['model'];
    String key = '', report = '', effort = old?['effort'] ?? 'auto';
    bool loading = false, verified = false;
    List<String> routes = [];
    final type = agent
        ? 'hermes'
        : (old?['custom'] == true || index == presets.length - 1)
        ? 'custom'
        : 'chat';
    sheet(
      old == null ? '添加模型' : '编辑模型',
      (ctx) => StatefulBuilder(
        builder: (c, redraw) {
          void reset() {
            report = '';
            verified = false;
          }

          Widget field(
            String label,
            String initial,
            ValueChanged<String> change, {
            bool password = false,
            String? hint,
          }) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              key: ValueKey(
                label == '网关模型（可选）' ? '$label${routes.indexOf(model)}' : label,
              ),
              initialValue: initial,
              enabled: !loading,
              style: style(15),
              autocorrect: false,
              enableSuggestions: false,
              obscureText: password,
              decoration: InputDecoration(labelText: label, hintText: hint),
              onChanged: (v) {
                redraw(() {
                  reset();
                  change(v.trim());
                });
              },
            ),
          );
          final choices = levels(type, model);
          if (!choices.contains(effort)) effort = 'auto';
          Future<void> submit(bool save) async {
            redraw(() {
              reset();
              loading = true;
            });
            Hermes? api;
            try {
              var url = agent
                  ? gatewayRoot(address)
                  : address.replaceFirst(RegExp(r'/+$'), '');
              gatewayRoot(url);
              if (!agent && url.endsWith('/v1')) url += '/chat/completions';
              if (!agent && model.isEmpty)
                throw const FormatException('请填写模型名称');
              var secret = key;
              if (secret.isEmpty && old != null && url == old['url'])
                secret =
                    await _StudioState.platform.invokeMethod<String>(
                      'profileKey',
                      {'url': url, 'id': old['id'], 'mode': mode},
                    ) ??
                    '';
              if (secret.isEmpty || secret.contains(RegExp(r'\s')))
                throw const FormatException('请填写有效密钥，更换地址后需重新输入');
              final info = <String, dynamic>{
                'mode': mode,
                'model': agent ? 'Hermes Agent' : model,
                'url': url,
                'name': name.toString().isEmpty
                    ? model.isEmpty
                          ? 'Hermes Agent'
                          : model
                    : name,
                'effort': effort,
                'custom': type == 'custom',
                if (agent) 'route': model,
                if (old != null) 'id': old['id'],
              };
              if (!ctx.mounted) return;
              if (save) {
                saving = true;
                call('save', {...info, 'key': secret});
                Navigator.pop(ctx);
                return;
              }
              final clock = Stopwatch()..start();
              api = Hermes(url, secret);
              if (agent) {
                final cap = await api.probe();
                routes = (await api.list(
                  '/v1/models',
                )).map((row) => row['id'].toString()).toList();
                report = '网关已连接 · ${cap["model"] ?? "Hermes"} · 支持任务查询';
              } else {
                final res = await api.request(
                  '',
                  body: {
                    'model': model,
                    'messages': [
                      {'role': 'user', 'content': 'Reply with only OK.'},
                    ],
                    'stream': false,
                    ...optionsFor(info),
                  },
                );
                final choices = res['choices'];
                if (choices is! List ||
                    choices.isEmpty ||
                    choices.first['message']?['content']
                            ?.toString()
                            .trim()
                            .isNotEmpty !=
                        true)
                  throw const FormatException('接口未返回有效内容，请核对模型名及思考参数');
                report = '模型响应正常 · ${res['model'] ?? model}';
              }
              verified = true;
              report += ' · ${clock.elapsedMilliseconds} ms';
            } catch (e) {
              report = friendly(e);
            } finally {
              api?.close();
              if (ctx.mounted) redraw(() => loading = false);
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                agent ? 'HERMES  /  AGENT' : 'CHAT COMPLETIONS',
                style: style(12, lime, FontWeight.w600),
              ),
              gap,
              field('显示名称', name.toString(), (v) => name = v),
              field(
                agent ? 'HTTPS 网关地址' : 'HTTPS 接口地址',
                address,
                (v) {
                  address = v;
                  routes = [];
                },
                hint: agent ? 'https://hermes.example.com' : null,
              ),
              field(
                agent ? 'API_SERVER_KEY' : 'API Key',
                '',
                (v) => key = v,
                password: true,
                hint: old == null ? '保存在 iOS 钥匙串' : '同一地址留空沿用密钥',
              ),
              field(
                agent ? '网关模型（可选）' : '模型名称',
                model,
                (v) => model = v,
                hint: agent ? '留空使用网关默认模型' : null,
              ),
              if (routes.isNotEmpty)
                Wrap(
                  spacing: 6,
                  children: [
                    for (final route in routes)
                      ActionChip(
                        label: Text(route),
                        onPressed: () => redraw(() {
                          model = route;
                          reset();
                        }),
                      ),
                  ],
                ),
              Text('思考强度', style: style(15, Colors.white, FontWeight.w600)),
              Wrap(
                spacing: 7,
                children: [
                  for (final value in choices)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(effortNames[value]!),
                      selected: value == effort,
                      onSelected: loading
                          ? null
                          : (_) => redraw(() {
                              effort = value;
                              reset();
                            }),
                    ),
                ],
              ),
              Text(
                choices.length == 1
                    ? '该预设使用服务商默认推理设置。'
                    : '默认不传思考参数。更高强度可能增加耗时和费用，取决于模型支持。',
                style: style(12, muted),
              ),
              gap,
              Text(
                agent
                    ? '测试读取网关能力和模型列表，不执行任务。仅连接可信的 Hermes API Server。'
                    : '测试会向上方地址发送一条简短请求，不附带聊天记录，可能产生费用。',
                style: style(13, muted),
              ),
              if (report.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    report,
                    style: style(14, verified ? lime : Colors.orangeAccent),
                  ),
                ),
              gap,
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: loading ? null : () => submit(false),
                      child: Text(
                        loading
                            ? '测试中…'
                            : agent
                            ? '测试连接'
                            : '测试模型',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: loading ? null : () => submit(true),
                      child: const Text('保存并使用'),
                    ),
                  ),
                ],
              ),
              if (agent)
                const ExpansionTile(
                  title: Text('如何连接 Hermes？'),
                  children: [
                    SelectableText(
                      '在主机 ~/.hermes/.env 启用 API_SERVER_ENABLED=true，设置 API_SERVER_KEY 并启动 hermes gateway。默认端口 8642，请使用手机能访问的可信 HTTPS 地址。',
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
