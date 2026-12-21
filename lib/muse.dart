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
