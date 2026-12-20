part of 'main.dart';

extension Controls on _ShellState {
  Future<T?> panelSheet<T>(String title, Widget body) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: const Color(0xff101518),
        builder: (ctx) => SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              0,
              18,
              MediaQuery.viewInsetsOf(ctx).bottom + 12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: style(24, Colors.white, FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: body,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> settings() async {
    if (editing) return;
    editing = true;
    String search = '';
    final current = await dispatch('model');
    if (!mounted) return;
    final choice = await panelSheet<String>(
      '设置',
      StatefulBuilder(
        builder: (ctx, redraw) {
          final groups = {
            for (final group in catalog.entries)
              group.key: group.value
                  .where(
                    (row) => '${group.key} ${row.$1} ${row.$3}'
                        .toLowerCase()
                        .contains(search),
                  )
                  .toList(),
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                onChanged: (v) => redraw(() => search = v.toLowerCase().trim()),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: '搜索模型、记忆、技能或工具',
                ),
              ),
              if (groups.values.every((list) => list.isEmpty))
                const Padding(
                  padding: EdgeInsets.all(22),
                  child: Text('没有匹配的设置'),
                ),
              for (final group in groups.entries)
                if (group.value.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text(group.key, style: style(14, lime, FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: glassBox(),
                    child: Column(
                      children: [
                        for (final (id, icon, label) in group.value)
                          ListTile(
                            key: ValueKey('setting-$id'),
                            leading: Icon(icon, color: lime, size: 21),
                            title: Text(label, style: style(16)),
                            subtitle: id == 'chatModel'
                                ? Text(
                                    current['label'] ?? '选择模型',
                                    style: style(13, muted),
                                  )
                                : null,
                            trailing: const Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: muted,
                            ),
                            onTap: () => Navigator.pop(ctx, id),
                          ),
                      ],
                    ),
                  ),
                ],
              if (legacy && search.isEmpty)
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: const Text('导出旧版资料'),
                  subtitle: const Text('旧版聊天、待办和附件的只读备份。文件含私人内容，请妥善保管。'),
                  onTap: () => Navigator.pop(ctx, 'export'),
                ),
              const SizedBox(height: 24),
              Center(
                child: Text('小趴菜  v5.0.0  ·  构建 13', style: style(12, muted)),
              ),
              gap,
            ],
          );
        },
      ),
    );
    if (!mounted) return;
    if (choice == 'design') {
      await design();
    } else if (choice == 'hermes') {
      await panelSheet<void>('接入 Hermes Agent', const _Gateway());
    } else if (choice == 'export') {
      await dispatch('export');
    } else if (choice != null) {
      await open(choice);
    }
    editing = false;
  }

  BoxDecoration glassBox() => BoxDecoration(
    color: const Color(0xff1a2024),
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: rim),
  );

  Future<void> design() async {
    final draft = Values.of(prefs);
    final result = await panelSheet<Values>(
      '主题与宠物',
      StatefulBuilder(
        builder: (ctx, redraw) {
          void update(String key, Object value) =>
              redraw(() => draft[key] = value);
          final size = (draft['petSize'] as num? ?? 66).toDouble().clamp(
            44.0,
            94.0,
          );
          final selected = Color(draft['accent'] ?? 0xffd8fc88);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: glassBox(),
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (int i = 0; i < 3; i++)
                      Column(
                        children: [
                          Sprout(
                            size: 65,
                            skin: i,
                            motion: false,
                            haptics: false,
                            onPlay: () => update('skin', i),
                            onHold: () {},
                          ),
                          GestureDetector(
                            onTap: () => update('skin', i),
                            child: Text(
                              ['小芽', '月兔', '星猫'][i],
                              style: style(
                                14,
                                (draft['skin'] ?? 0) == i ? selected : muted,
                              ),
                            ),
                          ),
                          Icon(
                            (draft['skin'] ?? 0) == i
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: selected,
                            size: 17,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              gap,
              TextFormField(
                initialValue: name,
                maxLength: 12,
                decoration: const InputDecoration(labelText: '宠物名字'),
                onChanged: (v) => draft['petName'] = v.trim(),
              ),
              Row(
                children: [
                  const Text('大小'),
                  Expanded(
                    child: Slider(
                      value: size,
                      min: 44,
                      max: 94,
                      activeColor: selected,
                      onChanged: (v) => update('petSize', v),
                    ),
                  ),
                  Text('${size.round()}'),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final (i, label) in ['极光', '纯黑', '紫暮', '深海'].indexed)
                    ChoiceChip(
                      label: Text(label),
                      selected: (draft['backdrop'] ?? 0) == i,
                      showCheckmark: false,
                      onSelected: (_) => update('backdrop', i),
                    ),
                ],
              ),
              Row(
                children: [
                  const Text('背景浓度'),
                  Expanded(
                    child: Slider(
                      value: (draft['haze'] as num? ?? 1).toDouble().clamp(
                        0,
                        1,
                      ),
                      activeColor: selected,
                      onChanged: (v) => update('haze', v),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final color in [
                    0xffd8fc88,
                    0xff82e5dd,
                    0xff91cafe,
                    0xffc9b0ff,
                    0xffffb3c8,
                    0xfff6c587,
                  ])
                    IconButton(
                      onPressed: () => update('accent', color),
                      icon: Icon(
                        selected == Color(color)
                            ? Icons.check_circle
                            : Icons.circle,
                        color: Color(color),
                        size: 31,
                      ),
                    ),
                ],
              ),
              for (final (id, label) in [
                ('showPet', '顶部宠物'),
                ('motion', '界面动效'),
                ('haptics', '触感反馈'),
              ])
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(label),
                  value: draft[id] != false,
                  onChanged: (v) => update(id, v),
                ),
              FilledButton(
                onPressed: () {
                  if ((draft['petName'] ?? '').toString().isEmpty)
                    draft['petName'] = name;
                  Navigator.pop(ctx, draft);
                },
                child: const Text('保存外观'),
              ),
              gap,
            ],
          );
        },
      ),
    );
    if (result == null || !mounted) return;
    await dispatch('save', result);
    if (mounted) {
      applyPreferences(result);
      accent.value = Color(result['accent'] ?? 0xffd8fc88);
    }
  }
}

/// Provision a single nanoMuse provider. No local message store or agent loop.
class _Gateway extends StatefulWidget {
  const _Gateway();
  @override
  State<_Gateway> createState() => _GatewayState();
}

class _GatewayState extends State<_Gateway> {
  String endpoint = '', secret = '', feedback = '';
  String? model;
  List<String> choices = [];
  bool working = false;
  Hermes? api;
  @override
  void dispose() {
    api?.close();
    super.dispose();
  }

  Future<void> connect() async {
    if (working) return;
    setState(() {
      working = true;
      feedback = '';
    });
    try {
      final root = gatewayRoot(endpoint);
      if (model == null) {
        final client = api = Hermes(root, secret);
        final rows = await client.list('/v1/models');
        final names = rows
            .map((r) => r['id'])
            .whereType<String>()
            .where((v) => v.trim().isNotEmpty)
            .toSet()
            .toList();
        if (names.isEmpty) throw const FormatException('未返回模型，请核对网关地址');
        if (mounted)
          setState(() {
            choices = names;
            model = names.first;
          });
      } else {
        final reply = await dispatch('hermes', {
          'root': root,
          'token': secret,
          'model': model,
        });
        if (reply['ok'] != true)
          throw FormatException(reply['error'] ?? '保存失败');
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('已加入模型服务商并设为默认聊天模型')));
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) setState(() => feedback = friendly(e));
    } finally {
      api?.close();
      api = null;
      if (mounted) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '通过兼容接口接入，使用同一套会话和模型管理。请填写可信网关，保存时会写入钥匙串并设为默认聊天模型。',
        style: style(14, muted),
      ),
      gap,
      for (final token in [false, true]) ...[
        TextField(
          enabled: !working,
          obscureText: token,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: token ? 'API_SERVER_KEY' : 'HTTPS 网关地址',
          ),
          onChanged: (v) => setState(() {
            if (token) {
              secret = v.trim();
            } else {
              endpoint = v.trim();
            }
            choices = [];
            model = null;
            feedback = '';
          }),
        ),
        gap,
      ],
      if (choices.isNotEmpty)
        DropdownButton<String>(
          value: model,
          isExpanded: true,
          items: [
            for (final name in choices)
              DropdownMenuItem(
                value: name,
                child: Text(name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: working ? null : (v) => setState(() => model = v),
        ),
      if (feedback.isNotEmpty)
        Text(feedback, style: style(14, Colors.orangeAccent)),
      gap,
      FilledButton(
        onPressed: working ? null : connect,
        child: Text(
          working
              ? '处理中…'
              : model == null
              ? '获取模型'
              : '保存并使用',
        ),
      ),
      gap,
    ],
  );
}
