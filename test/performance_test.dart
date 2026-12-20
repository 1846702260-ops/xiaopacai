import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/legacy.dart';
import 'package:pocket/pet.dart';

void main() {
  testWidgets(
    'Home settles, stops when hidden, and responds to iOS power events',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(393, 852);
      final messenger = t.binding.defaultBinaryMessenger;
      const channel = MethodChannel('pocket');
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      Future<void> native(String name, [Object? value]) async {
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(name, value)),
          (_) {},
        );
        await t.pump();
      }

      bool hasBlur() => t
          .widgetList<BackdropFilter>(find.byType(BackdropFilter))
          .any((filter) => filter.enabled);
      await t.pumpWidget(const Pocket());
      await t.pump(const Duration(milliseconds: 150));
      expect(hasBlur(), isTrue);
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await native('nativeOpened');
      await t.pump();
      expect(t.binding.transientCallbackCount, 0);
      await native('nativeClosed');
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await native('performance', {'lowPower': false, 'thermal': 1});
      await t.pump();
      expect(hasBlur(), isFalse);
      expect(t.binding.transientCallbackCount, 0);
      await native('performance', {'lowPower': true, 'thermal': 0});
      expect(hasBlur(), isFalse);
      await native('performance', {'lowPower': false, 'thermal': 0});
      expect(hasBlur(), isTrue);
      await t.pumpAndSettle(
        const Duration(milliseconds: 200),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      expect(t.binding.transientCallbackCount, 0);
      await t.tap(find.byType(Sprout));
      await t.pump();
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await t.pumpAndSettle();
      expect(t.binding.transientCallbackCount, 0);
    },
  );
}
