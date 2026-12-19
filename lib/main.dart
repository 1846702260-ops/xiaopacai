import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'scene.dart';
import 'pet.dart';
import 'hermes.dart';
import 'dart:io';
part 'preferences.dart';
part 'agent.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const Pocket());
}

class Pocket extends StatelessWidget {
  const Pocket({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: '小趴菜',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: ink,
      colorScheme: ColorScheme.fromSeed(
        seedColor: lime,
        brightness: Brightness.dark,
        primary: lime,
        surface: panel,
      ),
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: .055),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    home: const Studio(),
  );
}

const ideas = [
  ('心情树洞', '把心事说给我听', '我想聊聊心事，请慢慢听我说。', '放松一下肩膀。今天有没有一个瞬间，你很希望有人站在你这边？'),
  (
    '睡前电台',
    '听一则晚安故事',
    '给我讲一个温柔的睡前故事。',
    '月亮下班时，总在灯塔边坐一会儿。今晚，守塔的小猫递给它一杯热牛奶。\n\n“海浪数到哪儿了？”月亮问。\n\n“数到你闭上眼睛。”小猫把灯调暗了一格，整片海都轻了下来。',
  ),
  (
    '灵感盲盒',
    '解锁一个新点子',
    '给我一个今天就能完成的创意挑战。',
    '从相册里挑三张毫不相干的照片，把它们当作一部电影的开头、转折和结尾。你会给这部电影起什么名字？',
  ),
  (
    '今日计划',
    '把目标拆成小步',
    '帮我梳理一下今天的计划。',
    '今天只完成一件事，你希望是什么？先写下一个五分钟内能做完的小动作，再给它定一个开始时间。',
  ),
  ('呼吸片刻', '留一分钟给自己', '带我做一次简短的放松练习。', '双脚踩实地面。吸气数到四，慢慢呼气数到六。按舒服的节奏重复五次。'),
  (
    '周末漫游',
    '收集身边的小惊喜',
    '设计一次不用花钱的城市探险。',
    '沿着有树荫的路走，拍一扇特别的窗、一处倒影和一朵没见过的花。把它们拼成一张城市明信片。',
  ),
  ('文字润色', '让表达更自然', '帮我润色一段文字，请先问我使用场景。', '把最想让对方记住的一句话放在开头。再读一遍，删掉重复的语气词。'),
  (
    '破冰话题',
    '打开一段新对话',
    '给我三个轻松的破冰问题。',
    '最近一次笑出声是因为什么？\n如果能瞬间学会一门手艺，你选什么？\n明天放假，你想在哪儿醒来？',
  ),
];
const recap = '请根据本段对话生成小趴菜晚报，分成「聊了什么」「已确认」「下一步」，不要编造。';
typedef Data = Map<String, dynamic>;

class Studio extends StatefulWidget {
  const Studio({super.key});
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> with WidgetsBindingObserver {
  static const platform = MethodChannel('pocket');
  final input = TextEditingController(), scroll = ScrollController();
  final scaffold = GlobalKey<ScaffoldState>();
  List<dynamic> history = [];
  Data current = {'items': []}, config = {};
  List get items => current['items'];
  String photo = '',
      partial = '',
      persona = '',
      query = '',
      prefix = '',
      error = '';
  bool busy = false,
      recording = false,
      voice = false,
      auto = false,
      stream = true,
      saving = false;
  int page = 0, token = 0, speaking = -1;
  bool motion = true,
      haptics = true,
      showPet = true,
      progress = true,
      controlling = false;
  int plays = 0;
  double font = 16, rate = 1;
  Hermes? connection;
  Data? approval;
  String stage = '';
  final List<String> tools = [];
  bool get online => config['model'] != null;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    platform.setMethodCallHandler(receive);
    call('load');
    call('restore');
    input.addListener(refresh);
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    token++;
    releaseAgent();
    WidgetsBinding.instance.removeObserver(this);
    platform.setMethodCallHandler(null);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && recording) stopMic();
  }

  Future<void> call(String name, [Data fields = const {}]) async {
    try {
      await platform.invokeMethod<void>('action', {'action': name, ...fields});
    } on MissingPluginException {
      if (name == 'save' || name == 'chat' || name == 'mic')
        notice('此功能需要 iPhone');
    }
  }

  void notice(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> receive(MethodCall event) async {
    if (!mounted) return;
    final v = event.arguments;
    switch (event.method) {
      case 'config':
        config = Map<String, dynamic>.from(v);
      case 'history':
        final data = jsonDecode(v);
        history = data['history'] ?? [];
        persona = data['persona'] ?? '';
        auto = data['auto'] ?? false;
        motion = data['motion'] ?? true;
        haptics = data['haptics'] ?? true;
        showPet = data['showPet'] ?? true;
        progress = data['progress'] ?? true;
        rate = (data['rate'] ?? 1).toDouble();
        font = (data['font'] ?? 16).toDouble();
        plays = data['plays'] ?? 0;
        stream = data['stream'] ?? true;
      case 'saved':
        saving = false;
        if (v == true) {
          open();
          call('load');
          notice('连接已保存');
        } else {
          notice('钥匙串写入失败');
        }
      case 'photo':
        photo = v;
      case 'notice':
        notice(v);
      case 'delta':
        if (busy && !isAgent) {
          partial += v;
          bottom();
        }
      case 'answer':
        if (busy && !isAgent) finish(v);
      case 'error':
        busy = false;
        partial = '';
        error = v;
        notice(v);
      case 'dictation':
        if (recording) {
          input.text = prefix + v;
          input.selection = TextSelection.collapsed(offset: input.text.length);
        }
      case 'micError':
        recording = false;
        notice(v);
      case 'micEnd':
        recording = false;
      case 'spoken':
        speaking = -1;
    }
    refresh();
  }

  void persist() {
    call('persist', {
      'json': jsonEncode({
        'history': history,
        'motion': motion,
        'haptics': haptics,
        'showPet': showPet,
        'progress': progress,
        'font': font,
        'rate': rate,
        'plays': plays,
        'persona': persona,
        'auto': auto,
        'stream': stream,
      }),
    });
  }

  void bottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    });
  }

  void stopMic() {
    if (recording) call('stopMic');
    recording = false;
    refresh();
  }

  void mic() {
    if (recording) {
      stopMic();
      return;
    }
    stopSound();
    prefix = input.text;
    recording = true;
    call('mic');
    refresh();
  }

  void stopSound() {
    call('speak', {'text': ''});
    speaking = -1;
  }

  void speak(int n) {
    if (recording) return;
    final off = speaking == n;
    stopSound();
    if (!off) {
      speaking = n;
      call('speak', {'text': items[n]['content'], 'rate': rate});
    }
    refresh();
  }

  void interrupt() {
    if (!isAgent) {
      cancel();
      return;
    }
    if (run == null) {
      notice('正在取得任务编号，请稍候');
      return;
    }
    command('stop', {});
  }

  void cancel() {
    releaseAgent();
    token++;
    busy = false;
    partial = '';
    error = '';
    call('cancel');
    stopMic();
    stopSound();
    refresh();
  }

  void open([Data? chat]) {
    if (isAgent && busy && run == null) {
      notice('正在取得任务编号，请稍候');
      return;
    }
    cancel();
    current = chat ?? {'items': []};
    voice = false;
    input.clear();
    photo = '';
    query = '';
    refresh();
    bottom();
  }

  void finish(String text, {Data? metadata}) {
    busy = false;
    partial = '';
    items.add({
      'role': 'assistant',
      'content': text,
      if (metadata != null) 'meta': metadata,
      'digest': items.last['content'] == recap,
    });
    persist();
    refresh();
    bottom();
    if ((auto || voice) && !recording) speak(items.length - 1);
  }

  void send([String? prompt]) {
    if (busy || saving) return;
    if (run != null) {
      if (bound) {
        resumeRun();
      } else {
        notice('请先连接原网关');
      }
      return;
    }
    if (current['gateway'] != null && !bound) {
      notice('请切回原网关或新建对话');
      return;
    }
    if (current['request'] != null) {
      notice('上次提交未确认，请先重试或新建对话');
      return;
    }
    if (prompt != null && (input.text.trim().isNotEmpty || photo.isNotEmpty)) {
      notice('请先发送输入框中的内容');
      return;
    }
    stopMic();
    final text = prompt ?? input.text.trim();
    if (text.isEmpty && photo.isEmpty) return;
    if (photo.isNotEmpty && !online) {
      settings();
      return;
    }
    history.remove(current);
    history.insert(0, current);
    items.add({
      'role': 'user',
      'content': text.isEmpty ? '请描述这张图片' : text,
      if (photo.isNotEmpty) 'image': photo,
    });
    photo = '';
    input.clear();
    persist();
    reply();
  }

  Future<void> reply() async {
    if (busy) return;
    if (current['gateway'] != null && !bound) {
      notice('请切回原网关或新建对话');
      return;
    }
    stopSound();
    busy = true;
    partial = '';
    error = '';
    refresh();
    bottom();
    if (haptics) HapticFeedback.lightImpact();
    final id = ++token;
    if (isAgent) {
      await agentTurn(id);
      return;
    }
    if (!online) {
      final q = items.last['content'];
      await Future.delayed(const Duration(milliseconds: 550));
      if (id != token || !mounted) return;
      final result = ideas.where((x) => x.$3 == q);
      finish(
        q == recap
            ? '本地话题摘录\n\n${items.reversed.where((m) => m['role'] == 'user' && m['content'] != recap).take(5).map((m) => '· ${m['content']}').join('\n')}'
            : result.isNotEmpty
            ? result.first.$4
            : '现在是离线体验。你可以先听个睡前故事，或在「设置」中接入模型，和我自由聊天。',
      );
      return;
    }
    final messages = <Data>[
      {
        'role': 'system',
        'content': persona.isEmpty ? '你是小趴菜，温暖、自然、简洁的中文助手。' : persona,
      },
    ];
    for (final m in items.skip(math.max(0, items.length - 16))) {
      messages.add({
        'role': m['role'],
        'content': m['image'] == null
            ? m['content']
            : [
                {'type': 'text', 'text': m['content']},
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:image/jpeg;base64,${m['image']}'},
                },
              ],
      });
    }
    call('chat', {'stream': stream, 'messages': messages});
  }

  void enterVoice() {
    if (!online) {
      settings();
      return;
    }
    if (busy || photo.isNotEmpty || run != null) return;
    FocusScope.of(context).unfocus();
    stopMic();
    voice = true;
    refresh();
  }

  Widget bar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    child: Row(
      children: [
        round(Icons.menu_rounded, () {
          query = '';
          scaffold.currentState?.openDrawer();
        }, label: '会话记录'),
        Expanded(
          child: items.isEmpty && MediaQuery.sizeOf(context).height < 610
              ? const SizedBox()
              : GestureDetector(
                  onTap: settings,
                  child: Column(
                    children: [
                      Text(
                        '小趴菜',
                        style: style(18, Colors.white, FontWeight.w600),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.circle, size: 6, color: lime),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              online ? config['model'] : '离线 · 连接 Hermes',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style(11, Colors.white70),
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down,
                            size: 14,
                            color: Colors.white60,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
        round(Icons.edit_square, () => open(), label: '新对话'),
      ],
    ),
  );
  Widget home() => LayoutBuilder(
    builder: (context, box) {
      final h = box.maxHeight;
      final compact = MediaQuery.sizeOf(context).height < 740;
      final hour = DateTime.now().hour;
      final greeting = hour < 5
          ? '夜深了'
          : hour < 11
          ? '早上好'
          : hour < 14
          ? '中午好'
          : hour < 18
          ? '下午好'
          : '晚上好';
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 21),
        child: Column(
          children: [
            SizedBox(height: math.max(50, h - (compact ? 171 : 274))),
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                notice('耳机戴好了，我在听。');
              },
              child: Text.rich(
                TextSpan(
                  style: style(
                    compact ? 22 : 26,
                    Colors.white,
                    FontWeight.w600,
                  ),
                  children: [
                    TextSpan(text: '$greeting，'),
                    const TextSpan(
                      text: '我是小趴菜',
                      style: TextStyle(color: lime),
                    ),
                  ],
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 8),
              Text(
                isAgent ? '准备好接收任务 · 长按小趴菜互动' : '轻点小趴菜，或长按和我互动',
                style: style(14, muted),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAgent ? 'Hermes 工作台' : '灵感漫游',
                  style: style(14, Colors.white70, FontWeight.w500),
                ),
                if (isAgent)
                  TextButton.icon(
                    onPressed: hub,
                    icon: const Icon(Icons.hub_outlined, size: 16),
                    label: const Text('全部'),
                  )
                else
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => page = (page + 2) % ideas.length),
                    icon: const Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: muted,
                    ),
                    label: Text('换一组', style: style(12, muted)),
                  ),
              ],
            ),
            if (isAgent)
              Row(
                children: [
                  Expanded(
                    child: Mood(
                      '远程会话',
                      '继续网关上的对话',
                      4,
                      () => resources('远程会话', '/api/sessions'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Mood(
                      '技能库',
                      '查看已安装技能',
                      6,
                      () => resources('技能库', '/v1/skills'),
                    ),
                  ),
                ],
              )
            else
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 330),
                child: Row(
                  key: ValueKey(page),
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
              ),
          ],
        ),
      );
    },
  );
  Widget bubble(int n) {
    final m = items[n],
        mine = m['role'] == 'user',
        digest = m['digest'] == true;
    final String text = m['content'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (!mine)
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: lime, size: 18),
                const SizedBox(width: 9),
                Text(
                  digest ? '小趴菜晚报' : '小趴菜',
                  style: style(14, lime, FontWeight.w600),
                ),
              ],
            ),
          Container(
            margin: const EdgeInsets.only(top: 8),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * (mine ? 0.78 : 0.91),
            ),
            decoration: mine
                ? glass(color: lime, radius: 20)
                : digest
                ? glass()
                : null,
            padding: mine || digest
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
                : EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (m['image'] != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(base64Decode(m['image']), height: 155),
                  ),
                SelectableText(
                  text == recap ? '生成本次对话的晚报' : text,
                  style: style(
                    font,
                    mine ? ink : Colors.white,
                  ).copyWith(height: 1.6),
                ),
              ],
            ),
          ),
          if (!mine && m['meta'] != null)
            InkWell(
              onTap: () => timeline([
                if (m['meta']['id'] != null) '任务编号 · ${m['meta']['id']}',
                ...m['meta']['steps'],
              ]),
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Row(
                  children: [
                    const Icon(Icons.timeline, size: 16, color: lime),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Hermes · ${m['meta']['state']}${m['meta']['tokens'] == null ? '' : '   ·   ${m['meta']['tokens']} tokens'}',
                        style: style(12, muted),
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 15, color: muted),
                  ],
                ),
              ),
            ),
          if (!mine)
            Row(
              children: [
                IconButton(
                  tooltip: '复制',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: text));
                    notice('已复制');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 17, color: muted),
                ),
                IconButton(
                  tooltip: '朗读',
                  onPressed: () => speak(n),
                  icon: Icon(
                    speaking == n
                        ? Icons.stop_circle_outlined
                        : Icons.volume_up_outlined,
                    size: 20,
                    color: muted,
                  ),
                ),
                if (n == items.length - 1 &&
                    !busy &&
                    !isAgent &&
                    current["gateway"] == null)
                  IconButton(
                    tooltip: '重新生成',
                    onPressed: () {
                      items.removeLast();
                      reply();
                    },
                    icon: const Icon(Icons.refresh, size: 20, color: muted),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget conversation() => ListView.builder(
    controller: scroll,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    itemCount: items.length + 1,
    itemBuilder: (context, i) {
      if (i < items.length) return bubble(i);
      if (busy)
        return Text(
          partial.isEmpty ? '✦  正在思考…' : partial,
          style: style(font, partial.isEmpty ? lime : Colors.white),
        );
      if (run != null) return const SizedBox.shrink();
      if (items.last['role'] == 'user' &&
          (!current.containsKey('gateway') || bound))
        return TextButton.icon(
          onPressed: reply,
          icon: const Icon(Icons.replay),
          label: Text(error.isEmpty ? '重新发送' : error),
        );
      return const SizedBox.shrink();
    },
  );
  Widget chatCompanion() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Row(
      children: [
        pet(59),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            recording
                ? '我在听…'
                : speaking >= 0
                ? '正在朗读'
                : busy
                ? '正在思考…'
                : '摸摸我 · 长按互动',
            style: style(13, muted),
          ),
        ),
        if (isAgent && !busy)
          IconButton(
            tooltip: '远程会话',
            onPressed: () => resources('远程会话', '/api/sessions'),
            icon: const Icon(Icons.cloud_outlined, color: lime),
          ),
      ],
    ),
  );
  Widget compose() {
    final ready = input.text.trim().isNotEmpty || photo.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        children: [
          if (photo.isNotEmpty)
            Row(
              children: [
                Image.memory(base64Decode(photo), height: 64),
                IconButton(
                  onPressed: () => setState(() => photo = ''),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          Container(
            decoration: glass(radius: 32, color: const Color(0xff1b2225)),
            padding: const EdgeInsets.all(7),
            child: Row(
              children: [
                IconButton(
                  onPressed: busy
                      ? null
                      : () {
                          if (online) {
                            call('photo');
                          } else {
                            settings();
                          }
                        },
                  icon: const Icon(Icons.add_rounded, size: 27),
                ),
                Expanded(
                  child: TextField(
                    controller: input,
                    maxLines: 4,
                    minLines: 1,
                    style: style(16),
                    decoration: InputDecoration.collapsed(
                      hintText: recording
                          ? '正在聆听…'
                          : isAgent
                          ? (busy ? '追加指令…' : '交给 Hermes…')
                          : '和小趴菜说说话…',
                      hintStyle: style(15, muted),
                    ),
                  ),
                ),
                if (!busy && !recording)
                  IconButton(
                    onPressed: mic,
                    icon: const Icon(
                      Icons.mic_none_rounded,
                      size: 21,
                      color: Colors.white70,
                    ),
                  ),
                round(
                  busy || recording
                      ? Icons.stop_rounded
                      : ready
                      ? Icons.arrow_upward_rounded
                      : Icons.graphic_eq_rounded,
                  busy
                      ? interrupt
                      : recording
                      ? stopMic
                      : ready
                      ? () => send()
                      : enterVoice,
                  bright: true,
                  label: busy || recording
                      ? '停止'
                      : ready
                      ? '发送'
                      : '语音对话',
                ),
              ],
            ),
          ),
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  nav(Icons.chat_bubble_outline_rounded, '聊天', () {
                    if (items.isNotEmpty) bottom();
                  }, true),
                  if (isAgent)
                    nav(Icons.hub_outlined, '工作台', hub)
                  else
                    nav(Icons.auto_awesome_outlined, '灵感', library),
                  nav(Icons.tune_rounded, '设置', settings),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget nav(
    IconData icon,
    String title,
    VoidCallback fn, [
    bool active = false,
  ]) => TextButton.icon(
    style: TextButton.styleFrom(
      foregroundColor: active ? lime : muted,
      backgroundColor: active ? lime.withValues(alpha: .09) : null,
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    onPressed: fn,
    icon: Icon(icon, size: 19),
    label: Text(title),
  );
  Widget drawer() {
    final list = history.where(
      (c) => c['items'].any(
        (m) =>
            m['content'].toString().toLowerCase().contains(query.toLowerCase()),
      ),
    );
    return Drawer(
      backgroundColor: ink,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              gap,
              Text('我的对话', style: style(24, Colors.white, FontWeight.w600)),
              gap,
              TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(
                  hintText: '搜索聊天内容',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              gap,
              Expanded(
                child: ListView(
                  children: [
                    if (list.isEmpty) Text('还没有匹配的对话', style: style(14, muted)),
                    for (final pin in [true, false])
                      for (final c in list.where(
                        (c) => (c['pin'] == true) == pin,
                      ))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            pin
                                ? Icons.push_pin_rounded
                                : Icons.chat_bubble_outline,
                            size: 18,
                            color: pin ? lime : muted,
                          ),
                          title: Text(
                            c['items'][0]['content'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            open(c);
                          },
                          trailing: PopupMenuButton<String>(
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'pin',
                                child: Text(pin ? '取消置顶' : '置顶'),
                              ),
                              const PopupMenuItem(
                                value: 'del',
                                child: Text('删除'),
                              ),
                            ],
                            onSelected: (v) async {
                              if (v == 'pin') {
                                c['pin'] = !pin;
                              } else if (c['run'] != null ||
                                  c == current && busy) {
                                notice('请先结束任务，避免丢失任务编号');
                              } else if (await confirm('删除这段对话？')) {
                                history.remove(c);
                                if (current == c) open();
                              }
                              persist();
                              refresh();
                            },
                          ),
                        ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  open();
                },
                icon: const Icon(Icons.add),
                label: const Text('新对话'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> confirm(String title) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('确认删除'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> sheet(String title, WidgetBuilder builder) {
    stopMic();
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ink,
      showDragHandle: true,
      builder: (c) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(c).bottom + 34,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: style(24, Colors.white, FontWeight.w600)),
                IconButton(
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            gap,
            builder(c),
          ],
        ),
      ),
    );
  }

  void library() {
    if (busy) return;
    sheet(
      '灵感口袋',
      (c) => Column(
        children: [
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            tileColor: panel,
            leading: const Icon(Icons.nightlight_round, color: lime),
            title: const Text('小趴菜晚报'),
            subtitle: Text(online ? '整理本次对话最近 15 条消息' : '本地摘录最近话题'),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () {
              Navigator.pop(c);
              if (items.isEmpty) {
                notice('先聊几句再来生成晚报吧');
                return;
              }
              send(recap);
            },
          ),
          gap,
          for (int i = 0; i < ideas.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  for (int n = i; n < i + 2; n++) ...[
                    if (n != i) const SizedBox(width: 12),
                    Expanded(
                      child: Mood(ideas[n].$1, ideas[n].$2, n, () {
                        Navigator.pop(c);
                        send(ideas[n].$3);
                      }),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget voiceView() {
    final ready = input.text.trim().isNotEmpty;
    final caption = recording
        ? '正在聆听'
        : busy
        ? '正在思考'
        : speaking >= 0
        ? '正在朗读'
        : ready
        ? '确认发送'
        : '轻点麦克风开始';
    final body = ready
        ? input.text
        : busy
        ? partial
        : items.isEmpty
        ? '我在这里，慢慢说。'
        : items.last['content'].toString();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        child: Column(
          children: [
            Text('小趴菜 · 语音对话', style: style(18, Colors.white, FontWeight.w600)),
            const Spacer(flex: 3),
            if (recording || busy || speaking >= 0) const VoicePulse(),
            Text(caption, style: style(14, lime)),
            gap,
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  body,
                  textAlign: TextAlign.center,
                  style: style(18),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                round(Icons.refresh_rounded, () {
                  cancel();
                  input.clear();
                }, size: 52),
                round(
                  busy || speaking >= 0
                      ? Icons.stop_rounded
                      : ready
                      ? Icons.arrow_upward
                      : recording
                      ? Icons.stop
                      : Icons.mic_rounded,
                  busy
                      ? interrupt
                      : speaking >= 0
                      ? cancel
                      : ready
                      ? () => send()
                      : mic,
                  bright: true,
                  size: 78,
                ),
                Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xffe95359),
                  ),
                  child: IconButton(
                    onPressed: () {
                      cancel();
                      voice = false;
                      refresh();
                    },
                    icon: const Icon(Icons.call_end_rounded),
                    iconSize: 26,
                    padding: const EdgeInsets.all(14),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      key: scaffold,
      drawer: voice ? null : drawer(),
      body: LayoutBuilder(
        builder: (context, b) {
          final hero = items.isEmpty || voice;
          final height = voice
              ? b.maxHeight * .69
              : b.maxHeight < 740
              ? math.max(
                  260.0,
                  b.maxHeight - MediaQuery.paddingOf(context).bottom - 277,
                )
              : math.max(300.0, b.maxHeight + top - 371);
          return Stack(
            children: [
              if (hero)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: height,
                  child: motion
                      ? const Aurora()
                      : Image.asset(art, fit: BoxFit.cover),
                ),
              if (voice)
                voiceView()
              else
                SafeArea(
                  child: Column(
                    children: [
                      bar(),
                      if (items.isNotEmpty &&
                          showPet &&
                          MediaQuery.viewInsetsOf(context).bottom == 0 &&
                          approval == null)
                        chatCompanion(),
                      if (isAgent && bound && (busy || run != null))
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: b.maxHeight * .39,
                          ),
                          child: SingleChildScrollView(child: taskBar()),
                        ),
                      Expanded(
                        child: items.isNotEmpty
                            ? conversation()
                            : MediaQuery.viewInsetsOf(context).bottom > 0
                            ? const SizedBox()
                            : home(),
                      ),
                      compose(),
                    ],
                  ),
                ),
              if (hero && MediaQuery.viewInsetsOf(context).bottom == 0)
                Positioned(
                  top: top + 43,
                  left: 0,
                  right: 0,
                  height: math.max(90.0, height - top - 115),
                  child: Center(
                    child: pet(
                      math.min(
                        b.maxWidth * .63,
                        math.max(90.0, height - top - 116),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
