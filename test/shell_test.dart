import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/dock.dart';
import 'package:pocket/pet.dart';

void main() {
  test('Emotional cues use local rules', () {
    expect(classifyMood('恭喜你，挑战完成！'), PetMood.joyful);
    expect(classifyMood('辛苦了，今天先休息一下。'), PetMood.gentle);
    expect(classifyMood('12 月 20 日'), PetMood.neutral);
  });
  for (final width in [320.0, 393.0]) {
    testWidgets('Dock commits only after release at $width', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 740);
      final selected = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PacaiDock(0, true, false, selected.add)),
        ),
      );
      Offset center(String label) => t.getCenter(find.byTooltip(label));
      final drag = await t.startGesture(center('聊天'));
      await drag.moveTo(center('动态'));
      await drag.moveTo(center('资源库'));
      await t.pump();
      expect(selected, isEmpty);
      await drag.moveTo(center('点子'));
      await drag.up();
      await t.pumpAndSettle();
      expect(selected, [2]);
      final cancelled = await t.startGesture(center('聊天'));
      await cancelled.moveTo(center('动态'));
      await cancelled.moveTo(center('目标'));
      await cancelled.cancel();
      await t.pumpAndSettle();
      expect(selected, [2]);
    });
  }
}
