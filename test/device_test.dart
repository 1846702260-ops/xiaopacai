import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/main.dart';
import 'package:pocket/scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Only online advertised capabilities can be opened; no secrets cross the channel',
    (t) async {
      final events = <MethodCall>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(DeviceBridge.channel, (call) async {
        events.add(call);
        if (call.method == 'list')
          return [
            {
              'id': 'home',
              'online': true,
              'name': 'Mint XFCE',
              'capabilities': ['desktop', 'files'],
            },
            {
              'id': 'office',
              'online': false,
              'name': 'Office',
              'capabilities': ['desktop'],
            },
            {'name': 'Missing ID'},
          ];
        return null;
      });
      final devices = await DeviceBridge.list();
      expect(devices.length, 2);
      await expectLater(
        DeviceBridge.open(devices.last, 'desktop'),
        throwsStateError,
      );
      await expectLater(
        DeviceBridge.open(devices.first, 'terminal'),
        throwsStateError,
      );
      await DeviceBridge.open(devices.first, 'desktop');
      expect(events.length, 2);
      expect(events.last.arguments, {
        'version': 1,
        'id': 'home',
        'capability': 'desktop',
      });
    },
  );
  testWidgets('Light, dark and follow-system keep the draft and focus', (
    t,
  ) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      appearance.value = 0;
      daylight = false;
      t.binding.platformDispatcher.clearPlatformBrightnessTestValue();
    });
    await t.pumpWidget(const Pocket());
    final field = find.byKey(const ValueKey('chat-field'));
    await t.enterText(field, '保留草稿');
    for (final index in [1, 0, 2]) {
      t.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.light;
      appearance.value = index;
      await t.pumpAndSettle();
      expect(daylight, index != 0);
      expect(t.widget<TextField>(field).controller!.text, '保留草稿');
      expect(t.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
  });
}
