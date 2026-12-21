import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';

void main() {
  testWidgets('Only confirmed structured goals create tasks and dates', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    const channel = MethodChannel('pocket');
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'parseReply') {
        return {
          'text': '计划已经整理好',
          'proposals': [
            {
              'kind': 'goal',
              'title': '跑步',
              'steps': ['热身', '慢跑'],
              'due': '2030-02-11',
            },
          ],
        };
      }
      return null;
    });
    Future<void> emit(String method, dynamic args) async {
      await messenger.handlePlatformMessage(
        'pocket',
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );
      await t.pump();
    }

    Future<void> tap(String title) async {
      await t.tap(find.byTooltip(title));
      await t.pumpAndSettle();
    }

    await t.pumpWidget(const Pocket());
    await emit('config', {'mode': 'chat', 'model': 'test'});
    await t.enterText(find.byKey(const ValueKey('chat-field')), '制定跑步计划');
    await t.pump();
    await t.tap(find.byTooltip('发送'));
    await t.pump();
    await emit('answer', '```nanomuse-goal\n{}\n```');
    await t.pumpAndSettle();
    expect(find.text('加入目标'), findsOneWidget);
    await tap('目标');
    expect(find.text('跑步 · 热身'), findsNothing);
    await tap('聊天');
    await t.tap(find.text('加入目标'));
    await t.pumpAndSettle();
    await tap('目标');
    expect(find.text('跑步 · 热身'), findsOneWidget);
    expect(find.text('跑步 · 慢跑'), findsOneWidget);
    expect(find.text('截止 2030-02-11'), findsNWidgets(2));
    await t.pumpWidget(const SizedBox());
  });
}
