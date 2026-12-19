import 'dart:io';
import '../lib/hermes.dart';

void check(bool ok, String message) {
  if (!ok) throw StateError(message);
}

Future<void> main(List<String> args) async {
  final api = Hermes(
    'http://127.0.0.1:${int.parse(args.single)}',
    Platform.environment['FIXTURE_KEY']!,
  );
  try {
    check(
      gatewayRoot('https://example.com/p/test/v1/') ==
          'https://example.com/p/test',
      'profile',
    );
    await api.probe();
    for (final path in ['/api/sessions', '/v1/skills', '/v1/toolsets']) {
      print('$path: ${(await api.list(path)).length}');
    }
    String? sid;
    for (int n = 0; n < 2; n++) {
      final body = {'input': '测试$n', if (sid != null) 'session_id': sid};
      final rid = DateTime.now().microsecondsSinceEpoch.toString();
      final post = await api.request('/v1/runs', body: body, requestId: rid);
      final id = post['run_id'];
      final info = await api.request(api.path(id));
      sid ??= info['session_id'];
      check(info['session_id'] == sid, 'session changed');
      final seen = <String>{};
      await for (final event in api.events(id)) {
        seen.add(event['event']);
        if (event['event'] == 'run.completed') break;
      }
      check(
        seen.containsAll([
          'tool.started',
          'tool.completed',
          'message.delta',
          'run.completed',
        ]),
        'events $seen',
      );
      final done = await api.request(api.path(id));
      check(
        done['status'] == 'completed' && done['output'] == '你好 测试$n',
        'unexpected terminal state',
      );
    }
    final id = (await api.request(
      '/v1/runs',
      body: {'input': 'fixture-approval'},
    ))['run_id'];
    var denied = false;
    await for (final event in api.events(id)) {
      if (event['event'] == 'approval.request') {
        await api.control(id, 'approval', {
          'choice': 'deny',
          if (event['request_id'] != null) 'request_id': event['request_id'],
        });
      }
      if (event['event'] == 'run.completed') {
        denied = event['output'] == 'deny';
        break;
      }
    }
    check(denied, 'approval response');
    final run = (await api.request(
      '/v1/runs',
      body: {'input': 'fixture-controls'},
    ))['run_id'];
    await Future<void>.delayed(const Duration(milliseconds: 100));
    check(
      (await api.control(run, 'steer', {'input': 'more'}))['accepted'] == true,
      'steer',
    );
    check((await api.control(run, 'stop', {}))['status'] == 'stopping', 'stop');
    await Future<void>.delayed(const Duration(seconds: 1));
    print(
      'PASS: discovery, session continuity, tool progress, deltas, denial, steer and stop',
    );
  } finally {
    api.close();
  }
}
