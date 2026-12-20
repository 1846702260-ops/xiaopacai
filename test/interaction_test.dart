import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/legacy.dart';

void main() {
  testWidgets(
    'iOS Chinese actions copy the exact selection without rebuilding the page',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(393, 852);
      String copied = '';
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData')
            copied = call.arguments['text'];
          if (call.method == 'Clipboard.hasStrings') return {'value': true};
          return null;
        },
      );
      await t.pumpWidget(const Pocket());
      final field = find.byKey(const ValueKey('chat-field'));
      await t.enterText(field, '周末安排\n路上注意安全\n带一杯茶\n一起出发');
      t.view.viewInsets = const FakeViewPadding(bottom: 310);
      await t.pump();
      await t.pump();
      for (final action in ['添加附件', '切换模型', '发送']) {
        final delta =
            t.getBottomLeft(field).dy -
            t.getBottomLeft(find.byTooltip(action)).dy;
        expect(delta.abs(), lessThanOrEqualTo(6), reason: action);
      }
      final state = t.state<EditableTextState>(find.byType(EditableText).first);
      final original = t.widget(find.byType(Scaffold).first);
      state.userUpdateTextEditingValue(
        state.textEditingValue.copyWith(
          selection: const TextSelection(baseOffset: 5, extentOffset: 11),
        ),
        SelectionChangedCause.longPress,
      );
      await t.pump();
      expect(
        identical(original, t.widget(find.byType(Scaffold).first)),
        isTrue,
      );
      state.showToolbar();
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(find.text('Copy'), findsNothing);
      expect(find.text('剪切'), findsOneWidget);
      expect(find.text('复制'), findsOneWidget);
      await t.tap(find.text('复制'));
      await t.pump();
      expect(copied, '路上注意安全');
      expect(state.widget.focusNode.hasFocus, isTrue);
      await t.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
