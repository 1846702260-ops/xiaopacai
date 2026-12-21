import 'dart:convert';
import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'scene.dart';
import 'dock.dart';
import 'pet.dart';
import 'network.dart';
import 'nanomuse.dart';
part 'preferences.dart';
part 'models.dart';
part 'devices.dart';
part 'pages.dart';
part 'chrome.dart';
part 'photos.dart';
part 'muse.dart';
part 'native.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const Pocket());
}

class Pocket extends StatelessWidget {
  final Future<List<String>> Function(String, String) discovery;
  const Pocket({super.key, this.discovery = discoverModels});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
    valueListenable: accent,
    builder: (context, color, _) => ValueListenableBuilder<int>(
      valueListenable: appearance,
      builder: (context, mode, _) {
        daylight =
            mode == 1 ||
            (mode == 2 &&
                MediaQuery.platformBrightnessOf(context) == Brightness.light);
        final scheme = daylight ? Brightness.light : Brightness.dark;
        return MaterialApp(
          builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: daylight
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
            child: child!,
          ),
          navigatorObservers: [shellObserver],
          debugShowCheckedModeBanner: false,
          title: '小趴菜',
          locale: const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'CN',
          ),
          supportedLocales: const [
            Locale.fromSubtags(
              languageCode: 'zh',
              scriptCode: 'Hans',
              countryCode: 'CN',
            ),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(
            brightness: scheme,
            scaffoldBackgroundColor: ink,
            colorScheme: ColorScheme.fromSeed(
              seedColor: lime,
              brightness: scheme,
              primary: lime,
              surface: panel,
            ),
            useMaterial3: true,
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: foregroundInk.withValues(alpha: .055),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          home: Studio(discovery: discovery),
        );
      },
    ),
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
  final Future<List<String>> Function(String, String) discovery;
  const Studio({super.key, this.discovery = discoverModels});
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const platform = MethodChannel('pocket');
  final composerFocus = FocusNode();
  final roomScroll = ScrollController();
  final input = TextEditingController(), scroll = ScrollController();
  late final menu = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 285),
  );
  bool integrated = false;
  String agentModel = '', sentState = '';
  bool? sentCover, sentBusy;
  void openMenu() {
    if (integrated) {
      FocusManager.instance.primaryFocus?.unfocus();
      shellEvent('drawer');
      return;
    }
    manageSpaces();
  }

  void manageSpaces() {
    FocusManager.instance.primaryFocus?.unfocus();
    query = '';
    menu.animateTo(1, curve: Curves.easeOutCubic);
    refresh();
  }

  void closeMenu() {
    FocusManager.instance.primaryFocus?.unfocus();
    menu.animateBack(0, curve: Curves.easeOutCubic);
  }

  Widget pushMenu(Widget page) {
    final width = math.min(358.0, MediaQuery.sizeOf(context).width * .81);
    void settle(DragEndDetails end) {
      final speed = end.velocity.pixelsPerSecond.dx;
      if (speed.abs() > 320 ? speed > 0 : menu.value > .48) {
        menu.animateTo(1, curve: Curves.easeOutCubic);
      } else {
        closeMenu();
      }
    }

    // Rebuild the drawer on data changes, never for each drag sample.
    if (integrated && menu.isDismissed) {
      return GestureDetector(
        onHorizontalDragEnd: voice
            ? null
            : (event) {
                if ((event.primaryVelocity ?? 0) > 330) openMenu();
              },
        child: page,
      );
    }
    Widget? drawerLayer;
    return AnimatedBuilder(
      animation: menu,
      child: page,
      builder: (_, child) {
        final t = menu.value;
        return PopScope(
          canPop: t == 0,
          onPopInvokedWithResult: (popped, _) {
            if (!popped && t > 0) closeMenu();
          },
          child: GestureDetector(
            onHorizontalDragStart: voice
                ? null
                : (_) {
                    menu.stop();
                    if (menu.value == 0) query = '';
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
            onHorizontalDragUpdate: voice
                ? null
                : (d) => menu.value += d.delta.dx / width,
            onHorizontalDragEnd: voice ? null : settle,
            onHorizontalDragCancel: voice
                ? null
                : () {
                    if (!menu.isAnimating && menu.value > 0 && menu.value < 1)
                      closeMenu();
                  },
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (t > 0)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: (t - 1) * width,
                    width: width,
                    child: drawerLayer ??= RepaintBoundary(child: drawer()),
                  ),
                Transform.translate(
                  key: const ValueKey('pushed-page'),
                  offset: Offset(t * width, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30 * t),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ExcludeSemantics(
                          excluding: t > 0,
                          child: IgnorePointer(ignoring: t > 0, child: child),
                        ),
                        if (t > 0)
                          GestureDetector(
                            onTap: closeMenu,
                            child: ColoredBox(
                              color: Colors.black.withValues(alpha: .35 * t),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<dynamic> history = [], spaces = [];
  Data? museApproval;

  Data current = {'items': []}, config = {};
  List get items => current['items'];
  void timeline(List entries) => sheet(
    '执行记录',
    (_) => Column(
      children: [
        for (final item in entries)
          ListTile(
            leading: Icon(Icons.bolt, color: lime),
            title: SelectableText(item),
          ),
      ],
    ),
  );
  final photoCache = <String, MemoryImage>{};
  final photos = <String>[];
  String partial = '', persona = '', query = '', prefix = '', error = '';
  bool busy = false,
      recording = false,
      voice = false,
      auto = false,
      stream = true,
      saving = false;
  int section = 0, shelf = 0;
  Timer? draftTimer, streamTimer;
  bool foreground = true, conserve = false;

  // Preserve every token, coalesce only expensive layout and auto-scroll.
  void showDelta() {
    if (streamTimer != null || !foreground || nativeActive) return;
    streamTimer = Timer(Duration(milliseconds: conserve ? 80 : 33), () {
      streamTimer = null;
      if (!mounted || !busy || !foreground || nativeActive) return;
      refresh();
      if (!upwards) bottom();
    });
  }

  bool upwards = false, nativeActive = false;
  String search = '', replyQuote = '';
  List notes = [], clips = [], todos = [];
  int page = 0, token = 0, speaking = -1;
  bool motion = true,
      haptics = true,
      showPet = true,
      progress = true,
      controlling = false;
  int plays = 0, skin = 0, backdrop = 0;
  double petSize = 66, haze = 1;
  Map identities = {};
  String wallpaper = '', portrait = '', memory = '';
  PetMood mood = PetMood.neutral;
  int bubbleTone = 0;
  double transitionScale = 1;
  Color get bubbleColor {
    if (bubbleTone == 0) return lime;
    final c = Color(bubbleTone);
    return daylight ? HSLColor.fromColor(c).withLightness(.27).toColor() : c;
  }

  int direction = 0;
  int daily = -1;
  bool archived = false;
  List themes = [];
  double edgeSigma = 5, bubbleRadius = 22;
  bool guided = false;
  Map<String, dynamic> themeSnapshot() => {
    'appearance': appearance.value,
    'opacity': glassOpacity,
    'color': accent.value.toARGB32(),
    'bg': backdrop,
    'font': font,
    'haze': haze,
    'edgeSigma': edgeSigma,
    'radius': bubbleRadius,
    'tone': bubbleTone,
    'speed': transitionScale,
    'motion': motion,
    'wallpaper': wallpaper,
  };
  void applyTheme(Map t) {
    appearance.value = t['appearance'] ?? 0;
    glassOpacity = (t['opacity'] ?? 1).toDouble();
    accent.value = Color(t['color']);
    backdrop = t['bg'];
    font = t['font'];
    haze = t['haze'];
    edgeSigma = t['edgeSigma'];
    bubbleRadius = t['radius'];
    bubbleTone = t['tone'] ?? 0;
    transitionScale = (t['speed'] ?? 1).toDouble();
    motion = t['motion'];
    wallpaper = t['wallpaper'];
  }

  void mainChat() {
    if (isMuse) {
      openMuse('main', '主聊天');
      return;
    }
    final root = history
        .where(
          (c) =>
              c['main'] == true &&
              c['museProfile'] == (isMuse ? config['id'] : null),
        )
        .firstOrNull;
    if (root == current) {
      jump(0);
      return;
    }
    open(root ?? <String, dynamic>{'items': [], 'main': true});
  }

  void changeSkin(int next) {
    identities['$skin'] = {
      'name': petName,
      'persona': persona,
      'portrait': portrait,
    };
    skin = next;
    final saved = identities['$skin'];
    petName = saved?['name'] ?? ['小趴菜', '月兔', '橘猫'][skin];
    persona = saved?['persona'] ?? '';
    portrait = saved?['portrait'] ?? '';
  }

  String petName = '小趴菜';
  bool gallery = false, archiveOpen = false;
  int feed = 0;

  double font = 16, rate = 1;
  bool get online => config['model'] != null;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    platform.setMethodCallHandler(receive);
    shellObserver.change = syncCover;
    menu.addStatusListener((s) {
      syncCover();
      if (integrated && s == AnimationStatus.dismissed) refresh();
    });
    if (fullEdition) shellEvent('ready');
    call('load');
    call('restore');
    composerFocus.addListener(() {
      refresh();
      if (composerFocus.hasFocus && !upwards) bottom();
    });
    var previous = input.text;
    input.addListener(() {
      final text = input.text;
      if (previous == text) return;
      final update =
          voice ||
          previous.isEmpty != text.isEmpty ||
          previous.trim().isEmpty != text.trim().isEmpty;
      previous = text;
      if (update) refresh();
      if (recording) return;
      draftTimer?.cancel();
      if (input.text.isNotEmpty || current.containsKey('draft')) {
        current['draft'] = input.text;
        draftTimer = Timer(const Duration(milliseconds: 650), persist);
      }
    });
    scroll.addListener(() {
      if (!scroll.hasClients) return;
      final away = scroll.position.extentAfter > 130;
      if (upwards != away) {
        upwards = away;
        refresh();
      }
    });
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    token++;
    WidgetsBinding.instance.removeObserver(this);
    shellObserver.change = null;
    platform.setMethodCallHandler(null);
    draftTimer?.cancel();
    streamTimer?.cancel();
    menu.dispose();
    composerFocus.dispose();
    input.dispose();
    roomScroll.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (composerFocus.hasFocus && !upwards) bottom();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    refresh();
    if (foreground && busy && !upwards) bottom();
    if (state == AppLifecycleState.paused) {
      if (recording) stopMic();
      draftTimer?.cancel();
      persist();
    }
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
          backgroundColor: daylight ? Colors.white : const Color(0xff30393d),
          margin: const EdgeInsets.fromLTRB(18, 4, 18, 98),
          content: Text(
            msg,
            style: style(14),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> receive(MethodCall event) async {
    if (!mounted) return;
    final v = event.arguments;
    switch (event.method) {
      case 'performance':
        final reduced = v['lowPower'] == true || v['thermal'] >= 1;
        if (conserve == reduced) return;
        conserve = reduced;
      case 'room':
        if (!fullEdition) return;
        handleRoom(v);
      case 'nativeOpened':
        nativeActive = true;
      case 'nativeClosed':
        if (busy && !upwards) bottom();
        nativeActive = false;
      case 'config':
        config = Map<String, dynamic>.from(v);
        if (config['mode'] == 'hermes')
          config = {'profiles': config['profiles']};
      case 'history':
        final data = jsonDecode(v);
        history = data['history'] ?? [];
        daily = data['daily'] ?? -1;
        themes = data['themes'] ?? [];
        edgeSigma = (data['edgeSigma'] ?? 5).toDouble();
        bubbleTone = data['tone'] ?? 0;
        transitionScale = (data['speed'] ?? 1).toDouble();
        bubbleRadius = (data['radius'] ?? 22).toDouble();
        guided = data['guided'] ?? data.isNotEmpty;
        if (!guided && !const bool.fromEnvironment('CI_SIMULATOR')) {
          guided = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
            sheet(
              '欢迎来到小趴菜',
              (c) => Column(
                children: [
                  pet(88),
                  gap,
                  Text('先选一个搭档，再连接你的模型。', style: style(17)),
                  gap,
                  Text(
                    '聊天记录保存在本机。发送消息时，内容和附件将交给你选择的服务商。',
                    style: style(14, muted),
                  ),
                  gap,
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(c);
                      settings();
                    },
                    child: const Text('设置搭档与模型'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('先逛逛'),
                  ),
                ],
              ),
            ).whenComplete(() {
              if (mounted) persist();
            });
          });
        }
        spaces = data['spaces'] ?? [];
        if (input.text.isEmpty && data['newDraft'] is String)
          input.text = data['newDraft'];
        clips = data['clips'] ?? [];
        notes = data['notes'] ?? [];
        todos = data['todos'] ?? [];
        persona = data['persona'] ?? '';
        auto = data['auto'] ?? false;
        motion = data['motion'] ?? true;
        haptics = data['haptics'] ?? true;
        showPet = data['showPet'] ?? true;
        progress = data['progress'] ?? true;
        rate = (data['rate'] ?? 1).toDouble();
        font = (data['font'] ?? 16).toDouble();
        identities = data['identities'] ?? {};
        portrait = data['portrait'] ?? '';
        wallpaper = data['wallpaper'] ?? '';
        memory = data['memory'] ?? '';
        skin = data['skin'] ?? 0;
        backdrop = data['backdrop'] ?? 0;
        petSize = (data['petSize'] ?? 66).toDouble();
        haze = (data['haze'] ?? 1).toDouble();
        petName = data['petName'] ?? '小趴菜';
        appearance.value = data['appearance'] ?? 0;
        glassOpacity = (data['opacity'] ?? 1).toDouble();
        accent.value = Color(data['accent'] ?? 0xffd8fc88);
        plays = data['plays'] ?? 0;
        stream = data['stream'] ?? true;
        syncPocket();
      case 'saved':
        saving = false;
        if (v == true) {
          newModelChat();
          call('load');
          notice('模型配置已更新');
        } else {
          notice('钥匙串写入失败');
        }
      case 'file':
        clipItem(notes, v);
        if (section == 0) {
          composeDraft(v);
        } else {
          notice('已保存到资源库');
        }
      case 'photo':
        attach(v);
      case 'notice':
        notice(v);
      case 'delta':
        if (busy && !isMuse) {
          partial += v;
          showDelta();
          return;
        }
      case 'answer':
        if (busy && !isMuse) {
          final stamp = token;
          Map? parsed;
          if (v is String && v.contains('```nanomuse-')) {
            try {
              parsed = await platform.invokeMapMethod('parseReply', v);
            } on PlatformException {
              parsed = null;
            } on MissingPluginException {
              parsed = null;
            }
          }
          if (!mounted || !busy || stamp != token) return;
          finish(parsed?['text'] ?? v, proposals: parsed?['proposals']);
        }
      case 'error':
        busy = false;
        partial = '';
        mood = PetMood.confused;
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
    syncPocket();
    call('persist', {
      'json': jsonEncode({
        'history': history,
        'daily': daily,
        'themes': themes,
        'edgeSigma': edgeSigma,
        'radius': bubbleRadius,
        'tone': bubbleTone,
        'speed': transitionScale,
        'guided': guided,
        'spaces': spaces,
        if (items.isEmpty && !recording) 'newDraft': input.text,
        'clips': clips,
        'todos': todos,
        'notes': notes,
        'motion': motion,
        'haptics': haptics,
        'showPet': showPet,
        'progress': progress,
        'font': font,
        'rate': rate,
        'plays': plays,
        'skin': skin,
        'identities': identities,
        'portrait': portrait,
        'wallpaper': wallpaper,
        'memory': memory,
        'petSize': petSize,
        'petName': petName,
        'backdrop': backdrop,
        'haze': haze,
        'appearance': appearance.value,
        'opacity': glassOpacity,
        'accent': accent.value.toARGB32(),
        'persona': persona,
        'auto': auto,
        'stream': stream,
      }),
    });
  }

  bool bottomPending = false;
  void bottom([int retries = 3]) {
    if (bottomPending || section != 0) return;
    bottomPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bottomPending = false;
      if (!mounted || section != 0 || !scroll.hasClients) return;
      final p = scroll.position;
      if ((p.maxScrollExtent - p.pixels).abs() > .5) {
        p.jumpTo(p.maxScrollExtent);
        if (items.length > 8 && retries > 0) bottom(retries - 1);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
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
    if (isMuse) {
      stopMuse();
      return;
    }
    cancel();
  }

  void cancel() {
    museApproval = null;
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
    if ((isMuse && busy && current['museEvent'] == null)) {
      notice('正在取得任务编号，请稍候');
      return;
    }
    cancel();
    if (integrated && section != 0) shellEvent('local:chat');
    section = 0;
    replyQuote = '';
    upwards = false;
    mood = PetMood.neutral;
    current = chat ?? {'items': []};
    voice = false;
    input.text = current['draft'] ?? '';
    photos.clear();
    query = '';
    refresh();
    bottom();
  }

  void finish(String text, {Data? metadata, List? proposals}) {
    mood = classifyMood(text);
    busy = false;
    partial = '';
    items.add({
      'role': 'assistant',
      'content': text,
      if (proposals != null && proposals.isNotEmpty) 'proposals': proposals,
      if (metadata != null) 'meta': metadata,
      'digest': items.last['content'] == recap,
    });
    persist();
    refresh();
    if (!upwards) bottom();
    if ((auto || voice) && !recording) speak(items.length - 1);
  }

  void send([String? prompt]) {
    if (busy || saving) return;
    if (current['museEvent'] != null && museBound) {
      notice('正在接收上一条回复，草稿已保留');
      reply();
      return;
    }
    if (!museBound) {
      notice('请切回原 nanoMuse 连接或新建对话');
      return;
    }
    if (current['gateway'] != null) {
      notice('旧网关对话仅供查看，请新建旁聊');
      return;
    }
    if (current['request'] != null) {
      notice('上次提交未确认，请先重试或新建对话');
      return;
    }
    if (prompt != null && (input.text.trim().isNotEmpty || photos.isNotEmpty)) {
      notice('请先发送输入框中的内容');
      return;
    }
    stopMic();
    var text = prompt ?? input.text.trim();
    if (text.isEmpty && photos.isEmpty) return;
    if (!online) {
      chooseModel();
      return;
    }
    if (replyQuote.isNotEmpty) {
      text = '引用「$replyQuote」\n$text';
      replyQuote = '';
    }
    history.remove(current);
    history.insert(0, current);
    items.add({
      'role': 'user',
      'content': text,
      if (photos.isNotEmpty) 'images': List.of(photos),
    });
    photos.clear();
    input.clear();
    current.remove('draft');
    draftTimer?.cancel();
    persist();
    reply();
  }

  Future<void> reply() async {
    if (!museBound) {
      notice("请切回原 nanoMuse 连接");
      return;
    }
    if (busy) return;
    if (!online) {
      chooseModel();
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
    if (isMuse) {
      await museTurn(id);
      return;
    }
    final messages = <Data>[
      {
        'role': 'system',
        'content':
            '你是$petName。$persona' +
            (memory.trim().isEmpty ? '' : '\n用户授权共享的记忆：$memory'),
      },
    ];
    for (final m in items.skip(math.max(0, items.length - 16))) {
      messages.add({
        'role': m['role'],
        'content': pictures(m).isEmpty ? m['content'] : visionParts(m),
      });
    }
    call('chat', {
      'stream': stream,
      'session': current['localId'] ??= DateTime.now().microsecondsSinceEpoch
          .toString(),
      'messages': messages,
      'options': optionsFor(config),
    });
  }

  void enterVoice() {
    if (!online) {
      models();
      return;
    }
    if (busy || photos.isNotEmpty) return;
    FocusScope.of(context).unfocus();
    stopMic();
    voice = true;
    refresh();
  }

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
                Icon(Icons.auto_awesome_rounded, color: lime, size: 18),
                const SizedBox(width: 9),
                Text(
                  digest ? '${petName}晚报' : petName,
                  style: style(14, lime, FontWeight.w600),
                ),
              ],
            ),
          GestureDetector(
            onLongPress: () => messageMenu(m),
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: BoxConstraints(
                maxWidth:
                    MediaQuery.sizeOf(context).width * (mine ? 0.78 : 0.91),
              ),
              decoration: mine && text.isEmpty
                  ? null
                  : mine
                  ? glass(color: bubbleColor, radius: bubbleRadius)
                  : digest
                  ? glass()
                  : null,
              padding: (mine && text.isNotEmpty) || digest
                  ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
                  : EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (pictures(m).isNotEmpty) photoGrid(pictures(m)),
                  if (mine && text.isNotEmpty)
                    Text(
                      text == recap ? '生成本次对话的晚报' : text,
                      style: style(font, ink).copyWith(height: 1.6),
                    )
                  else if (!mine)
                    prose(text),
                  for (final proposal in m['proposals'] ?? [])
                    proposalCard(proposal),
                ],
              ),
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
                    Icon(Icons.timeline, size: 16, color: lime),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '历史任务 · ${m['meta']['state']}${m['meta']['tokens'] == null ? '' : '   ·   ${m['meta']['tokens']} tokens'}',
                        style: style(12, muted),
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 15, color: muted),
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
                  icon: Icon(Icons.copy_rounded, size: 17, color: muted),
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
                IconButton(
                  tooltip: '收藏或引用',
                  onPressed: () => messageMenu(m),
                  icon: Icon(Icons.more_horiz, color: muted, size: 21),
                ),
                if (n == items.length - 1 &&
                    !busy &&
                    current["gateway"] == null)
                  IconButton(
                    tooltip: '重新生成',
                    onPressed: () {
                      items.removeLast();
                      reply();
                    },
                    icon: Icon(Icons.refresh, size: 20, color: muted),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget conversation() => ListView.builder(
    key: PageStorageKey(current),
    controller: scroll,
    padding: EdgeInsets.fromLTRB(20, insetTop + 6, 20, chatEnd),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    itemCount: items.length + 1,
    itemBuilder: (context, i) {
      if (i < items.length) return bubble(i);
      if (busy)
        return Text(
          partial.isEmpty ? '✦  正在思考…' : partial,
          style: style(font, partial.isEmpty ? lime : foregroundInk),
        );
      if (items.last['role'] == 'user' &&
          museBound &&
          (!current.containsKey('gateway')))
        return TextButton.icon(
          onPressed: reply,
          icon: const Icon(Icons.replay),
          label: Text(
            error.isEmpty
                ? (current['museEvent'] != null ? '继续接收' : '重新发送')
                : error,
          ),
        );
      return const SizedBox.shrink();
    },
  );
  final editorKey = GlobalKey();
  double editorHeight = 57;
  bool measuring = false;
  void measureEditor() {
    if (measuring) return;
    measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      measuring = false;
      final h = editorKey.currentContext?.size?.height;
      if (!mounted || h == null || (editorHeight - h).abs() < .5) return;
      setState(() => editorHeight = h);
      if (!upwards) bottom();
    });
  }

  Widget compose() {
    measureEditor();
    final ready = input.text.trim().isNotEmpty || photos.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyQuote.isNotEmpty)
            frost(
              Row(
                children: [
                  const SizedBox(width: 14),
                  Icon(Icons.format_quote, color: lime),
                  Expanded(
                    child: Text(
                      replyQuote,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => replyQuote = ''),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          frost(
            Padding(
              padding: const EdgeInsets.fromLTRB(3, 0, 6, 3),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (photos.isNotEmpty) photoGrid(photos, draft: true),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: '添加附件',
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 44,
                        ),
                        onPressed: busy || recording ? null : attachments,
                        icon: const Icon(Icons.add_rounded, size: 27),
                      ),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('chat-field'),
                          focusNode: composerFocus,
                          contextMenuBuilder: _editMenu,
                          scrollPadding: const EdgeInsets.all(8),
                          cursorRadius: const Radius.circular(2),
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          onTap: () {
                            if (!upwards) bottom();
                          },
                          controller: input,
                          maxLines: MediaQuery.sizeOf(context).height < 700
                              ? 2
                              : 4,
                          minLines: 1,
                          textAlign:
                              input.text.isEmpty && !composerFocus.hasFocus
                              ? TextAlign.center
                              : TextAlign.start,
                          style: style(16),
                          decoration: InputDecoration(
                            filled: false,
                            contentPadding: EdgeInsets.only(
                              top: 9,
                              bottom: 9,
                              left:
                                  input.text.isEmpty &&
                                      !composerFocus.hasFocus &&
                                      !busy &&
                                      !recording
                                  ? 36
                                  : 0,
                            ),
                            border: InputBorder.none,
                            hintText: recording ? '正在聆听…' : '给$petName发消息',
                            hintMaxLines: 1,
                            hintStyle: style(15, muted),
                          ),
                        ),
                      ),
                      if (!busy && !recording)
                        IconButton(
                          tooltip: '切换模型',
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 44,
                          ),
                          onPressed: chooseModel,
                          icon: Icon(
                            Icons.layers_outlined,
                            color: online ? lime : muted,
                            size: 21,
                          ),
                        ),
                      if (!busy && !recording && !ready)
                        IconButton(
                          tooltip: '语音输入',
                          constraints: const BoxConstraints.tightFor(
                            width: 42,
                            height: 44,
                          ),
                          onPressed: mic,
                          icon: Icon(
                            Icons.mic_none_rounded,
                            size: 21,
                            color: muted,
                          ),
                        ),
                      if (busy || recording || ready)
                        round(
                          size: 40,
                          busy || recording
                              ? Icons.stop_rounded
                              : Icons.arrow_upward_rounded,
                          busy
                              ? interrupt
                              : recording
                              ? stopMic
                              : () => send(),
                          bright: true,
                          label: busy || recording ? '停止' : '发送',
                        ),
                    ],
                  ),
                ],
              ),
            ),
            radius: 24,
            editor: true,
          ),
        ],
      ),
    );
  }

  Widget drawer() {
    final list = history
        .where((c) => query.isNotEmpty || ((c['archived'] == true) == archived))
        .where(
          (c) =>
              (c['title'] ?? '').toString().toLowerCase().contains(
                query.toLowerCase(),
              ) ||
              c['items'].any(
                (m) => m['content'].toString().toLowerCase().contains(
                  query.toLowerCase(),
                ),
              ),
        );
    void go(VoidCallback action) {
      closeMenu();
      action();
    }

    Widget entry(
      IconData icon,
      String label,
      VoidCallback action, {
      bool selected = false,
    }) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 9),
      minTileHeight: 43,
      selected: selected,
      selectedColor: foregroundInk,
      selectedTileColor: Colors.white10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      leading: Icon(icon, size: 22),
      title: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style(17),
      ),
      onTap: () => go(action),
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(9, 9, 0, 6),
      child: Text(text, style: style(13, muted)),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (backdrop != 1)
          Opacity(
            opacity: .23 * haze,
            child: Image.asset(art, fit: BoxFit.cover),
          ),
        ClipRect(
          child: BackdropFilter(
            enabled: !conserve,
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Material(
              color: daylight
                  ? const Color(0xd9edf3f6)
                  : const Color(0x99040709),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 12, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextButton(
                        onPressed: () => go(chooseModel),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                petName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style(
                                  24,
                                  foregroundInk,
                                  FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: foregroundInk,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            if (query.isEmpty) ...[
                              label('选项卡'),
                              for (int i = 0; i < sections.length; i++)
                                entry(
                                  symbols[i],
                                  i == 0 ? '主聊天' : sections[i],
                                  () => i == 0 ? mainChat() : jump(i),
                                  selected: i == section,
                                ),
                              const Divider(height: 24),
                              if (fullEdition) ...[
                                entry(Icons.apps_rounded, '全部工具', nativeHub),
                                entry(
                                  Icons.forum_outlined,
                                  '智能对话',
                                  () => launchNative('chat'),
                                ),
                              ],
                              label('空间'),
                              entry(Icons.devices_outlined, '我的设备', devices),
                              entry(Icons.hub_outlined, '连接器', models),
                              entry(
                                Icons.auto_awesome_outlined,
                                fullEdition ? 'nanoMuse 远程服务' : 'nanoMuse',
                                museHub,
                              ),
                              for (final space in spaces)
                                entry(
                                  Icons.folder_outlined,
                                  space,
                                  () => spaceSheet(space),
                                ),
                              entry(
                                Icons.add_box_outlined,
                                '创建空间',
                                () => editText('创建空间', '', (v) {
                                  if (!spaces.contains(v)) spaces.add(v);
                                }),
                              ),
                              const Divider(height: 24),
                              ListTile(
                                leading: const Icon(Icons.inventory_2_outlined),
                                title: Text(archived ? "返回会话" : "已归档"),
                                onTap: () {
                                  archived = !archived;
                                  refresh();
                                },
                              ),
                              label(archived ? '已归档' : '会话'),
                            ],
                            if (list.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(9),
                                child: Text(
                                  query.isEmpty ? '你发起的旁聊会显示在这里' : '没有匹配的对话',
                                  style: style(14, muted),
                                ),
                              ),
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
                                    c['main'] == true
                                        ? '主聊天'
                                        : c['title'] ??
                                              summaryText(c['items'][0]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () {
                                    closeMenu();
                                    open(c);
                                  },
                                  trailing: PopupMenuButton<String>(
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: 'pin',
                                        child: Text(pin ? '取消置顶' : '置顶'),
                                      ),
                                      if (c['main'] != true) ...[
                                        const PopupMenuItem(
                                          value: 'rename',
                                          child: Text('重命名'),
                                        ),
                                        PopupMenuItem(
                                          value: 'archive',
                                          child: Text(
                                            c['archived'] == true
                                                ? '移出归档'
                                                : '归档',
                                          ),
                                        ),
                                      ],
                                      const PopupMenuItem(
                                        value: 'del',
                                        child: Text('删除'),
                                      ),
                                    ],
                                    onSelected: (v) async {
                                      if (v == 'rename') {
                                        editText(
                                          '重命名',
                                          c['title'] ??
                                              summaryText(c['items'][0]),
                                          (t) {
                                            c['title'] = t;
                                            persist();
                                            refresh();
                                          },
                                        );
                                        return;
                                      }
                                      if (v == 'archive') {
                                        c['archived'] = c['archived'] != true;
                                      } else if (v == 'pin') {
                                        c['pin'] = !pin;
                                      } else if (c['museEvent'] != null ||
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
                      Row(
                        children: [
                          frost(
                            IconButton(
                              tooltip: '设置',
                              onPressed: () => go(settings),
                              icon: const Icon(
                                Icons.settings_outlined,
                                size: 21,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: frost(
                              TextField(
                                onChanged: (v) => setState(() => query = v),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  hintText: '搜索',
                                  border: InputBorder.none,
                                  prefixIcon: Icon(Icons.search, size: 20),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          frost(
                            IconButton(
                              tooltip: '新对话',
                              onPressed: () => go(open),
                              icon: const Icon(Icons.edit_square, size: 21),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void spaceSheet(String name) {
    sheet(
      name,
      (c) => Column(
        children: [
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('在空间中新建对话'),
            onTap: () {
              Navigator.pop(c);
              open({'items': [], 'space': name});
            },
          ),
          for (final chat in history.where((e) => e['space'] == name))
            ListTile(
              title: Text(summaryText(chat['items'].first), maxLines: 2),
              onTap: () {
                Navigator.pop(c);
                open(chat);
              },
            ),
          if (items.isNotEmpty && current['space'] != name)
            ListTile(
              leading: const Icon(Icons.drive_file_move_outline),
              title: const Text('移入当前对话'),
              onTap: () {
                current['space'] = name;
                persist();
                Navigator.pop(c);
              },
            ),
          TextButton(
            onPressed: () async {
              if (await confirm('删除空间？对话仍会保留。') && c.mounted) {
                spaces.remove(name);
                for (final chat in [...history, current]) {
                  if (chat['space'] == name) chat.remove('space');
                }
                persist();
                refresh();
                Navigator.pop(c);
              }
            },
            child: const Text('删除空间'),
          ),
        ],
      ),
    );
  }

  Future<bool> confirm(String title, {String action = '确认删除'}) async =>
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
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> sheet(
    String title,
    WidgetBuilder builder, {
    WidgetBuilder? trailing,
  }) {
    stopMic();
    FocusScope.of(context).unfocus();
    if (title == '设置')
      return Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (c) => Scaffold(
            appBar: AppBar(
              title: Text(title),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(c),
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: builder(c),
              ),
            ),
          ),
        ),
      );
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
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style(22, foregroundInk, FontWeight.w600),
                  ),
                ),
                trailing?.call(c) ??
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
            leading: Icon(Icons.nightlight_round, color: lime),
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
            Text(
              '$petName · 语音对话',
              style: style(18, foregroundInk, FontWeight.w600),
            ),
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
    if (integrated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        syncCover();
        if (sentBusy != busy) syncPocket();
      });
    }
    final keys = MediaQuery.viewInsetsOf(context).bottom > 0;
    return TickerMode(
      enabled: foreground && !nativeActive,
      child: RenderBudget(
        reduced: conserve,
        child: Scaffold(
          body: pushMenu(
            LayoutBuilder(
              builder: (context, b) {
                final voiceHeight = b.maxHeight * .67;
                if (voice)
                  return Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: voiceHeight,
                        child: const Aurora(),
                      ),
                      voiceView(),
                      Positioned(
                        top: MediaQuery.paddingOf(context).top + 65,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: pet(
                            math.min(b.maxWidth * .61, b.maxHeight * .33),
                          ),
                        ),
                      ),
                    ],
                  );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: daylight
                          ? [
                              ink,
                              Colors.white,
                              const Color(0xfff2effb),
                              const Color(0xffe9f3fa),
                            ][backdrop]
                          : [
                              ink,
                              Colors.black,
                              const Color(0xff0d0c19),
                              const Color(0xff101722),
                            ][backdrop],
                    ),
                    if (wallpaper.isNotEmpty)
                      Positioned.fill(
                        child: Opacity(
                          opacity: daylight ? .19 : .42,
                          child: Image(
                            image: source(wallpaper),
                            fit: BoxFit.cover,
                          ),
                        ),
                      )
                    else if (backdrop != 1)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: math.max(
                          310,
                          MediaQuery.sizeOf(context).height * .65,
                        ),
                        child: Opacity(
                          opacity:
                              (daylight ? .18 : 1.0) *
                              haze *
                              (section == 0 && items.isEmpty
                                  ? .88
                                  : section == 0
                                  ? .12
                                  : .34),
                          child: backdrop > 1
                              ? DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      center: const Alignment(.5, -.46),
                                      radius: .9,
                                      colors: [
                                        backdrop == 2
                                            ? const Color(0xff8a5ac9)
                                            : const Color(0xff2287ad),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                )
                              : motion && section == 0 && items.isEmpty && !keys
                              ? const RepaintBoundary(child: Aurora())
                              : Image.asset(art, fit: BoxFit.cover),
                        ),
                      ),
                    if (daylight && wallpaper.isEmpty && backdrop == 0)
                      Positioned(
                        top:
                            math.max(
                              310.0,
                              MediaQuery.sizeOf(context).height * .65,
                            ) -
                            180,
                        left: 0,
                        right: 0,
                        height: 181,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [ink.withValues(alpha: 0), ink],
                                stops: const [0, .99],
                              ),
                            ),
                          ),
                        ),
                      ),
                    RepaintBoundary(
                      key: ValueKey(('content', section, archiveOpen)),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: direction == 0 || conserve ? 1.0 : 0.0,
                          end: 1.0,
                        ),
                        duration:
                            motion &&
                                !conserve &&
                                !MediaQuery.disableAnimationsOf(context)
                            ? Duration(
                                milliseconds: (235 * transitionScale).round(),
                              )
                            : Duration.zero,
                        curve: Curves.easeOutCubic,
                        builder: (_, v, child) => Transform.translate(
                          offset: Offset(
                            direction * 22 * transitionScale * (1 - v),
                            0,
                          ),
                          child: Opacity(opacity: .68 + .32 * v, child: child),
                        ),
                        child: switch (section) {
                          0 => items.isEmpty ? landing() : conversation(),
                          1 => activityPage(),
                          2 => inspiration(),
                          3 => tasks(),
                          _ => libraryPage(),
                        },
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      key: ValueKey(("head", section)),
                      height: insetTop - 6,
                      child: _EdgeGlass(top: true, frost: edgeSigma),
                    ),
                    Positioned(top: 0, left: 0, right: 0, child: toolbar()),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      key: ValueKey(("foot", section)),
                      height: footer + (section == 0 ? editorHeight + 6 : 12),
                      child: _EdgeGlass(frost: edgeSigma),
                    ),
                    Positioned(
                      key: const ValueKey('persistent-composer'),
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (section == 0 &&
                              items.isNotEmpty &&
                              upwards &&
                              b.maxHeight > chatEnd + 48)
                            Center(
                              key: const ValueKey('latest-control'),
                              child: frost(
                                IconButton(
                                  constraints: const BoxConstraints.tightFor(
                                    width: 36,
                                    height: 36,
                                  ),
                                  padding: EdgeInsets.zero,
                                  tooltip: '回到最新消息',
                                  onPressed: bottom,
                                  icon: const Icon(
                                    Icons.arrow_downward_rounded,
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                          if (section == 0 && museApproval != null)
                            frost(
                              TextButton.icon(
                                onPressed: reviewMuse,
                                icon: const Icon(Icons.shield_outlined),
                                label: const Text('查看待审批的操作'),
                              ),
                            ),
                          if (section == 0)
                            KeyedSubtree(
                              key: const ValueKey('editor'),
                              child:
                                  NotificationListener<
                                    SizeChangedLayoutNotification
                                  >(
                                    onNotification: (_) {
                                      measureEditor();
                                      return false;
                                    },
                                    child: SizeChangedLayoutNotifier(
                                      child: RepaintBoundary(
                                        key: editorKey,
                                        child: compose(),
                                      ),
                                    ),
                                  ),
                            ),
                          SizedBox(
                            height: footer,
                            child: ClipRect(
                              child: OverflowBox(
                                alignment: Alignment.topCenter,
                                minHeight: 56,
                                maxHeight: 56,
                                child: IgnorePointer(
                                  ignoring: keys,
                                  child: Opacity(
                                    opacity: (footer / 56).clamp(0, 1),
                                    child: integrated
                                        ? const SizedBox.shrink()
                                        : dock(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
