import 'dart:io';
import '../lib/nanomuse.dart';

Future<void> main(List<String> args) async {
  final api = NanoMuse(
    'http://127.0.0.1:${args.first}',
    Platform.environment['TEST_TOKEN']!,
  );
  if (!(await api.threads()).any((e) => e['id'] == 'main'))
    throw StateError('main');
  await api.timeline('main');
  final settings = await api.request(
    'settings',
    method: 'PUT',
    body: {
      'profile': {
        'quiet_hours': '22:00-08:00',
        'proactivity': 'low',
        'name': '小趴菜',
        'style': '温柔',
      },
      'show_thinking': true,
    },
  );
  final stored = await api.request('settings');
  if (settings['profile']['quiet_hours'] != '22:00-08:00' ||
      stored['profile']['proactivity'] != 'low' ||
      stored['profile']['style'] != '温柔' ||
      stored['agent']['show_thinking'] != true)
    throw StateError('settings');
  final id = await api.create('chat');
  final eid = await api.send(id, 'hi', []);
  for (int i = 0; i < 50; i++) {
    final events = (await api.timeline(id))['events'] as List;
    if (events.any((e) => e['id'] == eid) &&
        events.last['text'] == 'hello-pacai')
      break;
    if (i == 49) throw StateError('reply');
    await Future.delayed(const Duration(milliseconds: 200));
  }
  final imageEvent = await api.send(id, '', [
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  ]);
  final rows = (await api.timeline(id))['events'] as List;
  final picture = rows.firstWhere((e) => e['id'] == imageEvent);
  if (picture['files'].length != 1 || picture['text'] != '')
    throw StateError('image-only message');
  final goal = await api.request('goals', body: {'title': 'test'});
  await api.request(
    'goals/${goal["id"]}',
    method: 'PATCH',
    body: {'status': 'done'},
  );
  await api.request(
    'reminders',
    body: {'text': 'test', 'repeat': 'daily 08:00'},
  );
  await api.request(
    'memory',
    body: {'content': 'remember test', 'category': 'general'},
  );
  for (final p in [
    'feed',
    'goals',
    'memory',
    'files',
    'skills',
    'reminders',
    'ideas',
  ]) {
    final result = await api.request(p);
    print('$p ${result is List ? result.length : result.keys}');
  }
  print('nanoMuse chat OK');
  final client = FixtureModelClient(api);
  await client.serverModel();
  await client.testServerModel();
  final saved = await client.setServerModel(
    'https://model.invalid/custom/v1/chat/completions',
    'test-model',
    'test-credential',
  );
  final actual = await client.serverModel();
  if (actual['model'] != 'test-model' ||
      actual['base_url'] != 'https://model.invalid/custom/v1' ||
      actual['key_source'] != 'vault' ||
      saved.toString().contains('test-credential'))
    throw StateError('server model');
  print('nanoMuse default model + vault OK');
}

// Test transport forwards only to the temporary in-process fixture.
class FixtureModelClient extends NanoMuse {
  final NanoMuse fixture;
  FixtureModelClient(this.fixture) : super('https://mint.invalid', 'fixture');
  @override
  Future<dynamic> request(
    String path, {
    Map<String, dynamic>? body,
    List<int>? bytes,
    String? method,
  }) => fixture.request(path, body: body, bytes: bytes, method: method);
}
