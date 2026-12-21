import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';

void main() {
  testWidgets(
    'Two image-only attachments preview before and after send, with stable providers and no prompt',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(393, 852);
      final calls = <Map>[];
      final bus = t.binding.defaultBinaryMessenger;
      bus.setMockMethodCallHandler(const MethodChannel('pocket'), (call) async {
        calls.add(call.arguments);
        return null;
      });
      Future<void> emit(String event, dynamic data) async {
        await bus.handlePlatformMessage(
          'pocket',
          const StandardMethodCodec().encodeMethodCall(MethodCall(event, data)),
          (_) {},
        );
        await t.pump();
      }

      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }

      await t.pumpWidget(const Pocket());
      await emit('config', {'model': 'demo'});
      const photo =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
      await emit('photo', photo);
      await emit('photo', photo);
      await tap(find.byKey(const ValueKey('draft-photo-1')));
      expect(find.text('2 / 2'), findsOneWidget);
      await tap(find.byTooltip('关闭预览'));
      await tap(find.byTooltip('发送'));
      final parts =
          calls
                  .lastWhere((v) => v['action'] == 'chat')['messages']
                  .last['content']
              as List;
      expect(parts.map((e) => e['type']), ['image_url', 'image_url']);
      await emit('answer', 'ok');
      final sent = find.byKey(const ValueKey('sent-photo-0'));
      ImageProvider provider() => t
          .widget<Image>(
            find.descendant(of: sent, matching: find.byType(Image)),
          )
          .image;
      final before = provider();
      await tap(sent);
      expect(find.text('1 / 2'), findsOneWidget);
      await tap(find.byTooltip('关闭预览'));
      await t.enterText(find.byKey(const ValueKey('chat-field')), 'hello');
      await t.pump();
      expect(identical(before, provider()), isTrue);
      await tap(find.byTooltip('发送'));
      await emit('answer', List.filled(110, '长对话里的回滚测试').join('\n'));
      await t.pump();
      final scroll = t
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await t.pump();
      expect(sent, findsNothing);
      scroll.jumpTo(0);
      await t.pump();
      expect(identical(before, provider()), isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Scrubbing across the dock changes pages without opening the drawer',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(393, 852);
      await t.pumpWidget(const Pocket());
      final center = t.getCenter(find.byTooltip('聊天'));
      expect(center.dx, closeTo(53.7, .1));
      expect(
        t.getCenter(find.byTooltip('动态')).dx,
        closeTo(center.dx + 71.4, .1),
      );
      expect(
        t.getCenter(find.byTooltip('资源库')).dx,
        closeTo(center.dx + 285.6, .1),
      );
      await t.drag(find.byTooltip('聊天'), const Offset(76, 0));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('chat-field')), findsNothing);
      expect(find.text('选项卡'), findsNothing);
      await t.drag(find.byTooltip('动态'), const Offset(218, 0));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('会话、收藏与笔记'), findsOneWidget);
      expect(find.text('选项卡'), findsNothing);
      await t.drag(find.byTooltip('资源库'), const Offset(-286, 0));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('chat-field')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
