part of 'main.dart';

const sections = ['聊天', '动态', '点子', '目标', '资源库'];
const symbols = [
  Icons.chat_bubble_outline_rounded,
  Icons.feed_outlined,
  Icons.lightbulb_outline_rounded,
  Icons.check_box_outlined,
  Icons.widgets_outlined,
];
Widget frost(Widget child, {double radius = 30}) => ClipRRect(
  borderRadius: BorderRadius.circular(radius),
  child: BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 19, sigmaY: 19),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0x48ffffff), width: .8),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0x80383a3c), const Color(0x73181a1d)],
        ),
      ),
      child: child,
    ),
  ),
);

extension Pages on _StudioState {
  double get keyboard => MediaQuery.viewInsetsOf(context).bottom;
  double get footer => math.max(
    0,
    65 + math.min(15.0, MediaQuery.viewPaddingOf(context).bottom) - keyboard,
  );
  double get avatarSize =>
      petSize - math.max(0.0, petSize - 44) * (keyboard / 240).clamp(0, 1);
  double get headerHeight => showPet ? avatarSize + 36 : 58;
  double get insetTop => MediaQuery.paddingOf(context).top + headerHeight + 6;
  double get insetEnd => footer + 14;
  double get chatEnd =>
      insetEnd +
      86 +
      (photos.isEmpty ? 0 : 88) +
      (museApproval == null ? 0 : 52) +
      (replyQuote.isEmpty ? 0 : 48) +
      (isAgent && bound && (busy || run != null)
          ? approval == null
                ? 80
                : 205
          : 0) +
      (input.text.length > 18 ? 65 : 0);
  void jump(int i) {
    if (i == section && i == 0) {
      bottom();
      return;
    }
    FocusScope.of(context).unfocus();
    stopMic();
    if (haptics) HapticFeedback.selectionClick();
    archiveOpen = false;
    section = i;
    if (i == 0 && items.isNotEmpty) bottom();
    refresh();
  }

  Widget dock() => Padding(
    padding: const EdgeInsets.fromLTRB(19, 4, 19, 3),
    child: frost(
      Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (c, box) {
            final width = box.maxWidth / sections.length;
            void slide(Offset point) {
              final i = (point.dx / width).floor().clamp(0, 4);
              if (i != section) jump(i);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => slide(d.localPosition),
              onHorizontalDragUpdate: (d) => slide(d.localPosition),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedPositioned(
                    duration: Duration(milliseconds: motion ? 260 : 0),
                    curve: Curves.easeOutCubic,
                    left: section * width,
                    top: 0,
                    bottom: 0,
                    width: width,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xc509090b),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.white10),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (int i = 0; i < sections.length; i++)
                        Expanded(
                          child: Semantics(
                            selected: i == section,
                            button: true,
                            child: Tooltip(
                              message: sections[i],
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => jump(i),
                                child: Center(
                                  child: AnimatedScale(
                                    scale: i == section ? 1.09 : .93,
                                    duration: Duration(
                                      milliseconds: motion ? 300 : 0,
                                    ),
                                    curve: Curves.easeOutBack,
                                    child: Badge(
                                      isLabelVisible:
                                          i == 3 && (approval != null || busy),
                                      backgroundColor: lime,
                                      child: Icon(
                                        symbols[i],
                                        size: 24,
                                        color: i == section
                                            ? Colors.white
                                            : Colors.white70,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
      radius: 36,
    ),
  );
  Widget toolbar() => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xe0090e10), Color(0x9e090e10), Color(0x00090e10)],
        stops: [0, .52, 1],
      ),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        MediaQuery.paddingOf(context).top + 3,
        14,
        3,
      ),
      child: SizedBox(
        height: headerHeight,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: frost(
                IconButton(
                  tooltip: '会话记录',
                  icon: const Icon(Icons.menu_rounded, size: 21),
                  onPressed: () {
                    query = '';
                    openMenu();
                  },
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showPet) pet(avatarSize),
                GestureDetector(
                  onTap: models,
                  behavior: HitTestBehavior.opaque,
                  child: frost(
                    Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width - 205,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Text(
                        petName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(15, Colors.white, FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.topRight,
              child: frost(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: '语音模式',
                      constraints: const BoxConstraints.tightFor(
                        width: 39,
                        height: 44,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        jump(0);
                        enterVoice();
                      },
                      icon: const Icon(Icons.graphic_eq_rounded, size: 21),
                    ),
                    PopupMenuButton<String>(
                      tooltip: '更多操作',
                      icon: const Icon(Icons.more_horiz_rounded),
                      padding: EdgeInsets.zero,
                      onSelected: (v) {
                        if (v == 'new') open();
                        if (v == 'models') models();
                        if (v == 'settings') settings();
                        if (v == 'share') shareChat();
                        if (v == 'history') {
                          query = '';
                          openMenu();
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'new', child: Text('新对话')),
                        const PopupMenuItem(
                          value: 'models',
                          child: Text('模型与思考强度'),
                        ),
                        const PopupMenuItem(
                          value: 'history',
                          child: Text('搜索会话'),
                        ),
                        if (items.isNotEmpty)
                          const PopupMenuItem(
                            value: 'share',
                            child: Text('分享对话文字'),
                          ),
                        const PopupMenuItem(
                          value: 'settings',
                          child: Text('设置'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget surface(List<Widget> children, {String? id}) => ListView(
    key: PageStorageKey(id ?? (archiveOpen ? 'archive' : sections[section])),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: EdgeInsets.fromLTRB(19, insetTop + 12, 19, insetEnd + 12),
    children: children,
  );
  Widget heading(String s, [String? action, VoidCallback? tap]) => Padding(
    padding: const EdgeInsets.only(top: 15, bottom: 11),
    child: Row(
      children: [
        Expanded(
          child: Text(s, style: style(17, Colors.white, FontWeight.w600)),
        ),
        if (action != null) TextButton(onPressed: tap, child: Text(action)),
      ],
    ),
  );
  Widget rowCard(
    IconData icon,
    String title,
    String sub,
    VoidCallback tap, {
    Widget? end,
    Color? tint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Material(
      color: const Color(0xb51a2023),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(21),
        side: const BorderSide(color: rim),
      ),
      child: ListTile(
        onTap: tap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: (tint ?? lime).withValues(alpha: .09),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 20, color: tint ?? lime),
        ),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style(15, Colors.white, FontWeight.w600),
        ),
        subtitle: sub.isEmpty
            ? null
            : Text(
                sub,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style(12, muted),
              ),
        trailing:
            end ?? const Icon(Icons.chevron_right, color: muted, size: 18),
      ),
    ),
  );
  Widget headline(String title, String sub) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: style(27, Colors.white, FontWeight.w700)),
        const SizedBox(height: 7),
        Text(sub, style: style(14, Colors.white70)),
      ],
    ),
  );
  Widget prose(String text) {
    if (!text.contains('```') && !text.contains('**') && !text.contains('# '))
      return SelectableText(text, style: style(font).copyWith(height: 1.62));
    final parts = text.split('```');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, chunk) in parts.indexed)
          if (chunk.trim().isNotEmpty)
            if (i.isOdd)
              codeBlock(chunk)
            else
              SelectableText.rich(
                TextSpan(
                  children: [
                    for (final line in chunk.trim().split('\n')) ...[
                      for (final (j, span)
                          in line
                              .replaceFirst(RegExp(r'^#{1,6} '), '')
                              .split('**')
                              .indexed)
                        TextSpan(
                          text: span,
                          style: style(
                            line.startsWith('#') ? font + 2 : font,
                            Colors.white,
                            j.isOdd || line.startsWith('#')
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ).copyWith(height: 1.6),
                        ),
                      const TextSpan(text: '\n'),
                    ],
                  ],
                ),
              ),
      ],
    );
  }

  Widget codeBlock(String chunk) {
    final line = chunk.indexOf('\n');
    final tagged =
        line >= 0 &&
        line < 25 &&
        RegExp(r'^[a-zA-Z0-9_+.#-]*$').hasMatch(chunk.substring(0, line));
    final code = tagged
        ? chunk.substring(line + 1).trimRight()
        : chunk.trimRight();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.fromLTRB(14, 0, 8, 13),
      decoration: glass(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tagged && line > 0 ? chunk.substring(0, line) : '代码',
                style: style(12, lime),
              ),
              IconButton(
                tooltip: '复制代码',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  notice('已复制代码');
                },
                icon: const Icon(Icons.copy, size: 16),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(
              code,
              style: const TextStyle(
                fontFamily: 'Menlo',
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget landing() {
    final h = DateTime.now().hour;
    final greeting = h < 5
        ? '夜深了'
        : h < 11
        ? '早上好'
        : h < 14
        ? '中午好'
        : h < 18
        ? '下午好'
        : '晚上好';
    return ListView(
      padding: EdgeInsets.fromLTRB(20, insetTop + 24, 20, chatEnd),
      children: [
        Text('$greeting。', style: style(31, Colors.white, FontWeight.w600)),
        Text('今天想做点什么？', style: style(26, lime, FontWeight.w600)),
        const SizedBox(height: 28),
        frost(
          Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isAgent
                          ? Icons.hub_outlined
                          : Icons.auto_awesome_outlined,
                      size: 19,
                      color: lime,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        isAgent
                            ? 'Hermes Agent'
                            : online
                            ? profileLabel(config)
                            : '从这里开始',
                        style: style(16, Colors.white, FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      tooltip: '新对话',
                      onPressed: () => open(),
                      icon: const Icon(Icons.edit_square, size: 19),
                    ),
                  ],
                ),
                Text(
                  isMuse
                      ? '打开工作台查看远程会话、记忆和技能。'
                      : isAgent
                      ? '查看远程会话，或把任务交给你的智能体。'
                      : online
                      ? '已保存连接 · 思考强度${effortNames[config["effort"] ?? "auto"]}'
                      : '先试试离线话题，或连接自己的模型。',
                  style: style(13, Colors.white70),
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: isMuse
                            ? museHub
                            : isAgent
                            ? hub
                            : models,
                        child: Text(
                          isAgent || isMuse
                              ? '工作台'
                              : online
                              ? '切换模型'
                              : '添加模型',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => jump(3),
                        child: Text(
                          '待办 · ${todos.where((e) => e['done'] != true).length}',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          radius: 24,
        ),
        heading('灵感漫游', '换一组', () {
          page = (page + 2) % ideas.length;
          refresh();
        }),
        Row(
          children: [
            for (int n = page; n < page + 2; n++) ...[
              if (n != page) const SizedBox(width: 12),
              Expanded(
                child: Mood(
                  ideas[n].$1,
                  ideas[n].$2,
                  n,
                  () => send(ideas[n].$3),
                ),
              ),
            ],
          ],
        ),
        if (history.isNotEmpty) ...[
          heading('最近聊天', '全部', () => jump(1)),
          for (final chat in history.take(3)) chatRow(chat),
        ],
      ],
    );
  }

  Widget chatRow(Map c) => rowCard(
    c['pin'] == true ? Icons.push_pin : Icons.chat_bubble_outline,
    c['title'] ?? summaryText(c['items'][0]),
    summaryText(c['items'].last),
    () => open(c as Data),
    end: IconButton(
      icon: const Icon(Icons.edit_outlined, size: 17, color: muted),
      onPressed: () => editText(
        '重命名会话',
        c['title'] ?? summaryText(c['items'][0]),
        (v) => c['title'] = v,
      ),
    ),
  );
  void editText(String title, String initial, ValueChanged<String> save) {
    var text = initial;
    sheet(
      title,
      (c) => Column(
        children: [
          TextFormField(
            autofocus: true,
            initialValue: text,
            minLines: 2,
            maxLines: 7,
            decoration: const InputDecoration(hintText: '写点什么…'),
            onChanged: (v) => text = v,
          ),
          gap,
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                if (text.trim().isEmpty) return;
                save(text.trim());
                persist();
                refresh();
                Navigator.pop(c);
              },
              child: const Text('保存'),
            ),
          ),
        ],
      ),
    );
  }

  void composeDraft(String text) {
    if (input.text.isNotEmpty) {
      input.text += '\n$text';
    } else {
      input.text = text;
    }
    input.selection = TextSelection.collapsed(offset: input.text.length);
    jump(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && section == 0) composerFocus.requestFocus();
    });
  }

  void shareText(String text) =>
      _StudioState.platform.invokeMethod<void>('share', text);
  void shareChat() => shareText(
    items
        .map((m) => '${m["role"] == "user" ? "我" : "小趴菜"}\n${m["content"]}')
        .join('\n\n'),
  );
  void clipItem(List store, String value) {
    store.insert(0, {
      'text': value,
      'done': false,
      'date': DateTime.now().toIso8601String().substring(0, 10),
    });
    persist();
    refresh();
  }

  void itemMenu(List store, Map item) {
    sheet(
      store == todos ? '任务详情' : '资料详情',
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(item['text'], style: style(16)),
          gap,
          ListTile(
            leading: const Icon(Icons.chat_outlined),
            title: const Text('带入聊天草稿'),
            onTap: () {
              Navigator.pop(c);
              composeDraft(item['text']);
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('编辑'),
            onTap: () {
              Navigator.pop(c);
              editText('编辑', item['text'], (v) => item['text'] = v);
            },
          ),
          if (store != todos)
            ListTile(
              leading: const Icon(Icons.check_box_outlined),
              title: const Text('转为待办'),
              onTap: () {
                Navigator.pop(c);
                clipItem(todos, item['text']);
                notice('已加入任务');
              },
            ),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('分享'),
            onTap: () {
              Navigator.pop(c);
              shareText(item['text']);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('删除'),
            onTap: () async {
              if (await confirm('删除此条记录？') && c.mounted) {
                store.remove(item);
                persist();
                refresh();
                Navigator.pop(c);
              }
            },
          ),
        ],
      ),
    );
  }

  void messageMenu(Map m) {
    final String text = m['content'];
    sheet(
      '消息操作',
      (ctx) => Column(
        children: [
          for (final (label, icon, fn) in <(String, IconData, VoidCallback)>[
            (
              '引用回复',
              Icons.format_quote,
              () {
                replyQuote = text;
                refresh();
              },
            ),
            (
              '收藏到资料',
              Icons.bookmark_border,
              () {
                clipItem(clips, text);
                notice('已收藏到资料');
              },
            ),
            (
              '创建待办',
              Icons.check_box_outlined,
              () => editText('创建待办', text, (v) => clipItem(todos, v)),
            ),
            (
              '复制文字',
              Icons.copy,
              () {
                Clipboard.setData(ClipboardData(text: text));
                notice('已复制');
              },
            ),
            ('分享', Icons.ios_share, () => shareText(text)),
          ])
            ListTile(
              leading: Icon(icon, color: lime),
              title: Text(label),
              onTap: () {
                Navigator.pop(ctx);
                fn();
              },
            ),
        ],
      ),
    );
  }

  Widget archivePage() {
    final sets = [history, clips, notes];
    final visible = sets[shelf].where(
      (m) => m.toString().toLowerCase().contains(search.toLowerCase()),
    );
    return surface([
      heading('我的资料', '返回资源库', () {
        archiveOpen = false;
        refresh();
      }),
      TextFormField(
        initialValue: search,
        onChanged: (v) {
          search = v;
          refresh();
        },
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: '搜索当前分类',
        ),
      ),
      gap,
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 0, label: Text('会话')),
          ButtonSegment(value: 1, label: Text('收藏')),
          ButtonSegment(value: 2, label: Text('笔记')),
        ],
        selected: {shelf},
        onSelectionChanged: (s) {
          shelf = s.first;
          refresh();
        },
      ),
      heading(
        '${visible.length} 条记录',
        '写笔记',
        () => editText('新建笔记', '', (v) {
          clipItem(notes, v);
          shelf = 2;
          search = '';
        }),
      ),
      if (visible.isEmpty)
        Text(
          ['这里会显示你的聊天记录。', '在消息菜单中选择「收藏到资料」。', '记下一个想法，随时带入聊天。'][shelf],
          style: style(14, muted),
        ),
      for (final m in visible)
        if (shelf == 0)
          chatRow(m)
        else
          rowCard(
            shelf == 1 ? Icons.bookmark_border : Icons.sticky_note_2_outlined,
            m['text'],
            m['date'],
            () => itemMenu(sets[shelf], m),
          ),
    ]);
  }

  Widget inspiration() => surface([
    headline('点子', '选一个方向，修改提示词后再发送。'),
    if (isMuse) museCard('ideas'),
    if (isAgent)
      rowCard(
        Icons.extension_outlined,
        'Hermes 技能库',
        '从网关加载已安装的技能',
        () => resources('技能库', '/v1/skills'),
      ),
    rowCard(
      Icons.nightlight_outlined,
      '小趴菜晚报',
      '回顾本次对话的决定和下一步',
      () {
        if (items.isEmpty) {
          notice('请先打开一段会话');
          return;
        }
        jump(0);
        send(recap);
      },
      tint: const Color(0xffc5adff),
    ),
    heading('实用模板'),
    for (final (icon, title, text) in [
      (Icons.travel_explore, '规划旅行', '帮我规划一段旅行，先问我目的地、时间和预算，再比较交通与住宿。'),
      (Icons.shopping_bag_outlined, '购物比价', '请根据我提供的价格、保修和需求，列出三个备选方案及其取舍。'),
      (Icons.calendar_month_outlined, '日程整理', '帮我整理今天的日程，标出冲突，预留休息时间。'),
      (Icons.savings_outlined, '订阅盘点', '请根据我粘贴的订阅清单计算年度成本，列出可以合并的项目。'),
    ])
      rowCard(icon, title, text, () => composeDraft(text)),
    heading('陪伴与创意'),
    for (int n = 0; n < ideas.length; n += 2)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            for (int i = n; i < n + 2; i++) ...[
              if (i > n) const SizedBox(width: 12),
              Expanded(
                child: Mood(
                  ideas[i].$1,
                  ideas[i].$2,
                  i,
                  () => composeDraft(ideas[i].$3),
                ),
              ),
            ],
          ],
        ),
      ),
  ]);
  Widget tasks() {
    final count = todos.where((v) => v['done'] == true).length;
    return surface([
      headline('目标', '本地待办与 Hermes 的执行记录'),
      if (isMuse) museCard('goals'),
      frost(
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '已完成  $count / ${todos.length}',
                style: style(17, lime, FontWeight.w600),
              ),
              gap,
              LinearProgressIndicator(
                value: todos.isEmpty ? 0 : count / todos.length,
                color: lime,
                backgroundColor: rim,
                borderRadius: BorderRadius.circular(6),
              ),
              gap,
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () =>
                      editText('新建任务', '', (v) => clipItem(todos, v)),
                  icon: const Icon(Icons.add),
                  label: const Text('新建待办'),
                ),
              ),
            ],
          ),
        ),
        radius: 24,
      ),
      if (busy || history.any((c) => c['run'] != null)) heading('进行中'),
      if (busy)
        rowCard(
          Icons.bolt,
          approval != null
              ? '需要你确认'
              : stage.isEmpty
              ? '正在回复'
              : stage,
          '点此返回聊天查看进度',
          () => jump(0),
        ),
      for (final c in history)
        if (c['run'] != null && (!busy || c != current))
          rowCard(Icons.refresh, summaryText(c['items'].last), '点击重连原网关任务', () {
            if (!isAgent || config['url'] != c['gateway']) {
              notice('请切换到原网关');
              return;
            }
            open(c);
            resumeRun();
          }),
      if (todos.isNotEmpty) heading('我的待办'),
      for (final done in [false, true])
        for (final m in todos)
          if (m['done'] == done)
            Card(
              color: panel,
              child: ListTile(
                leading: Checkbox(
                  value: done,
                  onChanged: (v) {
                    m['done'] = v;
                    persist();
                    refresh();
                  },
                ),
                title: Text(
                  m['text'],
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? muted : Colors.white,
                  ),
                ),
                trailing: const Icon(Icons.more_horiz),
                onTap: () => itemMenu(todos, m),
              ),
            ),
      heading('执行记录'),
      if (!history.any((c) => c['lastRun'] != null))
        Text('Hermes 任务结束后，点这里的记录可查看步骤。', style: style(14, muted)),
      for (final c in history)
        if (c['lastRun'] != null)
          rowCard(
            Icons.timeline,
            summaryText(c['items'].last),
            '${c['lastRun']}',
            () => timeline(['任务 · ${c['lastRun']}', ...?c['steps']]),
          ),
    ]);
  }

  Widget activityPage() {
    final events =
        <({String title, String text, IconData icon, VoidCallback tap})>[
          for (final chat in history.where((c) => c['items'].isNotEmpty))
            (
              title:
                  chat['title']?.toString() ?? summaryText(chat['items'].first),
              text: summaryText(chat['items'].last),
              icon: Icons.forum_outlined,
              tap: () => open(chat),
            ),
        ];
    return surface([
      headline('动态', '本机对话与目标进展'),
      if (isMuse) museCard('feed'),
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 0, label: Text('最近对话')),
          ButtonSegment(value: 1, label: Text('目标进展')),
        ],
        selected: {feed},
        onSelectionChanged: (v) {
          feed = v.first;
          refresh();
        },
      ),
      gap,
      if (feed == 0) ...[
        if (events.isEmpty)
          rowCard(Icons.chat_outlined, '开始第一段对话', '对话摘要会出现在这里', () => jump(0)),
        for (final e in events)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(e.icon, color: lime),
                title: Text(
                  e.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: style(18, Colors.white, FontWeight.w600),
                ),
                subtitle: Text(
                  e.text,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: style(15, muted),
                ),
                onTap: e.tap,
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: '收藏动态',
                    onPressed: () {
                      clipItem(clips, e.text);
                      notice('已收藏到资源库');
                    },
                    icon: const Icon(Icons.favorite_border),
                  ),
                  TextButton.icon(
                    onPressed: e.tap,
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('继续聊'),
                  ),
                ],
              ),
              const Divider(color: rim),
            ],
          ),
      ] else ...[
        if (todos.isEmpty)
          rowCard(Icons.flag_outlined, '创建目标', '设置第一项待办', () => jump(3)),
        for (final v in todos)
          rowCard(
            v['done'] == true ? Icons.check_circle : Icons.timelapse,
            v['text'],
            '${v["date"]} · ${v["done"] == true ? "已完成" : "追踪中"}',
            () => itemMenu(todos, v),
          ),
      ],
    ]);
  }

  List<String> get media => [
    for (final c in history)
      for (final m in c['items']) ...pictures(m),
  ];
  void attachments() {
    final recent = media.take(8).toList();
    Future<List> loadMedia(bool request) async {
      try {
        return await _StudioState.platform.invokeListMethod('recents', {
              'request': request,
            }) ??
            [];
      } on PlatformException {
        return [];
      } on MissingPluginException {
        return [];
      }
    }

    var pending = loadMedia(false);
    String duration(int seconds) =>
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    sheet(
      '资源库',
      (c) {
        void pick(String action) {
          Navigator.pop(c);
          call(action);
        }

        Widget thumbnail(Map row) {
          final seconds = (row['duration'] as num).round();
          return Semantics(
            label: seconds > 0 ? '视频 ${duration(seconds)}' : '照片',
            button: true,
            child: GestureDetector(
              onTap: () {
                Navigator.pop(c);
                call('recent', {'id': row['id']});
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: SizedBox(
                  width: 82,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(row['thumb'], fit: BoxFit.cover),
                      const Positioned(
                        top: 5,
                        right: 5,
                        child: Icon(
                          Icons.circle_outlined,
                          color: Colors.white,
                          shadows: [Shadow(blurRadius: 4)],
                        ),
                      ),
                      if (seconds > 0)
                        Positioned(
                          bottom: 4,
                          left: 6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(duration(seconds), style: style(12)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        Widget tile(String label, IconData icon, String action) => Material(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(17),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => pick(action),
            child: SizedBox(
              width: 82,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 27),
                  const SizedBox(height: 5),
                  Text(label, style: style(12)),
                ],
              ),
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 82,
              child: StatefulBuilder(
                builder: (context, redraw) => FutureBuilder<List>(
                  future: pending,
                  builder: (context, snapshot) {
                    final rows = snapshot.data ?? [];
                    return ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        tile('拍照', Icons.camera_alt_outlined, 'camera'),
                        if (rows.isEmpty) ...[
                          const SizedBox(width: 8),
                          tile('相册', Icons.photo_library_outlined, 'photo'),
                        ],
                        for (final row in rows)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: row['prompt'] == true
                                ? SizedBox(
                                    width: 128,
                                    child: TextButton.icon(
                                      onPressed: () => redraw(
                                        () => pending = loadMedia(true),
                                      ),
                                      icon: const Icon(
                                        Icons.photo_library_outlined,
                                      ),
                                      label: const Text('显示最近\n照片和视频'),
                                    ),
                                  )
                                : thumbnail(row),
                          ),
                        for (final data in recent)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: GestureDetector(
                              onTap: () {
                                Navigator.pop(c);
                                attach(data);
                                refresh();
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(17),
                                child: Image.memory(
                                  base64Decode(data),
                                  width: 82,
                                  cacheWidth: 200,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 22),
            Material(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(21),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.attach_file_rounded),
                    title: const Text('添加文件'),
                    subtitle: const Text('TXT、MD、CSV、JSON · ≤ 64 KB'),
                    onTap: () => pick('file'),
                  ),
                  const Divider(height: 1, indent: 54),
                  ListTile(
                    leading: const Icon(Icons.play_circle_outline_rounded),
                    title: const Text('添加视频'),
                    subtitle: const Text('提取 4 帧拼图，不发送原片或声音'),
                    onTap: () => pick('video'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      trailing: (c) => TextButton(
        onPressed: () {
          Navigator.pop(c);
          call('photo');
        },
        child: Text('查看全部', style: style(16, const Color(0xff409cff))),
      ),
    );
  }

  Widget libraryPage() => archiveOpen
      ? archivePage()
      : surface([
          Row(
            children: [
              Expanded(
                child: Text(
                  '资源库',
                  style: style(26, Colors.white, FontWeight.bold),
                ),
              ),
              TextButton(onPressed: settings, child: const Text('设置')),
            ],
          ),
          gap,
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('文件')),
              ButtonSegment(value: true, label: Text('图片')),
            ],
            selected: {gallery},
            onSelectionChanged: (s) {
              gallery = s.first;
              refresh();
            },
          ),
          gap,
          if (gallery) ...[
            if (media.isEmpty) Text('聊天中发送的图片会保存在这里。', style: style(14, muted)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final data in media)
                  GestureDetector(
                    onTap: () => sheet(
                      '图片',
                      (c) => Column(
                        children: [
                          GestureDetector(
                            onTap: () => preview([data], 0),
                            child: Image(image: source(data)),
                          ),
                          gap,
                          FilledButton(
                            onPressed: () {
                              Navigator.pop(c);
                              attach(data);
                              jump(0);
                            },
                            child: const Text('带入聊天'),
                          ),
                        ],
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image(
                        image: source(data),
                        width: (MediaQuery.sizeOf(context).width - 58) / 3,
                        height: 104,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
              ],
            ),
          ] else ...[
            rowCard(
              Icons.folder_open_outlined,
              '会话、收藏与笔记',
              '${history.length} 段会话 · ${clips.length} 个收藏 · ${notes.length} 篇笔记',
              () {
                archiveOpen = true;
                refresh();
              },
            ),
            rowCard(
              Icons.upload_file_rounded,
              '导入文本文件',
              '保存为本地笔记，可带入聊天',
              () => call('file'),
            ),
            for (final note in notes)
              rowCard(
                Icons.description_outlined,
                note['text'],
                note['date'],
                () => itemMenu(notes, note),
              ),

            heading('连接'),
            rowCard(
              Icons.auto_awesome_outlined,
              '模型与连接',
              online ? profileLabel(config) : '添加 Hermes 或通用模型',
              models,
            ),
          ],
          rowCard(
            Icons.bubble_chart_outlined,
            'nanoMuse',
            '会话、记忆、提醒与技能',
            museHub,
          ),
          heading('Hermes Agent'),
          rowCard(
            Icons.hub_outlined,
            '工作台',
            isAgent ? '查看会话、技能和工具' : '连接自己的 Hermes 网关',
            isAgent ? hub : models,
          ),
          if (isAgent) ...[
            rowCard(
              Icons.cloud_outlined,
              '远程会话',
              '继续服务器上的对话',
              () => resources('远程会话', '/api/sessions'),
            ),
            rowCard(
              Icons.extension_outlined,
              '工具集',
              '查看启用状态与工具清单',
              () => resources('工具集', '/v1/toolsets'),
            ),
          ],
          heading('快捷操作'),
          rowCard(Icons.ios_share, '分享当前对话', '仅分享文字，不含图片或连接配置', () {
            if (items.isEmpty) {
              notice('请先打开一段对话');
              return;
            }
            shareChat();
          }),
          rowCard(Icons.add_comment_outlined, '新对话', '保留已有的会话记录', () => open()),
          gap,
          Center(child: Text('小趴菜   v2.4.0', style: style(12, muted))),
        ]);
}
