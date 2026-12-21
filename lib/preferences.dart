part of 'main.dart';

extension Preferences on _StudioState {
  Future<void> importChats() async {
    final platform = _StudioState.platform;
    Future<List> read([String? id]) async {
      final value = await platform.invokeMapMethod('legacyChats', {
        if (id != null) 'id': id,
      });
      if (value?['error'] is String) throw FormatException(value!['error']);
      return value!['rows'] as List;
    }

    var waiting = false;
    String error = '';
    late final listing = read();
    await sheet(
      '导入旧版文字对话',
      (ctx) => StatefulBuilder(
        builder: (ctx, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '仅显示当前应用容器内未锁定的旧会话。只复制用户和助手的文字，跳过附件与工具记录。原数据库会保留。',
              style: style(14, muted),
            ),
            gap,
            if (waiting) const LinearProgressIndicator(),
            if (error.isNotEmpty)
              Text(error, style: style(14, Colors.orangeAccent)),
            FutureBuilder<List>(
              future: listing,
              builder: (ctx, snap) {
                if (snap.hasError)
                  return Text(
                    snap.error is FormatException
                        ? (snap.error as FormatException).message
                        : '无法读取旧记录',
                  );
                if (!snap.hasData) return const LinearProgressIndicator();
                if (snap.data!.isEmpty) return const Text('没有可导入的会话');
                return SizedBox(
                  height: MediaQuery.sizeOf(ctx).height * .48,
                  child: ListView.builder(
                    itemCount: snap.data!.length,
                    itemBuilder: (_, i) {
                      final entry = snap.data![i];
                      final id = entry['id'] as String;
                      final imported = history.any((e) => e['legacyId'] == id);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          entry['title'],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: imported
                            ? const Text('已导入')
                            : const Icon(Icons.download_outlined),
                        enabled: !waiting && !imported,
                        onTap: () async {
                          update(() {
                            waiting = true;
                            error = '';
                          });
                          try {
                            final items = await read(id);
                            if (!ctx.mounted) return;
                            if (items.isEmpty)
                              throw const FormatException('没有可导入的文字');
                            if (!await confirm(
                              '将「${entry["title"]}」的 ${items.length} 条文字导入旁聊？继续对话时，最近消息会发送给所选模型。',
                              action: '确认导入',
                            ))
                              return;
                            if (!ctx.mounted ||
                                history.any((e) => e['legacyId'] == id))
                              return;
                            history.insert(0, <String, dynamic>{
                              'legacyId': id,
                              'title': entry['title'],
                              'items': [
                                for (final item in items)
                                  Map<String, dynamic>.from(item),
                              ],
                            });
                            persist();
                            refresh();
                          } catch (e) {
                            error = e is FormatException
                                ? e.message
                                : '导入失败，原记录已保留';
                          } finally {
                            if (ctx.mounted) update(() => waiting = false);
                          }
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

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

          Widget artwork(bool avatar) {
            final sources = {
              for (final chat in history)
                for (final m in chat['items']) ...pictures(m),
            };
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(avatar ? '自定义形象' : '自定义壁纸'),
              subtitle: const Text('从相册或聊天图片选择'),
              trailing: const Icon(Icons.photo_outlined),
              onTap: () => sheet(
                '选择图片',
                (sheetContext) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    IconButton(
                      tooltip: '从相册上传',
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      onPressed: () async {
                        final data = await _StudioState.platform
                            .invokeMethod<String>('artwork');
                        if (data == null ||
                            !sheetContext.mounted ||
                            !ctx.mounted)
                          return;
                        set(() {
                          if (avatar) {
                            portrait = data;
                          } else {
                            wallpaper = data;
                          }
                        });
                        persist();
                        Navigator.pop(sheetContext);
                      },
                    ),
                    for (final image in ['', ...sources])
                      InkWell(
                        onTap: () {
                          set(() {
                            if (avatar) {
                              portrait = image;
                            } else {
                              wallpaper = image;
                            }
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: SizedBox.square(
                          dimension: 82,
                          child: image.isEmpty
                              ? const Center(child: Text('恢复默认'))
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image(
                                    image: source(image),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            );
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
              key: ValueKey((label, skin)),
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
                online ? profileLabel(config) : '添加模型服务商',
                () {
                  Navigator.pop(ctx);
                  models();
                },
              ),
              rowCard(Icons.devices_outlined, '我的设备', '运行位置与连接管理', () {
                Navigator.pop(ctx);
                devices();
              }),
              if (fullEdition) ...[
                rowCard(Icons.tune, '账户与高级设置', '模型、权限、网络与备份', () {
                  Navigator.pop(ctx);
                  launchNative('settings');
                }),
                nativeLinks([
                  'cloud',
                  'memory',
                  'skills',
                  'network',
                  'privacy',
                  'logs',
                  'background',
                  'avatar',
                  'soul',
                  'permissions',
                  'backup',
                ], modal: ctx),
              ],
              group('外观主题', [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final (i, title) in ['深色', '浅色', '跟随系统'].indexed)
                      ChoiceChip(
                        label: Text(title),
                        selected: appearance.value == i,
                        onSelected: (_) => set(() => appearance.value = i),
                      ),
                  ],
                ),
                gap,
                Text('玻璃不透明度 · ${(glassOpacity * 100).round()}%'),
                Slider(
                  value: glassOpacity,
                  min: .6,
                  max: 1.0,
                  onChanged: (v) => set(() => glassOpacity = v),
                ),
                artwork(false),
                Text('聊天气泡', style: style(14, muted)),
                Wrap(
                  spacing: 4,
                  children: [
                    for (final pair in const {
                      0: '主题色',
                      0xff8ce8ce: '薄荷',
                      0xffb7cdff: '晴空',
                      0xffffc2d3: '桃花',
                    }.entries)
                      ChoiceChip(
                        label: Text(pair.value),
                        selected: bubbleTone == pair.key,
                        onSelected: (_) => set(() => bubbleTone = pair.key),
                      ),
                  ],
                ),
                gap,
                Text('换页动效 · ${(100 * transitionScale).round()}%'),
                Slider(
                  value: transitionScale,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  onChanged: (v) => set(() => transitionScale = v),
                ),
                Text('边缘磨砂 · ${edgeSigma.round()}'),
                Slider(
                  value: edgeSigma,
                  max: 14,
                  divisions: 14,
                  onChanged: (v) => set(() => edgeSigma = v),
                ),
                Text('气泡圆角 · ${bubbleRadius.round()}'),
                Slider(
                  value: bubbleRadius,
                  min: 6,
                  max: 30,
                  onChanged: (v) => set(() => bubbleRadius = v),
                ),
                Wrap(
                  children: [
                    for (final (i, t) in themes.indexed)
                      InputChip(
                        avatar: CircleAvatar(
                          backgroundColor: Color(t['color']),
                        ),
                        label: Text('方案 ${i + 1}'),
                        onPressed: () => set(() => applyTheme(t)),
                        onDeleted: () => set(() => themes.removeAt(i)),
                      ),
                    if (themes.length < 6)
                      ActionChip(
                        label: const Text('保存当前主题'),
                        onPressed: () => set(() => themes.add(themeSnapshot())),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (i, title) in ['极光', '纯黑', '紫暮', '深海'].indexed)
                      ChoiceChip(
                        label: Text(title),
                        showCheckmark: false,
                        selected: backdrop == i,
                        onSelected: (_) => set(() => backdrop = i),
                      ),
                  ],
                ),
                gap,
                Text('强调色', style: style(14, muted)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final v in [
                      0xffd8fc88,
                      0xff87e8df,
                      0xff95caff,
                      0xffccacff,
                      0xffffb4cb,
                      0xffffc58c,
                      0xffeeeeee,
                    ])
                      IconButton(
                        tooltip: '主题色 ${v.toRadixString(16).substring(2)}',
                        onPressed: () => set(() => accent.value = Color(v)),
                        icon: CircleAvatar(
                          radius: 15,
                          backgroundColor: Color(v),
                          child: accent.value == Color(v)
                              ? Icon(Icons.check, size: 18, color: ink)
                              : null,
                        ),
                      ),
                  ],
                ),
                Slider(
                  value: HSVColor.fromColor(lime).hue,
                  max: 360,
                  onChanged: (v) => set(
                    () => accent.value = HSVColor.fromAHSV(
                      1,
                      v,
                      .40,
                      1,
                    ).toColor(),
                  ),
                ),
                if (backdrop != 1)
                  Row(
                    children: [
                      const Text('背景浓度'),
                      Expanded(
                        child: Slider(
                          value: haze,
                          onChanged: (v) => set(() => haze = v),
                        ),
                      ),
                    ],
                  ),
              ]),
              group('宠物与聊天', [
                Row(
                  children: [
                    pet(petSize),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '互动 $plays 次\n轻点、拖动或长按$petName',
                        style: style(13, muted),
                      ),
                    ),
                  ],
                ),
                artwork(true),
                field(
                  '宠物名字',
                  petName,
                  (v) =>
                      set(() => petName = v.trim().isEmpty ? '小趴菜' : v.trim()),
                ),
                gap,
                Wrap(
                  spacing: 6,
                  children: [
                    for (final (i, title) in ['芽芽', '月兔', '橘猫'].indexed)
                      ChoiceChip(
                        label: Text(title),
                        selected: skin == i,
                        showCheckmark: false,
                        onSelected: (_) => set(() => changeSkin(i)),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Text('大小  ${petSize.round()}'),
                    Expanded(
                      child: Slider(
                        value: petSize,
                        min: 44,
                        max: 96,
                        divisions: 26,
                        onChanged: (v) => set(() => petSize = v),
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
                    Icon(Icons.text_fields, color: muted),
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
                field('共享记忆 · 随聊天发给当前兼容模型', memory, (v) => memory = v),
              ]),
              group('主动陪伴', [
                if (isMuse)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('智能体与主动陪伴'),
                    subtitle: const Text('服务端 · 频率和免打扰时间'),
                    onTap: () {
                      Navigator.pop(ctx);
                      servicePreferences();
                    },
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('每日问候'),
                  subtitle: Text(
                    daily < 0
                        ? '已关闭 · 本机定时提醒'
                        : '每天 ${TimeOfDay(hour: daily ~/ 60, minute: daily % 60).format(ctx)} · 本机提醒',
                  ),
                  trailing: daily < 0
                      ? const Icon(Icons.add_alarm)
                      : IconButton(
                          icon: const Icon(Icons.notifications_off_outlined),
                          tooltip: '关闭问候',
                          onPressed: () async {
                            await _StudioState.platform.invokeMethod(
                              'daily',
                              -1,
                            );
                            if (ctx.mounted) {
                              set(() => daily = -1);
                              persist();
                            }
                          },
                        ),
                  onTap: () async {
                    final chosen = await showTimePicker(
                      context: ctx,
                      initialTime: daily < 0
                          ? const TimeOfDay(hour: 9, minute: 0)
                          : TimeOfDay(hour: daily ~/ 60, minute: daily % 60),
                    );
                    if (chosen == null || !ctx.mounted) return;
                    final value = chosen.hour * 60 + chosen.minute;
                    final ok = await _StudioState.platform.invokeMethod<bool>(
                      'daily',
                      value,
                    );
                    if (!ctx.mounted) return;
                    if (ok == true) {
                      set(() => daily = value);
                      persist();
                    } else {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('请在系统设置中允许通知')),
                      );
                    }
                  },
                ),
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
                Text('流式输出可逐步显示模型回复。', style: style(12, muted)),
              ]),
              group('本机数据 · ${history.length} 段对话', [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('导入旧版文字对话'),
                  subtitle: const Text('从同一设备上的 nanoMuse 记录中选择'),
                  onTap: () async {
                    await importChats();
                    if (ctx.mounted) redraw(() {});
                  },
                ),
                Text(
                  '清空仅删除当前版本的聊天记录，旧版备份、共享记忆和服务器会话会保留。',
                  style: style(13, muted),
                ),
                TextButton(
                  onPressed: () async {
                    if (await confirm('清空本机聊天记录？') && ctx.mounted) {
                      history.clear();
                      spaces.clear();
                      photoCache.clear();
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
                child: Text(
                  '小趴菜  v5.0.0 (16)  ·  Flutter',
                  style: style(12, muted),
                ),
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
    skin: skin,
    mood: mood,
    portrait: portrait.isEmpty ? null : source(portrait),
    motion: motion,
    haptics: haptics,
    listening: recording,
    thinking: busy,
    speaking: speaking >= 0 || (busy && partial.isNotEmpty),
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
        notice('正在思考中…');
        return;
      }
      sheet(
        '和${petName}玩',
        (ctx) => Column(
          children: [
            ListTile(
              leading: Icon(Icons.favorite_outline, color: lime),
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
              leading: const Icon(Icons.palette_outlined),
              title: const Text('更换形象与主题'),
              onTap: () {
                Navigator.pop(ctx);
                settings();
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
          ],
        ),
      );
    },
  );
}
