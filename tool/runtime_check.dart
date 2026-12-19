import 'dart:io';
import '../lib/nanomuse.dart';

Future<void> main(List<String> args) async {
  final api = NanoMuse(args.single, Platform.environment['LOCAL_CHECK_TOKEN']!);
  void check(bool value, String name) {
    if (!value) throw StateError(name);
    stdout.writeln('OK $name');
  }

  final id = await api.create('联调');
  check((await api.threads()).any((e) => e['id'] == id), 'threads');
  await api.rename(id, '新标题');
  check(
    (await api.threads()).any((e) => e['id'] == id && e['title'] == '新标题'),
    'rename',
  );
  final memory = await api.request(
    'memory',
    body: {'content': '我喜欢雪山', 'category': 'general'},
  );
  check(
    (await api.request('memory') as List).any((e) => e['id'] == memory['id']),
    'memory',
  );
  await api.request('memory/${memory["id"]}', method: 'DELETE');
  final goal = await api.request('goals', body: {'title': '学习摄影'});
  await api.request(
    'goals/${goal["id"]}',
    method: 'PATCH',
    body: {'status': 'done'},
  );
  check(
    (await api.request('goals') as List).any(
      (e) => e['id'] == goal['id'] && e['status'] == 'done',
    ),
    'goals',
  );
  for (final key in ['files', 'skills', 'feed', 'reminders', 'ideas']) {
    final data = await api.request(key);
    check(data is List || data[key] is List, key);
  }
  await api.send(id, '你好', []);
  for (int i = 0; i < 40; i++) {
    final timeline = await api.timeline(id);
    if ((timeline['events'] as List).any(
      (e) => e['type'] == 'assistant' && e['text'] == '小趴菜联调通过',
    )) {
      check(true, 'chat');
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw StateError('No model reply');
}
