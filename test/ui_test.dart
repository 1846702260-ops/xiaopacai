import 'package:pocket/scene.dart' show appearance;
import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';
import 'package:pocket/pet.dart';

void main() {
  testWidgets('Phone layout, connection prompt, settings, streaming and voice', (
    t,
  ) async {
    final messages = <Map>[];
    const channel = MethodChannel('pocket');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'legacyChats') {
        return {
          'rows': call.arguments['id'] == null
              ? [
                  {'id': 'old-a', 'title': '旧版测试会话'},
                ]
              : [
                  {'role': 'user', 'content': '历史文字'},
                ],
        };
      }
      if (call.method == 'recents') {
        return [
          for (final (i, path) in [
            'assets/aurora.png',
            'build/Home.png',
            'assets/aurora.png',
          ].indexed)
            {
              'id': 'asset-$i',
              'duration': i == 1 ? 6.0 : 0.0,
              'thumb': File(path).readAsBytesSync(),
            },
        ];
      }
      if (call.method == 'openNative') {
        messages.add({'route': call.arguments});
        return null;
      }
      messages.add(call.arguments);
      if (call.method == 'saveProfile') return 'ok';
      return null;
    });
    Future<void> native(String key, dynamic value) async {
      await t.binding.defaultBinaryMessenger.handlePlatformMessage(
        'pocket',
        const StandardMethodCodec().encodeMethodCall(MethodCall(key, value)),
        (_) {},
      );
      await t.pump();
    }

    final file = File('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
    if (file.existsSync()) {
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
    final key = GlobalKey();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    t.view.viewPadding = const FakeViewPadding(top: 50, bottom: 34);
    t.view.padding = const FakeViewPadding(top: 50, bottom: 34);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Pocket(
          discovery: (url, secret) async {
            expect(url, 'https://api.openai.com/v1/models');
            expect(secret, 'example-token');
            return ['gpt-4.1-mini', 'gpt-5-mini'];
          },
        ),
      ),
    );
    Future<void> snap(String name) async {
      await t.pump(const Duration(milliseconds: 500));
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    await t.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/aurora.png'),
        key.currentContext!,
      );
    });
    await t.pump();
    await snap('Home');
    appearance.value = 1;
    await t.pumpAndSettle();
    await snap('Light');
    appearance.value = 0;
    await t.pumpAndSettle();

    Future<void> press(Finder finder) async {
      await t.tap(finder);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    final field = find.byKey(const ValueKey('chat-field'));
    if (fullEdition) {
      await press(find.byTooltip('更多操作'));
      await press(find.text('全部工具').first);
      await snap('Native');
      await t.enterText(find.byType(TextField).last, '终端');
      await t.pump();
      await press(find.byKey(const ValueKey('native-terminal')));
      expect(messages.last['route'], 'terminal');
      await native('nativeClosed', null);
      await t.pump(const Duration(milliseconds: 500));
    }
    final start = t.getCenter(field);
    await press(find.byTooltip('会话记录'));
    expect(t.getCenter(field).dx - start.dx, closeTo(393 * .81, 1));
    await snap('Drawer');
    await t.dragFrom(const Offset(360, 410), const Offset(-270, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.getCenter(field), start);
    await t.dragFrom(const Offset(3, 410), const Offset(260, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.getCenter(field).dx - start.dx, closeTo(393 * .81, 1));
    await press(find.text('动态').first);
    expect(find.byKey(const ValueKey('chat-field')), findsNothing);
    await press(find.byTooltip('聊天'));
    await press(find.byTooltip('添加附件'));
    expect(find.text('添加文件'), findsOneWidget);
    expect(find.text('添加视频'), findsOneWidget);
    expect(find.text('模型与连接'), findsNothing);
    await t.runAsync(() async {
      for (final thumb in t.widgetList<Image>(find.byType(Image))) {
        if (thumb.image is MemoryImage) {
          await precacheImage(thumb.image, key.currentContext!);
        }
      }
    });
    await snap('Attachments');
    await press(find.text('0:06'));
    expect(messages.last, {'action': 'recent', 'id': 'asset-1'});
    await press(find.byTooltip('添加附件'));
    await press(find.text('添加视频'));
    expect(messages.last['action'], 'video');
    for (final entry in {
      '拍照': 'camera',
      '查看全部': 'photo',
      '添加文件': 'file',
    }.entries) {
      await press(find.byTooltip('添加附件'));
      await press(find.text(entry.key).last);
      expect(messages.last['action'], entry.value);
    }
    await native('file', '笔记.md\n今天去看海');
    expect(find.textContaining('今天去看海'), findsOneWidget);
    await native(
      'photo',
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    await press(find.byTooltip('切换模型'));
    expect(find.textContaining('视觉'), findsOneWidget);
    await press(find.byIcon(Icons.close).last);
    const home = {
      'id': 'home',
      'mode': 'nano',
      'url': 'https://mint.invalid',
      'model': 'nanoMuse',
    };
    await native('config', {
      ...home,
      'profiles': [
        home,
        {
          'id': 'personal',
          'mode': 'chat',
          'model': 'phone-model',
          'url': 'https://provider.invalid/v1/chat/completions',
        },
      ],
    });
    await press(find.byTooltip('切换模型'));
    await press(find.text('小主机默认模型'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('请填写 nanoMuse 服务令牌'), findsOneWidget);
    expect(
      t.widget<ListTile>(find.widgetWithText(ListTile, 'phone-model')).onTap,
      isNull,
    );
    await press(find.byTooltip('刷新配置'));
    expect(find.text('请填写 nanoMuse 服务令牌'), findsOneWidget);
    await press(find.byIcon(Icons.close).last);
    expect(find.textContaining('今天去看海'), findsOneWidget);
    final profiles = [
      {'id': '1', 'model': 'mini', 'url': 'https://one.example/v1'},
      {'id': '2', 'model': 'large', 'url': 'https://two.example/v1'},
    ];
    await native('config', {...profiles.first, 'profiles': profiles});
    await press(find.byTooltip('切换模型'));
    await snap('QuickModels');
    await press(find.text('large'));
    expect(messages.last, {'action': 'activate', 'id': '2'});
    await native('saved', true);
    await native('config', {...profiles.last, 'profiles': profiles});
    expect(find.textContaining('今天去看海'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    await press(find.byIcon(Icons.close));
    await t.enterText(field, '');
    await native('config', {});
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(Sprout).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(messages.last["action"], "persist");
    await t.pump(const Duration(seconds: 3));
    t.view.viewInsets = const FakeViewPadding(bottom: 320);
    await t.pump();
    expect(t.takeException(), isNull);
    t.view.resetViewInsets();
    await t.pump();
    for (final size in [
      const Size(320, 568),
      const Size(375, 667),
      const Size(430, 932),
      const Size(393, 852),
    ]) {
      t.view.physicalSize = size;
      await t.pump();
      await snap("size${size.width}");
      await t.pump();
      expect(t.takeException(), isNull);
    }
    if (fullEdition) {
      await t.dragFrom(const Offset(160, 530), const Offset(0, -185));
      await t.pump(const Duration(milliseconds: 500));
    }
    await t.tap(find.text('睡前电台'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 650));
    expect(find.text('切换模型'), findsOneWidget);
    await press(find.byIcon(Icons.close).last);
    await native('config', {...profiles.first, 'profiles': profiles});
    await press(find.text('睡前电台'));
    await native('answer', '月亮下班，星星接班。');
    await snap('Chat');
    expect(find.textContaining('月亮下班'), findsOneWidget);
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 520));
    }

    await tap(find.byTooltip('收藏或引用'));
    await tap(find.text('收藏到资料'));
    await tap(find.byTooltip('动态'));
    await snap('Feed');
    await tap(find.byTooltip('资源库'));
    await tap(find.text('会话、收藏与笔记'));
    await tap(find.text('收藏'));
    await snap('Archive');
    await tap(find.byTooltip('资源库'));
    await tap(find.byTooltip('点子'));
    await snap('Ideas');
    await tap(find.byTooltip('资源库'));
    await tap(find.byTooltip('目标'));
    await tap(find.text('新建待办'));
    await t.enterText(find.byType(TextFormField).last, '整理旅行清单');
    await tap(find.text('保存'));
    await snap('Tasks');
    await tap(find.byType(Checkbox).first);
    await tap(find.byTooltip('资源库'));
    await snap('More');
    if (fullEdition) {
      await t.dragFrom(const Offset(165, 540), const Offset(0, -275));
      await t.pump(const Duration(milliseconds: 500));
    }
    await tap(find.text('模型与连接'));
    await snap('Models');
    await tap(find.text('OpenAI'));
    await t.enterText(find.byKey(const ValueKey('API Key')), 'example-token');
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    await tap(find.text('获取模型'));
    expect(find.text('gpt-4.1-mini'), findsOneWidget);
    expect(find.text('gpt-5-mini'), findsOneWidget);
    await snap('AvailableModels');
    await tap(find.text('gpt-5-mini'));
    expect(
      t
          .widget<ListTile>(find.byKey(const ValueKey('route-gpt-5-mini')))
          .selected,
      isTrue,
    );
    await t.ensureVisible(find.text('高'));
    await t.pump();
    expect(find.text('测试模型'), findsOneWidget);
    await tap(find.text('高'));
    await snap('Model');
    await t.ensureVisible(find.text('保存并使用'));
    await t.pump();
    await tap(find.text('保存并使用'));
    expect(
      messages.any((m) => m['model'] == 'gpt-5-mini' && m['effort'] == 'high'),
      isTrue,
    );
    await tap(find.byTooltip('资源库'));
    if (fullEdition) await tap(find.byTooltip('资源库'));
    await t.tap(find.text('设置'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('宠物待机动画'), findsOneWidget);
    await snap('Settings');
    await t.ensureVisible(find.text('紫暮'));
    await t.pumpAndSettle();
    await tap(find.text('紫暮'));
    expect(
      t
          .widget<ChoiceChip>(
            find.ancestor(
              of: find.text('紫暮'),
              matching: find.byType(ChoiceChip),
            ),
          )
          .selected,
      isTrue,
    );
    await t.ensureVisible(find.text('月兔'));
    await t.pump();
    await tap(find.text('月兔'));
    await snap('Pet');
    final archive = find.text('导入旧版文字对话');
    await t.ensureVisible(archive);
    await t.pumpAndSettle();
    await tap(archive);
    await tap(find.text('旧版测试会话'));
    expect(find.text('确认导入'), findsOneWidget);
    expect(find.text('确认删除'), findsNothing);
    await tap(find.text('取消'));
    expect(find.text('已导入'), findsNothing);
    await tap(find.text('旧版测试会话'));
    await tap(find.text('确认导入'));
    expect(find.text('已导入'), findsOneWidget);
    expect(
      t.widget<ListTile>(find.widgetWithText(ListTile, '旧版测试会话')).enabled,
      isFalse,
    );
    await tap(find.byIcon(Icons.close).last);
    await t.ensureVisible(find.byIcon(Icons.close).first);
    await t.pump();
    await t.tap(find.byIcon(Icons.close).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await tap(find.byTooltip('聊天'));
    await native('config', {'model': 'test'});
    await t.tap(find.byTooltip('语音模式'));
    await t.pump();
    await t.tap(find.byIcon(Icons.mic_rounded));
    await t.pump();
    await native('dictation', '你好');
    await t.tap(find.byIcon(Icons.arrow_upward));
    await t.pump();
    expect(messages.last['action'], 'chat');
    await native('delta', '很高兴');
    await native('delta', '听见');
    await t.pump(const Duration(milliseconds: 34));
    expect(find.text('很高兴听见'), findsOneWidget);
    await native('performance', {'thermal': 2, 'lowPower': false});
    await native('delta', '你的');
    await t.pump(const Duration(milliseconds: 81));
    expect(find.text('很高兴听见你的'), findsOneWidget);
    await native('delta', '声音。');
    await native('answer', '很高兴听见你的声音。');
    await t.pump(const Duration(milliseconds: 85));
    expect(find.text('很高兴听见你的声音。'), findsOneWidget);
    await native('performance', {'thermal': 0, 'lowPower': false});
    await snap('Voice');
    expect(messages.last['action'], 'speak');
    await t.tap(find.byIcon(Icons.call_end_rounded));
    await t.pump();
    await t.enterText(field, '给我一条有山有海的周末路线。');
    await t.pump();
    await tap(find.byTooltip('发送'));
    await native(
      'answer',
      [
        '周六 · 从山间出发',
        '早起乘第一班车到山脚。沿溪水上行，经过木桥后向左转，走进一片安静的杉树林。带一壶热茶，在山顶等阳光照进山谷。',
        '午后 · 去看海',
        '走下山坡，顺着白色的灯塔找到海滨小路。这里有一排面朝海湾的小店，可以坐在窗边，点一碗热汤面。',
        '日落 · 沿岸散步',
        '等潮水退去，去沙滩找一块喜欢的石头，拍下今天最后一束光。记得在天黑之前回到镇上。',
        '周日 · 慢慢回家',
        '早上逛一逛市集，买点当季水果。午后坐靠窗的位置，看看远处的山和沿途闪过的海。',
        '随身带好水、轻便雨衣和充电宝，出门前再确认一次天气、潮汐和返程班次。',
      ].join('\n\n'),
    );
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.timedDragFrom(
      const Offset(160, 300),
      const Offset(0, 280),
      const Duration(seconds: 2),
    );
    await t.pump();
    await snap('Scroll');
    expect(find.byTooltip('回到最新消息'), findsOneWidget);
    final arrow = find.byTooltip('回到最新消息');
    final gap =
        t.getTopLeft(field).dy -
        t.getBottomLeft(find.byKey(const ValueKey('latest-control'))).dy;
    expect(gap, inInclusiveRange(0, 9));
    final position = t.getTopLeft(find.textContaining('从山间出发')).dy;
    for (final tab in ['动态', '点子', '目标', '资源库']) {
      await tap(find.byTooltip(tab));
      expect(field, findsNothing);
      await t.tap(find.byTooltip('聊天'));
      await t.pump();
      expect(field, findsOneWidget);
      expect(
        t.getTopLeft(find.textContaining('从山间出发')).dy,
        closeTo(position, 1),
      );
      await t.pump(const Duration(milliseconds: 350));
    }
    await tap(arrow);
    expect(arrow, findsNothing);
    await t.enterText(field, '周末旅行清单\n带上雨伞和登山鞋。\n查好沿途天气，\n提前订好返程的车票。');
    await t.pump();
    await t.pump();
    await t.pump();
    await snap('Editor');
    if (fullEdition) {
      final saved = t.widget<TextField>(field).controller!.text;
      await tap(find.byTooltip('更多操作'));
      await tap(find.text('带入草稿文字'));
      expect(messages.last['route'], 'draft:$saved');
      await native('nativeClosed', null);
      await t.pump(const Duration(milliseconds: 300));
      expect(t.widget<TextField>(field).controller!.text, saved);
    }
    await t.enterText(field, '');
    await t.pump();
    await tap(find.byTooltip("更多操作"));
    await snap('Actions');
    await tap(find.text("新对话"));
    await t.pump();
    await native("config", {
      "model": "ApiClient Agent",
      "mode": "hermes",
      "url": "https://example.com",
    });
    await snap("Agent");
    expect(find.text("工作台"), findsNothing);
    await native("config", {
      "model": "nanoMuse",
      "mode": "nano",
      "id": "test",
      "url": "https://muse.example.com",
    });
    await tap(find.text('工作台'));
    await snap('NanoMuse');
    expect(find.text('长期记忆'), findsOneWidget);
    await tap(find.byIcon(Icons.close).last);
    for (final path in ['build/Home.png', 'build/Drawer.png']) {
      await native('photo', base64Encode(File(path).readAsBytesSync()));
    }
    await t.runAsync(() async {
      for (final img in t.widgetList<Image>(find.byType(Image))) {
        if (img.image is MemoryImage)
          await precacheImage(img.image, key.currentContext!);
      }
    });
    await snap('DraftPhotos');
    await t.pumpWidget(const SizedBox());
  });
}
