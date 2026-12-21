import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/nanomuse.dart';
import 'package:pocket/network.dart';

class Capture extends NanoMuse {
  Capture([String url = 'https://home.invalid']) : super(url, 'token');
  final calls = <Packet>[];
  Packet result = {};
  @override
  Future<dynamic> request(
    String path, {
    Packet? body,
    List<int>? bytes,
    String? method,
  }) async {
    calls.add({'route': path, 'method': method, 'body': body});
    return result;
  }
}

void main() {
  const url = 'https://provider.invalid/team/v1/chat/completions';
  test(
    'Reject unsafe hosts, unsafe provider paths and absent keys before sending',
    () async {
      final local = Capture('http://home.invalid');
      await expectLater(
        local.setServerModel(url, 'm', 'key'),
        throwsFormatException,
      );
      expect(local.calls, isEmpty);
      final good = Capture();
      for (final endpoint in [
        'http://bad.invalid/chat/completions',
        'https://bad.invalid/models',
        '$url?token=foo',
        'https://user:pass@bad.invalid/chat/completions',
      ]) {
        await expectLater(
          good.setServerModel(endpoint, 'm', 'key'),
          throwsFormatException,
        );
      }
      await expectLater(
        good.setServerModel(url, 'm', ''),
        throwsFormatException,
      );
      expect(good.calls, isEmpty);
    },
  );
  test(
    'Only send provider fields, preserve provider subpath and check vault',
    () async {
      final client = Capture()..result = {'model': 'm', 'key_source': 'none'};
      await expectLater(
        client.setServerModel(url, 'm', 'key'),
        throwsFormatException,
      );
      expect(client.calls.single, {
        'route': 'connections/llm',
        'method': 'PUT',
        'body': {
          'provider': 'openai',
          'base_url': 'https://provider.invalid/team/v1',
          'api_key': 'key',
          'model': 'm',
          'proxy': '',
          'tool_mode': 'auto',
        },
      });
      client.result = {'model': 'm', 'key_source': 'vault'};
      expect((await client.setServerModel(url, 'm', 'key'))['model'], 'm');
    },
  );
  test(
    'Server test must report success and reply, never expose raw errors',
    () async {
      final client = Capture()
        ..result = {'ok': false, 'error': 'private detail'};
      await expectLater(
        client.testServerModel(),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'safe',
            isNot(contains('private detail')),
          ),
        ),
      );
      client.result = {'ok': true, 'reply': '', 'ms': 3};
      await expectLater(client.testServerModel(), throwsFormatException);
      client.result = {'ok': true, 'reply': 'OK', 'ms': 20};
      expect(await client.testServerModel(), 20);
    },
  );
}
