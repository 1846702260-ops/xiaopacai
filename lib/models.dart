part of 'legacy.dart';

const presets = <(String, String, String)>[
  ('Hermes Agent', '', ''),
  ('OpenAI', 'https://api.openai.com/v1/chat/completions', ''),
  ('DeepSeek', 'https://api.deepseek.com/chat/completions', ''),
  (
    '阿里云 · 通义千问',
    'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions',
    '',
  ),
  (
    'Google · Gemini',
    'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
    '',
  ),
  ('OpenRouter', 'https://openrouter.ai/api/v1/chat/completions', ''),
  ('月之暗面 · Kimi', 'https://api.moonshot.cn/v1/chat/completions', ''),
  ('硅基流动', 'https://api.siliconflow.cn/v1/chat/completions', ''),
  ('智谱 AI', 'https://open.bigmodel.cn/api/paas/v4/chat/completions', ''),
  ('自定义兼容接口', '', ''),
];
String chatUrl(String input) {
  gatewayRoot(input);
  final url = input.trim().replaceFirst(RegExp(r'/+$'), '');
  if (url.endsWith('/chat/completions')) return url;
  if (url.endsWith('/models'))
    return url.substring(0, url.length - 6) + 'chat/completions';
  return url + (Uri.parse(url).path.isEmpty ? '/v1' : '') + '/chat/completions';
}

String listUrl(String url, bool agent) => agent
    ? '$url/v1/models'
    : url.replaceFirst(RegExp(r'/chat/completions$'), '/models');
List<String> modelIds(Map response) {
  final rows = response['data'] ?? response['models'];
  if (rows is! List) throw const FormatException('没有找到模型列表，可手动填写模型 ID');
  final ids = <String>{};
  for (final row in rows) {
    final id = row is Map ? row['id'] ?? row['name'] : row;
    if (id is String && id.trim().isNotEmpty)
      ids.add(id.trim().replaceFirst(RegExp('^models/'), ''));
  }
  if (ids.isEmpty) throw const FormatException('未返回模型，请确认账号权限或手动填写');
  return ids.toList()..sort();
}

Future<List<String>> discoverModels(String url, String secret) async {
  final client = Hermes(url, secret);
  try {
    return modelIds(await client.request(''));
  } finally {
    client.close();
  }
}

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
  String profileLabel(Map p) {
    final title = p['name'] ?? p['model'] ?? '离线体验';
    final id = p['mode'] == 'hermes' ? p['route'] : p['model'];
    return id is String && id.isNotEmpty && !title.toString().contains(id)
        ? '$title · $id'
        : title;
  }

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
          if (row['mode'] == 'nano') {
            museSetup(row);
          } else {
            editModel(row);
          }
        } else {
          switchProfile(row, remove: true);
        }
      },
    ),
  );
  void newModelChat() {
    final draft = input.value;
    final images = List.of(photos);
    final quote = replyQuote;
    open();
    input.value = draft;
    photos.addAll(images);
    replyQuote = quote;
    refresh();
  }

  void chooseModel() {
    if (busy || saving) return;
    sheet(
      '切换模型',
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fullEdition)
            ListTile(
              leading: Icon(Icons.auto_awesome_outlined, color: lime),
              title: const Text('智能对话'),
              subtitle: Text(agentModel.isEmpty ? '配置智能对话模型' : agentModel),
              trailing: IconButton(
                tooltip: '选择智能对话模型',
                icon: const Icon(Icons.tune),
                onPressed: () {
                  Navigator.pop(c);
                  launchNative('chatModel');
                },
              ),
              onTap: () {
                Navigator.pop(c);
                launchNative(
                  agentModel.isEmpty
                      ? 'models'
                      : input.text.trim().isEmpty
                      ? 'chat'
                      : 'draft:${input.text}',
                );
              },
            ),
          Text(
            profiles.isEmpty
                ? (photos.isEmpty
                      ? '当前为离线体验，添加连接后即可在这里切换。'
                      : '发送图片需要支持视觉的模型，连接后可继续编辑。')
                : '切换后新建对话，保留草稿和附件。',
            style: style(14, muted),
          ),
          for (final p in profiles) profileTile(p, c),
          gap,
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.pop(c);
              models();
            },
            icon: const Icon(Icons.add),
            label: const Text('添加或管理模型'),
          ),
        ],
      ),
    );
  }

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
          if (fullEdition)
            nativeLinks([
              'providers',
              'chatModel',
              'models',
              'media',
              'usage',
              'setup',
            ], modal: c),
          Text('选择服务商', style: style(14, lime, FontWeight.w600)),
          const SizedBox(height: 6),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.bubble_chart_outlined, color: lime),
            title: const Text('nanoMuse'),
            trailing: const Icon(Icons.add_circle_outline),
            onTap: () {
              Navigator.pop(c);
              museSetup();
            },
          ),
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
          Text('填写密钥后从服务商获取模型列表。仅向信任的服务提供密钥。', style: style(12, muted)),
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
    Timer? debounce;
    int generation = 0, revision = 0;
    bool fetching = false;
    String discovery = '', filter = '';
    String endpoint() => agent ? gatewayRoot(address) : chatUrl(address);
    Future<String> credential(String url) async {
      var secret = key;
      if (secret.isEmpty && old != null && url == old['url']) {
        secret =
            await _StudioState.platform.invokeMethod<String>('profileKey', {
              'url': url,
              'id': old['id'],
              'mode': mode,
            }) ??
            '';
      }
      if (secret.isEmpty || secret.contains(RegExp(r'\s')))
        throw const FormatException('请填写有效密钥，更换地址后需重新输入');
      return secret;
    }

    final type = agent
        ? 'hermes'
        : (old?['custom'] == true || index == presets.length - 1)
        ? 'custom'
        : 'chat';
    sheet(
      old == null ? '添加连接' : '编辑连接',
      (ctx) => StatefulBuilder(
        builder: (c, redraw) {
          void reset() {
            report = '';
            verified = false;
          }

          Future<void> fetch() async {
            debounce?.cancel();
            final ticket = ++generation;
            redraw(() {
              fetching = true;
              routes = [];
              reset();
              discovery = '正在获取模型…';
            });
            try {
              final url = endpoint();
              final secret = await credential(url);
              if (!c.mounted || ticket != generation) return;
              final ids = await widget.discovery(listUrl(url, agent), secret);
              if (!c.mounted || ticket != generation) return;
              routes = ids;
              discovery = '已获取 ${ids.length} 个模型 · 点选下方型号';
              if (!agent && model.isNotEmpty && !ids.contains(model)) {
                discovery = '已获取 ${ids.length} 个模型 · 当前 ID 不在列表中，建议重新选择';
              }
              if (!agent && ids.length == 1 && model.isEmpty) {
                model = ids.first;
                discovery = '已选择 $model';
                revision++;
              }
            } catch (e) {
              if (c.mounted && ticket == generation)
                discovery = '${friendly(e)} · 可手动填写模型 ID';
            } finally {
              if (c.mounted && ticket == generation)
                redraw(() => fetching = false);
            }
          }

          void invalidate() {
            generation++;
            debounce?.cancel();
            fetching = false;
            routes = [];
            filter = '';
            discovery = '';
          }

          void selectId(String id) {
            FocusScope.of(c).unfocus();
            redraw(() {
              model = id;
              revision++;
              effort = 'auto';
              discovery = '已选择 $id';
              reset();
            });
          }

          void choose() {
            filter = '';
            sheet(
              '选择模型',
              (dialog) => StatefulBuilder(
                builder: (dialog, update) {
                  final matches = routes
                      .where(
                        (id) => id.toLowerCase().contains(filter.toLowerCase()),
                      )
                      .toList();
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: '搜索模型 ID',
                        ),
                        onChanged: (v) => update(() => filter = v.trim()),
                      ),
                      SizedBox(
                        height: MediaQuery.sizeOf(dialog).height * .41,
                        child: matches.isEmpty
                            ? const Center(child: Text('没有匹配的模型'))
                            : ListView.builder(
                                itemCount: matches.length,
                                itemBuilder: (_, i) => ListTile(
                                  title: Text(matches[i]),
                                  selected: matches[i] == model,
                                  onTap: () {
                                    Navigator.pop(dialog);
                                    if (c.mounted) selectId(matches[i]);
                                  },
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
            );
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
              key: ValueKey(label.contains('模型') ? '$label$revision' : label),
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
              debounce?.cancel();
              generation++;
              fetching = false;
              if (discovery == '正在获取模型…') discovery = '';
              final url = endpoint();
              if (!agent && model.isEmpty)
                throw const FormatException('请先选择或填写模型 ID');
              final secret = await credential(url);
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
                try {
                  final result = await _StudioState.platform
                      .invokeMethod<String>('saveProfile', {
                        ...info,
                        'key': secret,
                      });
                  if (result != 'ok')
                    throw FormatException(result ?? '未能保存，请重试');
                  if (!mounted) return;
                  if (ctx.mounted) Navigator.pop(ctx);
                  newModelChat();
                  await call('load');
                  notice('已保存 · ${profileLabel(info)}');
                } finally {
                  saving = false;
                }
                return;
              }
              final clock = Stopwatch()..start();
              api = Hermes(url, secret);
              if (agent) {
                final cap = await api.probe();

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
                agent ? 'HERMES  /  AGENT' : '兼容 Chat Completions',
                style: style(12, lime, FontWeight.w600),
              ),
              gap,
              field('显示名称', name.toString(), (v) => name = v),
              field(
                agent ? 'HTTPS 网关地址' : 'HTTPS 接口地址',
                address,
                (v) {
                  address = v;
                  invalidate();
                },
                hint: agent ? 'https://hermes.example.com' : null,
              ),
              field(
                agent ? 'API_SERVER_KEY' : 'API Key',
                '',
                (v) {
                  key = v;
                  invalidate();
                  if (key.isNotEmpty && address.isNotEmpty) {
                    debounce = Timer(const Duration(milliseconds: 850), () {
                      if (c.mounted) fetch();
                    });
                  }
                },
                password: true,
                hint: old == null ? '保存在 iOS 钥匙串' : '同一地址留空沿用密钥',
              ),
              Text('填写密钥后自动向上方地址查询模型，不发送聊天记录。', style: style(12, muted)),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: fetching || loading
                        ? null
                        : () {
                            FocusScope.of(c).unfocus();
                            fetch();
                          },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(fetching ? '获取中…' : '获取模型'),
                  ),
                  if (routes.length > 4)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: loading ? null : choose,
                        child: Text('搜索全部 · ${routes.length}'),
                      ),
                    ),
                ],
              ),
              if (discovery.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    discovery,
                    style: style(
                      12,
                      routes.isEmpty && !fetching ? Colors.orangeAccent : muted,
                    ),
                  ),
                ),
              if (routes.isNotEmpty) ...[
                Material(
                  color: Colors.white.withValues(alpha: .055),
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final id in routes.take(4))
                        ListTile(
                          key: ValueKey('route-$id'),
                          dense: true,
                          selected: id == model,
                          selectedTileColor: lime.withValues(alpha: .10),
                          leading: Icon(
                            id == model
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 20,
                            color: id == model ? lime : muted,
                          ),
                          title: Text(
                            id,
                            style: style(15, id == model ? lime : Colors.white),
                          ),
                          onTap: loading ? null : () => selectId(id),
                        ),
                      if (routes.length > 4)
                        TextButton(
                          onPressed: loading ? null : choose,
                          child: Text('查看其余 ${routes.length - 4} 个型号'),
                        ),
                    ],
                  ),
                ),
                gap,
              ],
              field(
                agent ? '网关模型（可选）' : '模型 ID',
                model,
                (v) {
                  model = v;
                  if (routes.isNotEmpty) discovery = '已获取 ${routes.length} 个模型';
                },
                hint: agent ? '留空使用网关默认模型' : '从列表选择或手动输入',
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
    ).whenComplete(() {
      generation++;
      debounce?.cancel();
    });
  }
}
