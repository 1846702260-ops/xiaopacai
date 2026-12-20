import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';
import 'package:pocket/dock.dart';
import 'package:pocket/pet.dart';

void main() {
  const channel = MethodChannel('pacai');
  final calls = <Map>[];
  List<String> changes() => [
    for (final c in calls)
      if (c['action'] == 'select') c['room'] as String,
  ];
  Future<void> mount(WidgetTester t, {Size size = const Size(393, 852)}) async {
    calls.clear();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'dispatch') throw StateError(call.method);
      final args = call.arguments as Map;
      calls.add(args);
      switch (args['action']) {
        case 'load':
          return {
            'room': 'chat',
            'prefs': {'petName': '小芽', 'skin': 1},
          };
        case 'model':
          return {'label': '测试模型'};
        default:
          return {};
      }
    });
    await t.pumpWidget(
      const Pacai(
        content: ColoredBox(key: ValueKey('content'), color: Colors.black),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> receive(
    WidgetTester t,
    String room, {
    bool hidden = false,
    bool side = false,
    bool motion = true,
    String command = '',
  }) async {
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      'pacai',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('state', {
          'room': room,
          'hidden': hidden,
          'side': side,
          'command': command,
          'prefs': {'motion': motion, 'petName': '小芽', 'skin': 1},
        }),
      ),
      (_) {},
    );
    await t.pump();
  }

  double offset(WidgetTester t) => t
      .widget<Transform>(find.byKey(const ValueKey('room-motion')))
      .transform
      .storage[12];
  testWidgets(
    'Scrub previews without loading rooms, release commits once and animates in both directions',
    (t) async {
      await mount(t);
      final original = t.element(find.byKey(const ValueKey('content')));
      final gesture = await t.startGesture(t.getCenter(find.byTooltip('聊天')));
      for (final tab in ['动态', '点子', '目标', '资源库', '目标']) {
        await gesture.moveTo(t.getCenter(find.byTooltip(tab)));
        await t.pump(const Duration(milliseconds: 80));
        expect(changes(), isEmpty);
        expect(t.widget<PacaiDock>(find.byType(PacaiDock)).section, 0);
      }
      await gesture.up();
      await t.pump();
      expect(changes(), ['goals']);
      await receive(t, 'goals');
      expect(offset(t), greaterThan(0));
      await t.pump(const Duration(milliseconds: 100));
      expect(offset(t), inExclusiveRange(0, 22));
      await t.pumpAndSettle();
      expect(offset(t), 0);
      await t.tap(find.byTooltip('动态'));
      await t.pump();
      expect(changes(), ['goals', 'feed']);
      await receive(t, 'feed');
      expect(offset(t), lessThan(0));
      await t.pumpAndSettle();
      expect(offset(t), 0);
      expect(t.element(find.byKey(const ValueKey('content'))), same(original));
    },
  );
  testWidgets('Cancel, reverse and interruption do not commit stale tabs', (
    t,
  ) async {
    await mount(t);
    final start = t.getCenter(find.byTooltip('聊天'));
    final end = t.getCenter(find.byTooltip('资源库'));
    for (int i = 0; i < 3; i++) {
      final g = await t.startGesture(start);
      await g.moveTo(end);
      await t.pump();
      if (i == 0) {
        await g.cancel();
      }
      if (i == 1) {
        await g.moveTo(start);
        await g.up();
      }
      if (i == 2) {
        await receive(t, 'goals', hidden: true);
        await g.up();
      }
      await t.pumpAndSettle();
      expect(changes(), isEmpty);
    }
    expect(find.byType(PacaiDock), findsNothing);
    await receive(t, 'goals', motion: false);
    await receive(t, 'library', motion: false);
    expect(offset(t), 0);
    expect(t.widget<PacaiDock>(find.byType(PacaiDock)).section, 4);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'Keyboard and side chat leave the native surface mounted, settings sends only native route',
    (t) async {
      await mount(t, size: const Size(320, 568));
      expect(find.byType(Sprout), findsOneWidget);
      final original = t.element(find.byKey(const ValueKey('content')));
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pump();
      expect(find.byType(PacaiDock), findsNothing);
      t.view.resetViewInsets();
      await receive(t, 'chat', side: true);
      expect(find.byType(Sprout), findsNothing);
      await receive(t, 'chat', command: 'settings');
      await t.pumpAndSettle();
      expect(find.text('设置'), findsOneWidget);
      await t.enterText(find.byType(TextField), '模型服务商');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('setting-providers')));
      await t.pumpAndSettle();
      expect(calls.last, {'action': 'open', 'route': 'providers'});
      expect(t.element(find.byKey(const ValueKey('content'))), same(original));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Appearance reuses one preference map; idle page settles', (
    t,
  ) async {
    await mount(t);
    await t.tap(find.text('小芽'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('setting-design')));
    await t.pumpAndSettle();
    await t.tap(find.text('深海'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('保存外观'));
    await t.pumpAndSettle();
    await t.tap(find.text('保存外观'));
    await t.pumpAndSettle();
    expect(calls.last['action'], 'save');
    expect(calls.last['backdrop'], 3);
    expect(calls.last['petName'], '小芽');
    expect(t.binding.transientCallbackCount, 0);
  });
}
