import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';
import 'package:pocket/pet.dart';

void main() {
  testWidgets('Phone layout, offline chat, settings, streaming and voice', (
    t,
  ) async {
    final messages = <Map>[];
    const channel = MethodChannel('pocket');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      messages.add(call.arguments);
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
    t.view.padding = const FakeViewPadding(top: 50, bottom: 34);
    await t.pumpWidget(RepaintBoundary(key: key, child: const Pocket()));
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
    await t.tap(find.text('睡前电台'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 650));
    await snap('Chat');
    expect(find.textContaining('月亮下班'), findsOneWidget);
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 520));
    }

    await tap(find.byTooltip('收藏或引用'));
    await tap(find.text('收藏到资料'));
    await tap(find.byTooltip('资料'));
    await tap(find.text('收藏'));
    await snap('Archive');
    await tap(find.byTooltip('灵感'));
    await snap('Ideas');
    await tap(find.byTooltip('任务'));
    await tap(find.text('新建待办'));
    await t.enterText(find.byType(TextFormField).last, '整理旅行清单');
    await tap(find.text('保存'));
    await snap('Tasks');
    await tap(find.byType(Checkbox).first);
    await tap(find.byTooltip('更多'));
    await snap('More');
    await tap(find.text('模型与连接'));
    await snap('Models');
    await tap(find.text('OpenAI · GPT-5 mini'));
    expect(find.text('测试模型'), findsOneWidget);
    await tap(find.text('高'));
    await snap('Model');
    await tap(find.byIcon(Icons.close).last);
    await t.tap(find.text('设置'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('宠物待机动画'), findsOneWidget);
    await snap("Settings");
    await t.tap(find.byIcon(Icons.close).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await tap(find.byTooltip('聊天'));
    await native('config', {'model': 'test'});
    await t.tap(find.byTooltip('语音对话'));
    await t.pump();
    await t.tap(find.byIcon(Icons.mic_rounded));
    await t.pump();
    await native('dictation', '你好');
    await t.tap(find.byIcon(Icons.arrow_upward));
    await t.pump();
    expect(messages.last['action'], 'chat');
    await native('delta', '很高兴');
    await native('answer', '很高兴听见你的声音。');
    await snap('Voice');
    expect(messages.last['action'], 'speak');
    await t.tap(find.byIcon(Icons.call_end_rounded));
    await t.pump();
    await tap(find.byTooltip("更多操作"));
    await tap(find.text("新对话"));
    await t.pump();
    await native("config", {
      "model": "Hermes Agent",
      "mode": "hermes",
      "url": "https://example.com",
    });
    await snap("Agent");
    await tap(find.text("工作台"));
    await t.pump();
    await snap("Hub");
    expect(find.text("工具集"), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
