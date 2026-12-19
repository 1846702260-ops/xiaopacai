part of 'main.dart';

extension AgentActions on _StudioState {
  bool get isAgent => config['mode'] == 'hermes';
  String? get run => current['run'];
  bool get bound => current['gateway'] == config['url'] && isAgent;
  Future<String> storedKey(String root) async =>
      await _StudioState.platform.invokeMethod<String>('gatewayKey', root) ??
      '';
  Future<Hermes> client() async {
    final root = config['url'] as String;
    return Hermes(root, await storedKey(root));
  }

  void releaseAgent() {
    connection?.close();
    connection = null;
    approval = null;
    stage = '';
    tools.clear();
    controlling = false;
  }

  void detach() {
    token++;
    releaseAgent();
    busy = false;
    partial = '';
    refresh();
  }

  Future<void> agentTurn(int ticket) async {
    final chat = current;
    String? id = run;
    stage = id == null ? '正在提交任务' : '正在重新连接';
    refresh();
    try {
      final api = await client();
      if (token != ticket) {
        api.close();
        return;
      }
      connection = api;
      if (id == null) {
        final m = items.last;
        chat['gateway'] = config['url'];
        chat['request'] ??=
            'pacai-${DateTime.now().microsecondsSinceEpoch}-${math.Random.secure().nextInt(1 << 31)}';
        persist();
        final result = await api.request(
          '/v1/runs',
          requestId: chat['request'],
          body: {
            ...optionsFor(config),
            'input': m['image'] == null
                ? m['content']
                : [
                    {
                      'role': 'user',
                      'content': [
                        {'type': 'text', 'text': m['content']},
                        {
                          'type': 'image_url',
                          'image_url': {
                            'url': 'data:image/jpeg;base64,${m['image']}',
                          },
                        },
                      ],
                    },
                  ],
            if (chat['session'] != null) 'session_id': chat['session'],
            if (persona.trim().isNotEmpty) 'instructions': persona.trim(),
          },
        );
        id = result['run_id'] as String;
        chat['run'] = id;
        chat['session'] ??= id;
        chat.remove('request');
        persist();
      }
      if (ticket != token) return;
      stage = 'Hermes 正在工作';
      refresh();
      bool apply(Packet data) {
        if (ticket != token) return true;
        final kind = data['event'] ?? 'run.${data['status']}';
        if (data['session_id'] != null &&
            data['session_id'] != chat['session']) {
          chat['session'] = data['session_id'];
          persist();
        }
        switch (kind) {
          case 'message.delta':
            partial += data['delta']?.toString() ?? '';
            if (!upwards) bottom();
          case 'tool.started':
          case 'tool.completed':
            if (!progress) break;
            final name = data['tool'] ?? '工具';
            stage = kind == 'tool.started'
                ? '正在调用 $name'
                : (data['is_error'] == true || data['error'] == true)
                ? '$name 返回错误'
                : '$name 已完成';
            tools.add(stage);
            if (tools.length > 40) tools.removeAt(0);
          case 'approval.request':
          case 'run.waiting_for_approval':
            approval = Map<String, dynamic>.from(data['approval'] ?? data);
            stage = '等待你的确认';
            FocusScope.of(context).unfocus();
            voice = false;
            bottom();
          case 'approval.responded':
            approval = null;
            stage = '已回应审批';
          case 'run.failed':
          case 'run.interrupted':
          case 'run.cancelled':
          case 'run.completed':
            chat.remove('run');
            chat['lastRun'] = id;
            chat.remove('steps');
            if (tools.isNotEmpty) chat['steps'] = List<String>.of(tools);
            final output = data['output']?.toString() ?? partial;
            final ok = kind == 'run.completed';
            final summary = ok
                ? (output.isNotEmpty ? output : '任务已完成，未返回文字。')
                : kind == 'run.failed'
                ? '任务失败 · ${data['error'] ?? '请检查网关日志'}'
                : '任务已停止';
            final meta = <String, dynamic>{
              'steps': List.of(tools),
              'id': id,
              'tokens': data['usage'] is Map
                  ? data['usage']['total_tokens']
                  : null,
              'state': ok
                  ? '已完成'
                  : kind == 'run.failed'
                  ? '失败'
                  : '已停止',
            };
            releaseAgent();
            finish(summary, metadata: meta);
            return true;
          case 'run.unknown':
            throw const HttpException('网关无法确认任务结果，请先核实服务端状态，避免重复执行');
          case 'run.stopping':
            stage = '正在停止';
          case 'run.running':
            approval = null;
            stage = 'Hermes 正在工作';
        }
        refresh();
        return false;
      }

      // Poll once to recover the actual session ID and any outstanding approval.
      if (apply(await api.request(api.path(id)))) return;
      if (stream) {
        try {
          await for (final e in api.events(id)) {
            if (apply(e)) return;
          }
        } catch (_) {
          if (ticket != token) return;
        }
      }
      while (ticket == token) {
        if (apply(await api.request(api.path(id)))) return;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    } catch (e) {
      if (ticket != token) return;
      error = friendly(e);
      detach();
      persist();
      notice(error);
    }
  }

  Future<void> resumeRun() async {
    if (busy || !bound || run == null) return;
    busy = true;
    error = '';
    partial = '';
    refresh();
    await agentTurn(++token);
  }

  Future<void> command(String action, Packet body) async {
    final id = run, api = connection;
    if (controlling || id == null || api == null) return;
    final ticket = token;
    controlling = true;
    refresh();
    try {
      final pending = approval;
      await api.control(id, action, body);
      if (ticket != token || !busy) return;
      if (action == 'approval' &&
          (approval == pending ||
              approval?['request_id'] == pending?['request_id'])) {
        approval = null;
        stage = '审批已提交';
      }
      if (action == 'steer') {
        tools.add('追加指令 · ${body['input']}');
        if (input.text.trim() == body['input']) input.clear();
        stage = '已追加指令';
      }
      if (action == 'stop') stage = '正在停止';
    } catch (e) {
      if (ticket == token && busy) notice(friendly(e));
    } finally {
      if (ticket == token) {
        controlling = false;
        refresh();
      }
    }
  }

  Future<void> decide(bool allow) async {
    final a = approval;
    if (a == null) return;
    if (allow) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('允许在网关执行一次？'),
          content: SingleChildScrollView(
            child: SelectableText(approvalText(a)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('仅允许一次'),
            ),
          ],
        ),
      );
      if (yes != true ||
          a['request_id'] != approval?['request_id'] ||
          approval == null ||
          approvalText(a) != approvalText(approval!))
        return;
    }
    await command('approval', {
      'choice': allow ? 'once' : 'deny',
      if (a['request_id'] != null) 'request_id': a['request_id'],
    });
  }

  String approvalText(Data a) =>
      [a['description'], a['command']].whereType<String>().join('\n');
  Widget taskBar() {
    final a = approval;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: glass(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.hub_outlined, size: 17, color: lime),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  busy ? stage : '任务连接中断 · 刷新重连',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style(13, lime),
                ),
              ),
              if (!busy)
                IconButton(
                  onPressed: resumeRun,
                  icon: const Icon(Icons.refresh),
                ),
              if (tools.isNotEmpty)
                IconButton(
                  onPressed: () => timeline(List.of(tools)),
                  icon: const Icon(Icons.timeline, size: 20),
                ),
              if (busy && input.text.trim().isNotEmpty && a == null)
                TextButton(
                  onPressed: controlling
                      ? null
                      : () => command('steer', {'input': input.text.trim()}),
                  child: const Text('追加指令'),
                ),
            ],
          ),
          if (a != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 86),
              child: SingleChildScrollView(
                child: SelectableText(approvalText(a), style: style(13)),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: controlling ? null : () => decide(false),
                  child: const Text('拒绝'),
                ),
                if (approvalText(a).trim().isNotEmpty &&
                    (a['choices'] == null || a['choices'].contains('once')))
                  FilledButton(
                    onPressed: controlling ? null : () => decide(true),
                    child: const Text('允许一次'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void timeline(List entries) => sheet(
    '执行记录',
    (_) => Column(
      children: [
        for (final item in entries)
          ListTile(
            leading: const Icon(Icons.bolt, color: lime),
            title: SelectableText(item),
          ),
      ],
    ),
  );
  Future<void> resources(String title, String path) async {
    if (busy) return;
    final api = await client();
    if (!mounted) {
      api.close();
      return;
    }
    final result = api.list(path);
    try {
      await sheet(
        title,
        (ctx) => FutureBuilder<List<Packet>>(
          future: result,
          builder: (c, s) {
            if (s.hasError)
              return Text(
                friendly(s.error!),
                style: style(14, Colors.orangeAccent),
              );
            if (!s.hasData) return const LinearProgressIndicator();
            if (s.data!.isEmpty) return const Text('网关暂无记录');
            return Column(
              children: [
                for (final row in s.data!)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      (row['title'] ??
                              row['name'] ??
                              row['preview'] ??
                              row['id'] ??
                              '未命名')
                          .toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      (row['description'] ??
                              row['preview'] ??
                              row['model'] ??
                              row['id'] ??
                              '')
                          .toString(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      if (path.startsWith('/api/sessions')) {
                        try {
                          final sid = row['id'] as String;
                          if (history.any(
                            (m) =>
                                m['session'] == sid &&
                                m['run'] != null &&
                                m['gateway'] == api.root,
                          )) {
                            Navigator.pop(ctx);
                            notice('此会话存在进行中的任务，请在工作台重连');
                            return;
                          }
                          final rows = await api.list(
                            '/api/sessions/${Hermes.segment(sid)}/messages?order=latest&limit=100',
                          );
                          final messages = [
                            for (final m in rows)
                              if (['assistant', 'user'].contains(m['role']) &&
                                  m['content'] is String &&
                                  m['content'].isNotEmpty)
                                {'role': m['role'], 'content': m['content']},
                          ];
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          history.removeWhere(
                            (chat) =>
                                chat['session'] == sid &&
                                chat['gateway'] == api.root &&
                                chat['run'] == null,
                          );
                          open({
                            'session': sid,
                            'gateway': api.root,
                            'items': messages.cast<dynamic>(),
                          });
                          if (messages.isNotEmpty) history.insert(0, current);
                          persist();
                        } catch (e) {
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            notice(friendly(e));
                          }
                        }
                      } else {
                        Navigator.pop(ctx);
                        if (path == '/v1/skills') {
                          composeDraft('请使用「${row['name']}」技能，帮我');
                        } else {
                          sheet(
                            row['name'] ?? '工具集',
                            (_) => SelectableText(
                              '状态 · ${row['enabled'] == true ? "已启用" : "未启用"}\n\n${(row['tools'] ?? []).join("  ·  ")}',
                            ),
                          );
                        }
                      }
                    },
                  ),
              ],
            );
          },
        ),
      );
    } finally {
      api.close();
    }
  }

  void hub() {
    if (!isAgent) {
      settings();
      return;
    }
    if (busy) {
      notice('当前任务进行中，可在输入框追加指令');
      return;
    }
    sheet(
      'Hermes 工作台',
      (c) => Column(
        children: [
          ListTile(
            leading: const Icon(Icons.cloud_outlined, color: lime),
            title: const Text('远程会话'),
            subtitle: const Text('查看网关历史，继续已有对话'),
            onTap: () {
              Navigator.pop(c);
              resources('远程会话', '/api/sessions');
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome_outlined, color: lime),
            title: const Text('已安装技能'),
            subtitle: const Text('选择技能，添加到输入框'),
            onTap: () {
              Navigator.pop(c);
              resources('技能库', '/v1/skills');
            },
          ),
          ListTile(
            leading: const Icon(Icons.extension_outlined, color: lime),
            title: const Text('工具集'),
            onTap: () {
              Navigator.pop(c);
              resources('工具集', '/v1/toolsets');
            },
          ),
          if (current['steps'] != null)
            ListTile(
              leading: const Icon(Icons.timeline),
              title: const Text('上次执行记录'),
              onTap: () {
                Navigator.pop(c);
                timeline(current['steps']);
              },
            ),
          for (final chat in history)
            if (chat['run'] != null && chat['gateway'] == config['url'])
              ListTile(
                leading: const Icon(Icons.pending_actions, color: lime),
                title: Text(chat['items'].last['content'], maxLines: 1),
                subtitle: const Text('重新连接未结束的任务'),
                onTap: () {
                  Navigator.pop(c);
                  open(chat);
                  resumeRun();
                },
              ),
          ListTile(
            leading: const Icon(Icons.lightbulb_outline),
            title: const Text('灵感与晚报'),
            onTap: () {
              Navigator.pop(c);
              library();
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('网关设置'),
            onTap: () {
              Navigator.pop(c);
              settings();
            },
          ),
        ],
      ),
    );
  }
}
