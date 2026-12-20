import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/legacy.dart';

void main() {
  testWidgets(
    'Shared dock, drawer, model, local history and drafts survive native round trips',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(393, 852);
      t.view.viewPadding = const FakeViewPadding(top: 50, bottom: 34);
      t.view.padding = const FakeViewPadding(top: 50, bottom: 34);
      const channel = MethodChannel('pocket');
      final calls = <MethodCall>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      Future<void> native(String name, dynamic value) async {
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(name, value)),
          (_) {},
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
      }

      Future<void> room(
        String name, {
        bool visible = true,
        String command = '',
      }) => native('room', {
        'room': name,
        'visible': visible,
        'command': command,
        'model': '智能服务商 · mini',
      });
      List<String> events() => calls
          .where((m) => m.method == 'shellEvent')
          .map((m) => m.arguments['event'] as String)
          .toList();
      Future<void> press(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }

      await t.pumpWidget(const Pocket());
      await t.pump();
      expect(events(), contains('ready'));
      await room('chat');
      await native(
        'history',
        jsonEncode({
          'petName': '圆仔',
          'skin': 1,
          'backdrop': 2,
          'haze': 0.55,
          'todos': [
            {'text': '接机: 14:30', 'done': false, 'date': '12-20'},
          ],
          'history': [
            {
              'title': '周三计划',
              'items': [
                {'role': 'user', 'content': 'private message contents'},
              ],
            },
          ],
        }),
      );
      final state = events().lastWhere((s) => s.startsWith('state:'));
      expect(state, contains('周三计划'));
      expect(state, isNot(contains('private message contents')));
      expect(state, contains('圆仔'));
      expect(find.byTooltip('动态'), findsNothing);
      final field = find.byKey(const ValueKey('chat-field'));
      await t.enterText(field, '保留草稿');
      await press(find.byTooltip('会话记录'));
      expect(events(), contains('drawer'));
      await room('feed', visible: false);
      expect(state, contains('"background":2'));
      expect(state, contains('"remaining":1'));
      await room('goals', visible: false, command: 'done:0:已删除的内容');
      expect(
        events().where((e) => e.startsWith('state:')).last,
        contains('"remaining":1'),
      );
      await room('goals', visible: false, command: 'done:0:接机: 14:30');
      expect(
        events().where((e) => e.startsWith('state:')).last,
        contains('"remaining":0'),
      );
      final saved = calls
          .where(
            (e) => e.method == 'action' && e.arguments['action'] == 'persist',
          )
          .last;
      expect(
        jsonDecode(saved.arguments['json'])['todos'].first['done'],
        isTrue,
      );
      await room('chat');
      expect(t.widget<TextField>(field).controller!.text, '保留草稿');
      await press(find.byTooltip('切换模型'));
      expect(find.text('智能服务商 · mini'), findsOneWidget);
      expect(events().last, 'cover');
      await press(find.byTooltip('选择智能对话模型'));
      expect(
        calls.any(
          (c) => c.method == 'openNative' && c.arguments == 'chatModel',
        ),
        isTrue,
      );
      await room('chat', visible: false);
      await room('chat');
      expect(events().last, 'reveal');
      for (final section in ['feed', 'ideas', 'goals', 'library']) {
        await room(section);
        expect(field, findsNothing);
        await room(section, visible: false);
      }
      await room('chat');
      expect(t.widget<TextField>(field).controller!.text, '保留草稿');
      await room('chat', command: 'history:0');
      await t.pumpAndSettle();
      expect(find.text('private message contents'), findsOneWidget);
      await room('chat', command: 'settings');
      expect(find.text('账户与高级设置'), findsOneWidget);
      await press(find.byIcon(Icons.close).first);
      await room('chat', command: 'spaces');
      expect(find.text('创建空间'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
    skip: !fullEdition,
  );
}
