import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';

void main() {
  testWidgets(
    'Composer keeps software keyboard and Chinese input across inset changes',
    (t) async {
      t.view.physicalSize = const Size(375, 667);
      t.view.devicePixelRatio = 1;
      await t.pumpWidget(const Pocket());
      final field = find.byType(TextField).first;
      await t.tap(field);
      await t.pump();
      expect(t.testTextInput.isVisible, isTrue);
      final node = t
          .widget<EditableText>(find.byType(EditableText).first)
          .focusNode;
      for (final height in [80, 210, 300, 310, 0, 290]) {
        t.view.viewInsets = FakeViewPadding(bottom: height.toDouble());
        await t.pump();
        await t.pump(const Duration(milliseconds: 60));
        expect(node.hasFocus, isTrue);
        expect(t.testTextInput.isVisible, isTrue);
        expect(t.getBottomLeft(field).dy, lessThanOrEqualTo(667 - height));
      }
      t.testTextInput.enterText('你好呀');
      await t.pump();
      expect(find.text('你好呀'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
