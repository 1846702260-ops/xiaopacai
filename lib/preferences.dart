part of 'main.dart';

extension Preferences on _StudioState {
  void settings() async {
    if (busy || saving) {
      notice('请先结束当前操作');
      return;
    }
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
              key: ValueKey(label),
              initialValue: initial,

              obscureText: password,
              autocorrect: false,
              enableSuggestions: false,
              style: style(15),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                contentPadding: const EdgeInsets.all(14),
              ),
              onChanged: update,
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
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              rowCard(
                Icons.auto_awesome_outlined,
                '模型与连接',
                online ? profileLabel(config) : '添加 Hermes 或通用模型',
                () {
                  Navigator.pop(ctx);
                  models();
                },
              ),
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
                child: Text('小趴菜  v2.2.0  ·  Flutter', style: style(12, muted)),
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
                  jump(0);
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
