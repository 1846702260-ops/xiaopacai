part of 'main.dart';

const museSections = {
  'threads': '远程会话',
  'feed': '动态',
  'ideas': '点子',
  'goals': '目标',
  'memory': '长期记忆',
  'reminders': '提醒',
  'skills': '技能',
  'files': '工作区文件',
};

extension MuseFeatures on _StudioState {
  bool get isMuse => config['mode'] == 'nano';
  bool get museBound =>
      current['museRoot'] == null ||
      (isMuse &&
          current['museRoot'] == config['url'] &&
          current['museProfile'] == config['id']);
  Future<String> museKey(Map row) async =>
      await _StudioState.platform.invokeMethod<String>('profileKey', {
        'mode': 'nano',
        'id': row['id'],
        'url': row['url'],
      }) ??
      '';
  Future<NanoMuse> museApi() async {
    if (!isMuse) throw const FormatException('请切换至 nanoMuse 连接');
    final row = config;
    return NanoMuse(row['url'], await museKey(row));
  }

  void museSetup([Map? old]) {
    if (busy || saving) {
      notice('请先结束当前操作');
      return;
    }
    String root = old?['url'] ?? '', key = '', report = '';
    bool working = false;
    sheet(
      '连接 nanoMuse',
      (c) => StatefulBuilder(
        builder: (c, update) {
          Future<void> check(bool save) async {
            if (working) return;
            FocusScope.of(c).unfocus();
            update(() {
              working = true;
              report = '正在验证会话权限…';
            });
            try {
              final url = gatewayRoot(root);
              final secret = key.isNotEmpty
                  ? key
                  : old != null && old['url'] == url
                  ? await museKey(old)
                  : '';
              final api = NanoMuse(url, secret);
              final list = await api.threads();
              if (!c.mounted) return;
              report = '已连接 · ${list.length} 个会话';
              if (!save) return;
              final result = await _StudioState.platform
                  .invokeMethod<String>('saveProfile', {
                    if (old != null) 'id': old['id'],
                    'name': 'nanoMuse',
                    'mode': 'nano',
                    'url': url,
                    'model': 'nanoMuse',
                    'key': secret,
                  });
              if (result != 'ok') throw FormatException(result ?? '保存失败');
              if (!mounted) return;
              if (c.mounted) Navigator.pop(c);
              newModelChat();
              await call('load');
              notice('已连接 nanoMuse，新消息将在独立旁聊中发送');
            } catch (e) {
              report = friendly(e);
            } finally {
              if (c.mounted) update(() => working = false);
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '使用自托管的 nanoMuse App 服务。模型和工具由服务端管理，令牌存入系统钥匙串。',
                style: style(14, muted),
              ),
              gap,
              TextFormField(
                enabled: !working,
                initialValue: root,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'HTTPS 服务根地址',
                  hintText: 'https://muse.example.com',
                ),
                onChanged: (v) => update(() {
                  root = v.trim();
                  report = '';
                }),
              ),
              gap,
              TextField(
                enabled: !working,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'NANOMUSE_SERVER_TOKEN',
                  hintText: old == null ? '服务令牌' : '同地址留空沿用',
                ),
                onChanged: (v) => update(() {
                  key = v.trim();
                  report = '';
                }),
              ),
              gap,
              if (report.isNotEmpty) Text(report, style: style(14, lime)),
              gap,
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: working ? null : () => check(false),
                      child: const Text('测试连接'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: working ? null : () => check(true),
                      child: const Text('保存并使用'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void renameMuse() {
    final chat = current, profile = config;
    final id = chat['thread'] as String;
    editText('重命名远程会话', chat['title'] ?? '', (title) async {
      if (config != profile || chat != current || !museBound) return;
      try {
        final api = await museApi();
        await api.rename(id, title);
        if (!mounted) return;
        chat['title'] = title;
        persist();
        refresh();
        notice('远程会话名称已更新');
      } catch (e) {
        if (mounted) notice(friendly(e));
      }
    });
  }

  Future<void> servicePreferences() async {
    final connection = config;
    if (!isMuse) {
      museHub();
      return;
    }
    try {
      final api = await museApi();
      final data = await api.request('settings') as Map;
      if (!mounted || config != connection) return;
      final profile = data['profile'] as Map;
      var level = profile['proactivity'] ?? 'default';
      String quiet = profile['quiet_hours'] ?? '',
          name = profile['user_name'] ?? '';
      bool thinking = data['agent']['show_thinking'] == true,
          syncIdentity = false,
          saving = false;
      String problem = '';
      await sheet(
        '智能体与主动陪伴',
        (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            Future<void> save() async {
              if (saving || config != connection) return;
              if (quiet.isNotEmpty &&
                  !RegExp(
                    r'^([01]\d|2[0-3]):[0-5]\d-([01]\d|2[0-3]):[0-5]\d$',
                  ).hasMatch(quiet)) {
                update(() => problem = '请按 22:00-08:00 填写，或留空关闭');
                return;
              }
              update(() {
                saving = true;
                problem = '';
              });
              try {
                await api.request(
                  'settings',
                  method: 'PUT',
                  body: {
                    'profile': {
                      'user_name': name,
                      'proactivity': level,
                      'quiet_hours': quiet,
                      if (syncIdentity) ...{'name': petName, 'style': persona},
                    },
                    'show_thinking': thinking,
                  },
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) notice('服务设置已更新');
              } catch (e) {
                if (ctx.mounted)
                  update(() {
                    saving = false;
                    problem = friendly(e);
                  });
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${data["llm"]["provider"]} · ${data["llm"]["model"]}',
                  style: style(14, lime),
                ),
                gap,
                Text('主动联系频率', style: style(16)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final e in const {
                      'off': '关闭',
                      'low': '低',
                      'default': '标准',
                      'high': '高',
                    }.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: level == e.key,
                        onSelected: saving
                            ? null
                            : (_) => update(() => level = e.key),
                      ),
                  ],
                ),
                gap,
                TextFormField(
                  enabled: !saving,
                  initialValue: quiet,
                  decoration: const InputDecoration(
                    labelText: '免打扰 · 服务器时间',
                    hintText: '22:00-08:00',
                  ),
                  onChanged: (v) => quiet = v.trim(),
                ),
                gap,
                TextFormField(
                  enabled: !saving,
                  initialValue: name,
                  decoration: const InputDecoration(labelText: '希望怎么称呼你'),
                  onChanged: (v) => name = v.trim(),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('显示思考过程'),
                  value: thinking,
                  onChanged: saving ? null : (v) => update(() => thinking = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text('同步「$petName」的名字与人格'),
                  subtitle: const Text('保存时替换服务端名称与风格，影响同一服务的其他设备。'),
                  value: syncIdentity,
                  onChanged: saving
                      ? null
                      : (v) => update(() => syncIdentity = v),
                ),
                ExpansionTile(
                  title: Text('工具与权限 · ${(data["tools"] as List).length}'),
                  children: [
                    for (final tool in data['tools'])
                      ListTile(
                        title: Text(tool['name']),
                        subtitle: Text(tool['description'] ?? ''),
                        trailing: Text(tool['risk'] ?? ''),
                      ),
                  ],
                ),
                Text(
                  '主动消息由服务端生成，可能消耗模型额度。请在动态和主聊天中查看。',
                  style: style(13, muted),
                ),
                if (problem.isNotEmpty)
                  Text(problem, style: style(14, Colors.orangeAccent)),
                gap,
                FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(saving ? '正在保存…' : '保存到服务端'),
                ),
              ],
            );
          },
        ),
      );
    } catch (e) {
      if (mounted) notice(friendly(e));
    }
  }

  Widget homeModelTile(BuildContext c) => ListTile(
    leading: Icon(Icons.dns_outlined, color: lime),
    title: const Text('小主机默认模型'),
    subtitle: const Text('查看配置、同步模型与测试响应'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () {
      Navigator.pop(c);
      homeModel();
    },
  );

  void homeModel() {
    final server = config;
    if (!isMuse) return;
    final root = server['url'] as String;
    final local = profiles
        .whereType<Map>()
        .where((p) => p['mode'] == 'chat')
        .toList();
    Future<NanoMuse> client() async {
      if (config['id'] != server['id'] || config['url'] != root) {
        throw const FormatException('连接已变化，请重新打开');
      }
      return NanoMuse(root, await museKey(server));
    }

    Future<Packet> loadModel() async => (await client()).serverModel();
    late Future<Packet> snapshot = loadModel();
    bool working = false;
    String message = '';
    bool failed = false;
    sheet(
      '小主机默认模型',
      (ctx) => StatefulBuilder(
        builder: (c, update) {
          Future<void> run(Map? row) async {
            if (working) return;
            update(() {
              working = true;
              message = '';
              failed = false;
            });
            try {
              final api = await client();
              if (!c.mounted) return;
              if (row == null) {
                final ms = await api.testServerModel();
                message = '模型回复正常 · $ms 毫秒';
              } else {
                final base = NanoMuse.providerBase(row['url']);
                if (!await confirm(
                      '将「${row["model"]}」设为小主机默认模型？\n\n会将 $base 的 API Key 发送到 $root 的密钥库，替换默认连接并清除该模型的代理设置。后续远程聊天和使用默认模型的任务都会受影响。不会上传聊天记录。',
                      action: '同步并替换',
                    ) ||
                    !c.mounted)
                  return;
                final key = await _StudioState.platform.invokeMethod<String>(
                  'profileKey',
                  {'id': row['id'], 'mode': 'chat', 'url': row['url']},
                );
                if (!c.mounted) return;
                final saved = await api.setServerModel(
                  row['url'],
                  row['model'],
                  key ?? '',
                );
                snapshot = Future.value(saved);
                message = '已保存到小主机，请测试模型响应';
              }
            } catch (e) {
              failed = true;
              message = friendly(e);
            } finally {
              if (c.mounted) update(() => working = false);
            }
          }

          return FutureBuilder<Packet>(
            future: snapshot,
            builder: (c, state) {
              final data = state.data;
              final pending = state.connectionState != ConnectionState.done;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          Uri.parse(root).authority,
                          style: style(15, lime, FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        tooltip: '刷新配置',
                        onPressed: working || pending
                            ? null
                            : () => update(() {
                                snapshot = loadModel();
                                message = '';
                              }),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  if (pending || working) const LinearProgressIndicator(),
                  if (state.hasError)
                    Text(
                      friendly(state.error!),
                      style: style(14, Colors.redAccent),
                    ),
                  if (data != null) ...[
                    Text(
                      data['model'].toString(),
                      style: Theme.of(c).textTheme.titleLarge,
                    ),
                    Text(
                      '${data["base_url"] ?? ""}\n${const {"none": "未配置密钥", "missing": "密钥不可用", "config": "使用主机配置", "vault": "密钥已存入主机密钥库"}[data["key_source"]] ?? "请测试连接"}',
                      style: style(13, muted),
                    ),
                    gap,
                    FilledButton.tonalIcon(
                      onPressed: working || pending ? null : () => run(null),
                      icon: const Icon(Icons.speed),
                      label: const Text('测试小主机模型'),
                    ),
                    Text('发送一次简短请求，可能产生费用。', style: style(12, muted)),
                  ],
                  if (message.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        message,
                        style: style(14, failed ? Colors.redAccent : lime),
                      ),
                    ),
                  const Divider(height: 32),
                  Text('从手机同步', style: style(16, lime, FontWeight.w600)),
                  Text(
                    '仅同步所选模型、地址和密钥。手机直连设置和思考强度保持不变。',
                    style: style(13, muted),
                  ),
                  for (final p in local)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(profileLabel(p)),
                      subtitle: Text(Uri.parse(p['url']).authority),
                      trailing: const Icon(Icons.upload_outlined),
                      onTap: working || pending || data == null
                          ? null
                          : () => run(p),
                    ),
                  if (local.isEmpty)
                    TextButton(
                      onPressed: working
                          ? null
                          : () {
                              Navigator.pop(c);
                              models();
                            },
                      child: const Text('先在手机添加模型'),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  void museHub() {
    if (!isMuse) {
      if (profiles.any((p) => p['mode'] == 'nano')) {
        chooseModel();
      } else {
        museSetup();
      }
      return;
    }
    sheet(
      'nanoMuse',
      (c) => Column(
        children: [
          ListTile(
            leading: Icon(Icons.link, color: lime),
            title: Text(Uri.parse(config['url']).host),
            subtitle: const Text('连接设置与测试'),
            onTap: () {
              Navigator.pop(c);
              museSetup(config);
            },
          ),
          homeModelTile(c),
          ListTile(
            leading: Icon(Icons.tune, color: lime),
            title: const Text('智能体与主动陪伴'),
            subtitle: const Text('人格、联系频率、免打扰与工具权限'),
            onTap: () {
              Navigator.pop(c);
              servicePreferences();
            },
          ),
          for (final key in museSections.keys)
            ListTile(
              title: Text(museSections[key]!),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(c);
                museList(key);
              },
            ),
        ],
      ),
    );
  }

  Widget museCard(String key) => rowCard(
    Icons.bubble_chart_outlined,
    'nanoMuse · ${museSections[key]}',
    '查看服务端内容',
    () => museList(key),
  );
  Future<void> museList(String key) async {
    final title = museSections[key]!;
    Future<List> load() async {
      final data = await (await museApi()).request(key);
      return data is List ? data : data[key] as List;
    }

    var pending = load();
    sheet(
      'nanoMuse · $title',
      (c) => StatefulBuilder(
        builder: (c, update) {
          void reload() => update(() => pending = load());
          Future<void> add(String text) async {
            try {
              final api = await museApi();
              if (key == 'threads') {
                final id = await api.create(text);
                if (c.mounted) {
                  Navigator.pop(c);
                  openMuse(id, text);
                }
                return;
              }
              await api.request(
                key,
                body: switch (key) {
                  'goals' => {'title': text},
                  'reminders' => {'text': text, 'repeat': 'daily 08:00'},
                  _ => {'content': text, 'category': 'general'},
                },
              );
              if (c.mounted) reload();
            } catch (e) {
              if (c.mounted)
                showDialog<void>(
                  context: c,
                  builder: (d) => AlertDialog(
                    content: Text(friendly(e)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('关闭'),
                      ),
                    ],
                  ),
                );
            }
          }

          Widget row(Map item) {
            final name =
                (item['title'] ??
                        item['name'] ??
                        item['text'] ??
                        item['content'] ??
                        item['id'])
                    .toString();
            final detail = [
              item['detail'],
              item['description'],
              item['status'],
              item['next_at'],
              item['next_step'],
              item['path'],
              if (item['title'] != null) item['text'],
              if (item['busy'] == true) '运行中',
            ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(name, maxLines: 3, overflow: TextOverflow.ellipsis),
              subtitle: detail.isEmpty
                  ? null
                  : Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () {
                if (key == 'threads' || key == 'feed') {
                  Navigator.pop(c);
                  openMuse(
                    item['thread'] ?? item['id'],
                    item['thread_title'] ?? name,
                  );
                  return;
                }
                sheet(
                  title,
                  (d) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SelectableText(
                        [
                          name,
                          detail,
                          item['prompt'],
                        ].whereType<String>().join('\n\n'),
                      ),
                      gap,
                      if (['skills', 'ideas', 'files', 'goals'].contains(key))
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(d);
                            Navigator.pop(c);
                            composeDraft(
                              item['prompt'] ??
                                  (key == 'skills'
                                      ? '请使用「$name」技能，帮我'
                                      : key == 'files'
                                      ? '请查看工作区文件「${item["path"]}」并'
                                      : '请帮我推进目标「$name」'),
                            );
                          },
                          child: const Text('带入聊天'),
                        ),
                      if (key == 'goals' || key == 'memory')
                        TextButton(
                          onPressed: () async {
                            if (key == 'memory' &&
                                !await confirm('从 nanoMuse 删除这条记忆？'))
                              return;
                            try {
                              final api = await museApi();
                              await api.request(
                                '$key/${ApiClient.segment(item["id"])}',
                                method: key == 'memory' ? 'DELETE' : 'PATCH',
                                body: key == 'memory'
                                    ? null
                                    : {
                                        'status': item['status'] == 'done'
                                            ? 'active'
                                            : 'done',
                                      },
                              );
                              if (d.mounted) Navigator.pop(d);
                              if (c.mounted) reload();
                            } catch (e) {
                              if (mounted) notice(friendly(e));
                            }
                          },
                          child: Text(
                            key == 'memory'
                                ? '删除记忆'
                                : item['status'] == 'done'
                                ? '重新开启'
                                : '标记完成',
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          }

          return Column(
            children: [
              Row(
                children: [
                  if (['threads', 'memory', 'goals', 'reminders'].contains(key))
                    TextButton.icon(
                      onPressed: () => editText(
                        key == 'reminders' ? '每日 08:00（服务端）' : '新建$title',
                        '',
                        add,
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(key == 'reminders' ? '每日 08:00 提醒' : '新建'),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: '刷新',
                    onPressed: reload,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              FutureBuilder<List>(
                future: pending,
                builder: (c, snap) {
                  if (snap.hasError) return Text(friendly(snap.error!));
                  if (!snap.hasData) return const LinearProgressIndicator();
                  final rows = snap.data!;
                  if (rows.isEmpty)
                    return Padding(
                      padding: const EdgeInsets.all(30),
                      child: Text('暂无$title'),
                    );
                  return SizedBox(
                    height: MediaQuery.sizeOf(c).height * .52,
                    child: ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (_, i) => row(rows[i]),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> openMuse(String id, String name) async {
    if (busy) {
      notice('请先结束当前操作');
      return;
    }
    final profile = config;
    try {
      final timeline = await (await museApi()).timeline(id);
      if (!mounted || config != profile || busy) return;
      final events = timeline['events'] as List;
      final chat = history.firstWhere(
        (e) =>
            e['museProfile'] == config['id'] &&
            e['museRoot'] == config['url'] &&
            e['thread'] == id,
        orElse: () => <String, dynamic>{},
      );
      final old = {
        for (final m in chat['items'] ?? [])
          if (m['eid'] != null) m['eid']: pictures(m),
      };
      chat.addAll({
        'thread': id,
        if (id == 'main') 'main': true,
        'museProfile': config['id'],
        'museRoot': config['url'],
        'title': name,
        'items': [
          for (final e in events)
            if (['user', 'assistant'].contains(e['type']) && e['quiet'] != true)
              {
                'role': e['type'],
                'eid': e['id'],
                'content': e['text'] == '' && old[e['id']] == null
                    ? '[远程附件]'
                    : e['text'] ?? '',
                if (old[e['id']] != null) 'images': old[e['id']],
              },
        ],
      });
      history.remove(chat);
      if (chat['items'].isNotEmpty) history.insert(0, chat);
      open(chat);
      persist();
      if (timeline['thread']['busy'] == true &&
          items.isNotEmpty &&
          items.last['role'] == 'user') {
        chat['museEvent'] = items.last['eid'];
        reply();
      }
    } catch (e) {
      if (mounted) notice(friendly(e));
    }
  }

  Future<void> stopMuse() async {
    final id = current['thread'];
    final ticket = token;
    if (id == null || current['museEvent'] == null) {
      notice('正在提交，请稍候');
      return;
    }
    try {
      await (await museApi()).request(
        'threads/${ApiClient.segment(id)}/stop',
        body: {},
      );
      if (mounted && ticket == token) {
        current.remove('museEvent');
        cancel();
        persist();
      }
    } catch (e) {
      if (mounted) notice(friendly(e));
    }
  }

  Future<void> reviewMuse() async {
    final a = museApproval;
    if (a == null) return;
    final ticket = token;
    final choice = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('审批 · ${a["tool"]}'),
        content: SingleChildScrollView(
          child: SelectableText(
            [
              a['summary'],
              a['risk'],
              a['target'],
              ...?a['warnings'],
              ...?a['reasons'],
              jsonEncode(a['args']),
            ].whereType<String>().join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('拒绝'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('仅允许一次'),
          ),
        ],
      ),
    );
    if (choice == null || ticket != token || museApproval?['id'] != a['id'])
      return;
    try {
      await (await museApi()).decide(a['id'], choice);
    } catch (e) {
      if (mounted) notice(friendly(e));
    }
  }

  Future<void> museTurn(int ticket) async {
    final chat = current, profile = config;
    bool active() => mounted && ticket == token && current == chat;
    try {
      final api = await museApi();
      if (!active()) return;
      final m = items.last;
      final text = m['content'] as String;
      chat['museRoot'] = profile['url'];
      chat['museProfile'] = profile['id'];
      chat['title'] ??= text.isEmpty
          ? '图片旁聊'
          : text.characters.take(32).toString();
      chat['thread'] ??= await api.create(chat['title']);
      if (!active()) return;
      final id = chat['thread'] as String;
      persist();
      chat['museEvent'] ??= await api.send(id, text, pictures(m));
      m['eid'] = chat['museEvent'];
      if (!active()) return;
      persist();
      for (int i = 0; i < 600 && active(); i++) {
        final data = await api.timeline(id);
        if (!active()) return;
        final rows = data['events'] as List;
        final from = rows.indexWhere((e) => e['id'] == chat['museEvent']);
        if (from < 0) throw const FormatException('请从 nanoMuse 远程会话刷新记录');
        final events = rows
            .skip(from + 1)
            .takeWhile((e) => e['type'] != 'user');
        museApproval = events
            .where((e) => e['type'] == 'approval' && e['status'] == 'pending')
            .firstOrNull;
        final answer = events
            .where(
              (e) =>
                  e['type'] == 'assistant' &&
                  e['quiet'] != true &&
                  e['text'] != '',
            )
            .lastOrNull;
        if (answer != null) {
          chat.remove('museEvent');
          museApproval = null;
          finish(answer['text']);
          return;
        }
        final latest = events.lastOrNull;
        if (latest?['type'] == 'question' && latest['status'] == 'pending') {
          chat.remove('museEvent');
          museApproval = null;
          finish(latest['text']);
          return;
        }
        if (data['thread']['busy'] == false &&
            i >= 2 &&
            museApproval == null &&
            (data['thread']['queued'] ?? 0) == 0) {
          chat.remove('museEvent');
          throw const FormatException('任务已结束，未收到文字回复');
        }
        partial = museApproval != null
            ? '等待你的审批'
            : latest?['summary'] ?? 'nanoMuse 正在处理…';
        refresh();
        await Future.delayed(const Duration(milliseconds: 1200));
      }
      if (active()) throw const FormatException('任务仍在运行，请稍后继续接收');
    } catch (e) {
      if (!active()) return;
      busy = false;
      museApproval = null;
      partial = '';
      error = '${friendly(e)} · ${chat['museEvent'] == null ? '重试' : '继续接收'}';
      persist();
      refresh();
    }
  }
}
