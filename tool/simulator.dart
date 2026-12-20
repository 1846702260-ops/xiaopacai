// Dedicated entry point for disposable GitHub Actions simulators only.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pocket/legacy.dart' as app;

Future<void> main() async {
  if (!Platform.isIOS || !const bool.fromEnvironment('CI_SIMULATOR')) {
    throw StateError('Simulator only');
  }
  final result = File(
    '${Platform.environment['HOME']}/Documents/pacai-check.txt',
  );
  void stage(String value) {
    debugPrint('PACAI_CHECK $value');
    result.writeAsStringSync(value);
  }

  try {
    stage('boot');
    app.main();
    stage('binding');
    final binding = WidgetsBinding.instance;
    final view = binding.platformDispatcher.views.first;
    await binding.endOfFrame;
    stage('frame');
    await Future<void>.delayed(const Duration(seconds: 2));
    Element? editor;
    void visit(Element e) {
      if (e.widget.key == const ValueKey('chat-field')) editor = e;
      e.visitChildren(visit);
    }

    visit(binding.rootElement!);
    final box = editor!.findRenderObject() as RenderBox;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    stage('tap');
    binding.handlePointerEvent(PointerDownEvent(pointer: 1, position: center));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    binding.handlePointerEvent(PointerUpEvent(pointer: 1, position: center));
    for (int i = 0; i < 60 && view.viewInsets.bottom <= 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    await Future<void>.delayed(const Duration(seconds: 4));
    final field = editor!.widget as TextField;
    if (!field.focusNode!.hasFocus || view.viewInsets.bottom <= 0)
      throw StateError(
        'Keyboard did not stay visible: ${view.viewInsets.bottom}',
      );
    final output = 'keyboard=${view.viewInsets.bottom / view.devicePixelRatio}';
    stage(output);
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
    stage('PASS $output, iOS Keychain save/load/remove');
  } catch (e) {
    stage('FAIL $e');
  }
}
