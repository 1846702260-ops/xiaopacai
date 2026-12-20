import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/legacy.dart';

void main() {
  test('Preserve provider subpaths and refuse unsafe destinations', () {
    for (final p in presets.where((p) => p.$2.isNotEmpty)) {
      expect(chatUrl(p.$2), p.$2);
      expect(
        listUrl(chatUrl(p.$2), false),
        p.$2.replaceFirst('/chat/completions', '/models'),
      );
    }
    expect(
      chatUrl('https://example.org/'),
      'https://example.org/v1/chat/completions',
    );
    expect(
      chatUrl('https://example.org/edge/v1/models'),
      'https://example.org/edge/v1/chat/completions',
    );
    for (final url in [
      'http://example.org',
      'https://key@example.org',
      'https://example.org/?key=secret',
      'https://example.org/#key',
    ]) {
      expect(() => chatUrl(url), throwsFormatException);
    }
  });
  test('Model names support both list formats and deduplicate', () {
    expect(
      modelIds({
        'data': [
          {'id': 'z'},
          {'id': 'a'},
          'a',
          {},
          null,
        ],
      }),
      ['a', 'z'],
    );
    expect(
      modelIds({
        'models': [
          {'name': 'models/gemini'},
        ],
      }),
      ['gemini'],
    );
    expect(() => modelIds({'data': []}), throwsFormatException);
  });
  testWidgets(
    'Ignore stale results, preserve failed form, retry and load a native profile',
    (t) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      final old = Completer<List<String>>();
      final saves = <Map>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pocket'),
        (call) async {
          if (call.method == 'saveProfile') {
            saves.add(call.arguments);
            return saves.length == 1 ? '模拟写入失败' : 'ok';
          }
          return null;
        },
      );
      await t.pumpWidget(
        Pocket(
          discovery: (url, secret) async =>
              secret == 'old' ? old.future : ['active-model'],
        ),
      );
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.pump();
        await t.tap(finder);
        await t.pump();
        await t.pump(const Duration(milliseconds: 550));
      }

      await tap(find.text('小趴菜').first);
      await tap(find.text('DeepSeek'));
      for (final key in ['old', 'new']) {
        await t.enterText(find.byKey(const ValueKey('API Key')), key);
        await t.pump(const Duration(seconds: 1));
        await t.pump();
      }
      old.complete(['stale-a', 'stale-b']);
      await t.pump();
      expect(find.byKey(const ValueKey('route-active-model')), findsOneWidget);
      expect(find.text('active-model'), findsNWidgets(2));
      await tap(find.text('保存并使用'));
      expect(find.text('模拟写入失败'), findsOneWidget);
      expect(find.text('active-model'), findsNWidgets(2));
      await tap(find.text('保存并使用'));
      expect(saves.length, 2);
      expect(saves.last['key'], 'new');
      final profile = {...saves.last, 'id': '1'}..remove('key');
      await t.binding.defaultBinaryMessenger.handlePlatformMessage(
        'pocket',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('config', {
            ...profile,
            'profiles': [profile],
          }),
        ),
        (_) {},
      );
      await t.pump();
      expect(find.textContaining('active-model'), findsWidgets);
      await tap(find.text('小趴菜').first);
      expect(find.text('DeepSeek · active-model'), findsWidgets);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final extra in [0, 12]) {
    testWidgets('DeepSeek: select and save from ${2 + extra} returned models', (
      t,
    ) async {
      t.view.physicalSize = const Size(375, 667);
      t.view.devicePixelRatio = 1;
      final saves = <Map>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pocket'),
        (call) async {
          if (call.method == 'saveProfile') {
            saves.add(call.arguments);
            return 'ok';
          }
          return null;
        },
      );
      await t.pumpWidget(
        Pocket(
          discovery: (url, secret) async {
            expect(url, 'https://api.deepseek.com/models');
            return [
              for (int i = 0; i < extra; i++) 'option-$i',
              'deepseek-chat',
              'deepseek-reasoner',
            ];
          },
        ),
      );
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.pump();
        await t.tap(finder);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }

      await tap(find.text('小趴菜').first);
      await tap(find.text('DeepSeek'));
      await t.enterText(find.byKey(const ValueKey('API Key')), 'test-key');
      await tap(find.text('获取模型'));
      expect(saves, isEmpty);
      if (extra > 0) {
        await tap(find.text('搜索全部 · 14'));
        await t.enterText(find.byType(TextField).last, 'REASON');
        await t.pump();
        expect(find.text('deepseek-chat'), findsNothing);
      } else {
        expect(find.text('deepseek-chat'), findsOneWidget);
      }
      await tap(find.text('deepseek-reasoner'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump();
      expect(find.text('选择模型'), findsNothing);
      expect(find.text('已选择 deepseek-reasoner'), findsOneWidget);
      await tap(find.text('保存并使用'));
      expect(saves.single['model'], 'deepseek-reasoner');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
