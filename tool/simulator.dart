// Dedicated entry point for disposable GitHub Actions simulators only.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pocket/main.dart' as app;

Future<void> main() async {
  if (!Platform.isIOS || !Platform.environment.containsKey('SIMULATOR_UDID')) {
    throw StateError('Simulator only');
  }
  app.main();
  final result = File('${Directory.systemTemp.path}/pacai-check.txt');
  try {
    final binding = WidgetsBinding.instance;
    final view = binding.platformDispatcher.views.first;
    await binding.waitUntilFirstFrameRasterized;
    await Future<void>.delayed(const Duration(seconds: 2));
    Element? editor;
    void visit(Element e) {
      if (e.widget.key == const ValueKey('chat-field')) editor = e;
      e.visitChildren(visit);
    }

    visit(binding.rootElement!);
    final box = editor!.findRenderObject() as RenderBox;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    binding.handlePointerEvent(PointerDownEvent(pointer: 1, position: center));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    binding.handlePointerEvent(PointerUpEvent(pointer: 1, position: center));
    await Future<void>.delayed(const Duration(seconds: 4));
    final field = editor!.widget as TextField;
    if (!field.focusNode!.hasFocus || view.viewInsets.bottom <= 0)
      throw StateError(
        'Keyboard did not stay visible: ${view.viewInsets.bottom}',
      );
    final output = 'keyboard=${view.viewInsets.bottom / view.devicePixelRatio}';
    const bridge = MethodChannel('pocket');
    final id = 'sim-${DateTime.now().millisecondsSinceEpoch}';
    final fields = {
      'id': id,
      'mode': 'chat',
      'url': 'https://example.invalid/v1/chat/completions',
    };
    final status = await bridge.invokeMethod<String>('saveProfile', {
      ...fields,
      'model': 'simulated',
      'key': 'dummy-simulator-key',
      'name': 'Offline test',
      'effort': 'auto',
      'custom': true,
    });
    if (status != 'ok') throw StateError('Keychain save: $status');
    final key = await bridge.invokeMethod<String>('profileKey', fields);
    if (key != 'dummy-simulator-key')
      throw StateError('Keychain round trip failed');
    await bridge.invokeMethod<void>('action', {'action': 'load'});
    await Future<void>.delayed(const Duration(seconds: 1));
    await bridge.invokeMethod<void>('action', {'action': 'remove', 'id': id});
    await result.writeAsString('PASS $output, iOS Keychain save/load/remove');
  } catch (e) {
    await result.writeAsString('FAIL $e');
  }
}
