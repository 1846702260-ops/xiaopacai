part of 'main.dart';

extension Preferences on _StudioState {
  void settings() async {
    if (busy || saving) {
      notice('请先结束当前操作');
      return;
    }
    var agent = !online || isAgent;
    var address = config['url']?.toString() ?? '';
    var model = config['model']?.toString() ?? 'gpt-4o-mini';
    var secret = '', report = '';
    bool testing = false, verified = false;
    Widget group(String label, List<Widget> widgets) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 9, left: 3),
            child: Text(label, style: style(13, muted, FontWeight.w600)),
          ),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: glass(radius: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widgets,
            ),
          ),
        ],
      ),
    );
    await sheet(
      '设置',
      (c) => StatefulBuilder(
        builder: (ctx, redraw) {
          void set(VoidCallback change) {
            redraw(change);
            refresh();
          }

          Widget field(
            String label,
            String initial,
            ValueChanged<String> update, {
            bool password = false,
            String? hint,
          }) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextFormField(
              key: ValueKey('$agent$label'),
              initialValue: initial,
              enabled: !testing,
              obscureText: password,
              autocorrect: false,
              enableSuggestions: false,
              style: style(15),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                contentPadding: const EdgeInsets.all(14),
              ),
              onChanged: (v) {
                update(v);
                if (report.isNotEmpty)
                  redraw(() {
                    report = '';
                    verified = false;
                  });
              },
            ),
          );
          Widget toggle(
            String name,
            IconData icon,
            bool on,
            ValueChanged<bool> update,
          ) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(icon, size: 20, color: muted),
            title: Text(name, style: style(15)),
            value: on,
            onChanged: (v) => set(() => update(v)),
          );
          Future<void> connect(bool save) async {
            redraw(() {
              report = '';
              verified = false;
              testing = true;
            });
            Hermes? api;
            try {
              var root = agent ? gatewayRoot(address) : address.trim();
              if (!agent) {
                gatewayRoot(root);
                if (root.endsWith('/v1')) root += '/chat/completions';
                if (model.trim().isEmpty)
                  throw const FormatException('请填写模型名称');
              }
              var key = secret.trim();
              if (key.isEmpty && agent && isAgent && config['url'] == root)
                key = await storedKey(root);
              if (key.isEmpty || key.contains(RegExp(r'\s')))
                throw const FormatException('请填写有效的访问密钥');
              if (!save) {
                api = Hermes(root, key);
                final result = await api.probe();
                if (ctx.mounted)
                  redraw(() {
                    verified = true;
                    report = '已验证 · ${result["model"] ?? "Hermes"} · 支持任务状态查询';
                  });
                return;
              }
              if (!ctx.mounted) return;
              saving = true;
              call('save', {
                'url': root,
                'key': key,
                'model': agent ? 'Hermes Agent' : model.trim(),
                'mode': agent ? 'hermes' : 'chat',
              });
              Navigator.pop(ctx);
            } catch (e) {
              if (ctx.mounted) redraw(() => report = friendly(e));
            } finally {
              api?.close();
              if (ctx.mounted) redraw(() => testing = false);
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              group('服务连接', [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Hermes Agent')),
                    ButtonSegment(value: false, label: Text('通用模型')),
                  ],
                  selected: {agent},
                  onSelectionChanged: testing
                      ? null
                      : (v) => redraw(() {
                          agent = v.first;
                          secret = '';
                          report = '';
                          verified = false;
                          address = agent == isAgent && online
                              ? config['url']
                              : agent
                              ? ''
                              : 'https://api.openai.com/v1/chat/completions';
                          model = !isAgent && online
                              ? config['model']
                              : 'gpt-4o-mini';
                        }),
                ),
                const SizedBox(height: 13),
                Text(
                  agent
                      ? '连接你部署的 Hermes API Server。任务和工具在网关主机上执行，仅连接可信服务。'
                      : 'Chat Completions · 仅发送最近 16 条消息与所含图片。',
                  style: style(13, muted),
                ),
                field(
                  agent ? '网关地址' : 'HTTPS 接口地址',
                  address,
                  (v) => address = v.trim(),
                  hint: agent ? 'https://hermes.example.com' : null,
                ),
                if (!agent) field('模型名称', model, (v) => model = v),
                field(
                  agent ? 'API_SERVER_KEY' : 'API Key',
                  secret,
                  (v) => secret = v,
                  password: true,
                  hint: agent && isAgent ? '同一地址可留空沿用原密钥' : '存入 iOS 钥匙串',
                ),
                if (report.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      report,
                      style: style(13, verified ? lime : Colors.orangeAccent),
                    ),
                  ),
                gap,
                Row(
                  children: [
                    if (agent) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: testing ? null : () => connect(false),
                          child: Text(testing ? '检测中…' : '测试连接'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: testing ? null : () => connect(true),
                        child: const Text('保存连接'),
                      ),
                    ),
                  ],
                ),
                if (agent)
                  const ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      '如何接入自己的 Hermes？',
                      style: TextStyle(fontSize: 14),
                    ),
                    children: [
                      SelectableText(
                        '在 Hermes 主机的 ~/.hermes/.env 中添加 API_SERVER_ENABLED=true，设置 API_SERVER_KEY，启动或重启 gateway。默认监听 127.0.0.1:8642。通过可信 HTTPS 反向代理或私网 HTTPS 域名提供访问，手机上不要填 localhost。\n\n测试连接会读取 /v1/models 和 /v1/capabilities。仅支持 Chat Completions 的旧版可选通用模型。',
                      ),
                    ],
                  ),
                if (online)
                  TextButton(
                    onPressed: () async {
                      if (await confirm('移除密钥并断开连接？') && ctx.mounted) {
                        call('clear');
                        open();
                        Navigator.pop(ctx);
                      }
                    },
                    child: const Text('断开连接并移除密钥'),
                  ),
              ]),
              group('宠物与聊天', [
                Row(
                  children: [
                    pet(68),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '互动 $plays 次\n轻点、拖动或长按小趴菜',
                        style: style(13, muted),
                      ),
                    ),
                  ],
                ),
                toggle(
                  '宠物待机动画',
                  Icons.pets_outlined,
                  motion,
                  (v) => motion = v,
                ),
                toggle('触感反馈', Icons.vibration, haptics, (v) => haptics = v),
                toggle(
                  '聊天中显示宠物',
                  Icons.face_outlined,
                  showPet,
                  (v) => showPet = v,
                ),
                Row(
                  children: [
                    const Icon(Icons.text_fields, color: muted),
                    Expanded(
                      child: Slider(
                        value: font,
                        min: 14,
                        max: 22,
                        divisions: 8,
                        onChanged: (v) => set(() => font = v),
                      ),
                    ),
                    Text('${font.round()} pt', style: style(14, lime)),
                  ],
                ),
                field('角色与回复偏好', persona, (v) => persona = v),
              ]),
              group('语音与任务', [
                toggle('流式输出', Icons.stream, stream, (v) => stream = v),
                toggle('自动朗读', Icons.volume_up_outlined, auto, (v) => auto = v),
                Row(
                  children: [
                    Text('朗读速度', style: style(14)),
                    Expanded(
                      child: Slider(
                        value: rate,
                        min: .7,
                        max: 1.4,
                        divisions: 7,
                        onChanged: (v) => set(() => rate = v),
                      ),
                    ),
                    Text('${rate.toStringAsFixed(1)}×', style: style(14, lime)),
                  ],
                ),
                toggle('显示工具进度', Icons.timeline, progress, (v) => progress = v),
                Text(
                  'Hermes 模式关闭流式后将轮询任务结果。审批始终需要手动确认。',
                  style: style(12, muted),
                ),
              ]),
              group('本机数据 · ${history.length} 段对话', [
                Text(
                  '偏好自动保存在本机。删除本地记录不会删除 Hermes 主机上的会话。',
                  style: style(13, muted),
                ),
                TextButton(
                  onPressed: () async {
                    if (history.any((m) => m['run'] != null)) {
                      notice('请先处理未结束任务');
                      return;
                    }
                    if (await confirm('清空本机聊天记录？') && ctx.mounted) {
                      history.clear();
                      open();
                      persist();
                      Navigator.pop(ctx);
                    }
                  },
                  child: const Text(
                    '清空本机记录',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              ]),
              Center(
                child: Text('小趴菜  2.1  ·  Flutter', style: style(12, muted)),
              ),
            ],
          );
        },
      ),
    );
    persist();
  }

  Widget pet(double size) => Sprout(
    size: size,
    motion: motion,
    haptics: haptics,
    listening: recording,
    thinking: busy,
    speaking: speaking >= 0,
    onPlay: () {
      plays++;
      persist();
      refresh();
      notice(
        ['我在呢，今天想做什么？', '摸摸头，收到一颗爱心！', '耳机戴好了，随时开聊。', '今天也要好好吃饭呀。'][plays % 4],
      );
    },
    onHold: () {
      if (busy) {
        notice(stage.isEmpty ? '正在思考中…' : stage);
        return;
      }
      sheet(
        '和小趴菜玩',
        (ctx) => Column(
          children: [
            ListTile(
              leading: const Icon(Icons.favorite_outline, color: lime),
              title: const Text('摸摸头'),
              subtitle: Text('已互动 $plays 次'),
              onTap: () {
                plays++;
                persist();
                Navigator.pop(ctx);
                notice('好开心！');
                refresh();
              },
            ),
            ListTile(
              leading: const Icon(Icons.mic_none),
              title: const Text('语音陪伴'),
              onTap: () {
                Navigator.pop(ctx);
                enterVoice();
              },
            ),
            ListTile(
              leading: const Icon(Icons.nights_stay_outlined),
              title: const Text('生成本次对话晚报'),
              onTap: () {
                Navigator.pop(ctx);
                if (items.isNotEmpty) {
                  send(recap);
                } else {
                  notice('先聊几句吧');
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.hub_outlined),
              title: const Text('Hermes 工作台'),
              onTap: () {
                Navigator.pop(ctx);
                hub();
              },
            ),
          ],
        ),
      );
    },
  );
}
