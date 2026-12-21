part of 'main.dart';

/// The optional provider owns transport credentials, host verification and
/// desktop rendering. Flutter keeps only opaque device handles for this visit.
class DeviceBridge {
  static const channel = MethodChannel('com.xiaopacai.pocket/devices.v1');
  static const labels = {
    'desktop': '远程桌面',
    'files': '文件管理',
    'terminal': '终端',
    'tasks': '任务中心',
    'status': '设备状态',
    'permissions': '权限管理',
  };
  static Future<List<Map>> list() async {
    final result = await channel
        .invokeListMethod<dynamic>('list', {'version': 1})
        .timeout(const Duration(seconds: 6));
    return (result ?? [])
        .whereType<Map>()
        .where(
          (e) =>
              e['id'] is String &&
              (e['id'] as String).isNotEmpty &&
              e['name'] is String &&
              e['capabilities'] is List,
        )
        .toList();
  }

  static Future<void> open(Map device, String action) async {
    if (device['online'] != true ||
        !labels.containsKey(action) ||
        !(device['capabilities'] as List).contains(action))
      throw StateError('设备不支持此操作');
    await channel.invokeMethod<void>('open', {
      'version': 1,
      'id': device['id'],
      'capability': action,
    });
  }
}

extension PersonalDevices on _StudioState {
  void devices() {
    var result = DeviceBridge.list();
    sheet(
      '我的设备',
      (ctx) => StatefulBuilder(
        builder: (c, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: Icon(Icons.phone_iphone, color: lime),
              title: const Text('当前 iPhone'),
              subtitle: const Text('本机聊天、目标与资料'),
            ),
            for (final p in profiles.where((p) => p['mode'] == 'nano'))
              ListTile(
                leading: const Icon(Icons.computer),
                title: Text(Uri.tryParse(p['url'])?.host ?? '电脑'),
                subtitle: Text(
                  p['id'] == config['id'] ? '当前智能体服务' : '已保存的智能体服务',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  if (p['id'] == config['id']) {
                    museHub();
                  } else {
                    chooseModel();
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.add_link),
              title: const Text('连接 nanoMuse 服务'),
              onTap: () {
                Navigator.pop(ctx);
                museSetup();
              },
            ),
            const Divider(),
            Row(
              children: [
                const Expanded(child: Text('远程设备')),
                IconButton(
                  tooltip: '刷新设备',
                  onPressed: () => update(() => result = DeviceBridge.list()),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            FutureBuilder<List<Map>>(
              future: result,
              builder: (c, snap) {
                if (snap.connectionState != ConnectionState.done)
                  return const LinearProgressIndicator();
                if (snap.hasError || snap.data!.isEmpty)
                  return Text(
                    snap.hasError && snap.error is! MissingPluginException
                        ? '设备服务暂时不可用，请检查连接。'
                        : '尚未接入远程连接组件。已有的 nanoMuse 地址可在上方添加。',
                    style: style(14, muted),
                  );
                return Column(
                  children: [
                    for (final d in snap.data!)
                      ExpansionTile(
                        title: Text(d['name']),
                        subtitle: Text(d['online'] == true ? '在线' : '离线'),
                        children: [
                          for (final entry in DeviceBridge.labels.entries)
                            if (d['capabilities'].contains(entry.key))
                              ListTile(
                                title: Text(entry.value),
                                enabled: d['online'] == true,
                                onTap: () async {
                                  try {
                                    await DeviceBridge.open(d, entry.key);
                                  } catch (_) {
                                    if (c.mounted)
                                      ScaffoldMessenger.of(c).showSnackBar(
                                        const SnackBar(
                                          content: Text('设备操作未完成，请检查授权和连接。'),
                                        ),
                                      );
                                  }
                                },
                              ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget proposalCard(Map proposal) {
    final goal = proposal['kind'] == 'goal';
    final steps = (proposal['steps'] as List? ?? []).cast<String>();
    final title = proposal['title'] as String;
    final saved = proposal['saved'] == true;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: glass(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(goal ? '目标建议' : '记忆建议', style: style(13, lime)),
          const SizedBox(height: 6),
          Text(title, style: style(16)),
          if (proposal['due'] != null)
            Text('截止 ${proposal['due']}', style: style(13, muted)),
          for (final step in steps) Text('· $step', style: style(14, muted)),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: saved
                ? null
                : () async {
                    if (!goal &&
                        !await confirm(
                          '加入共享记忆？之后会随聊天发送给所选兼容模型。',
                          action: '加入记忆',
                        ))
                      return;
                    if (!mounted || proposal['saved'] == true) return;
                    if (goal) {
                      for (final text
                          in (steps.isEmpty
                                  ? [title]
                                  : steps.map((s) => '$title · $s'))
                              .toList()
                              .reversed) {
                        todos.insert(0, {
                          'text': text,
                          if (proposal['due'] != null) 'due': proposal['due'],
                          'done': false,
                          'date': DateTime.now().toIso8601String().substring(
                            0,
                            10,
                          ),
                        });
                      }
                    } else {
                      memory = [
                        memory,
                        title,
                      ].where((v) => v.isNotEmpty).join('\n');
                    }
                    proposal['saved'] = true;
                    persist();
                    refresh();
                  },
            child: Text(
              saved
                  ? '已保存'
                  : goal
                  ? '加入目标'
                  : '加入共享记忆',
            ),
          ),
        ],
      ),
    );
  }
}
