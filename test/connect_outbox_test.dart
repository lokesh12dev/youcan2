import 'package:flutter_test/flutter_test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:youcan/connect/connect_api.dart';
import 'package:youcan/connect/connect_session.dart';

void main() {
  test('a queued message survives session restart and retries with the same operation ID', () async {
    final storage = _TestStorage();
    final firstApi = _TestApi(storage);
    final first = ConnectSession(firstApi);
    addTearDown(first.dispose);
    await first.start();
    firstApi.connected = false;
    await first.queue('conversation', {'kind': 'text', 'body': 'Offline message'});
    final id = first.outgoing.single['clientId'];
    first.stop();

    final nextApi = _TestApi(storage)..connected = false;
    final next = ConnectSession(nextApi);
    addTearDown(next.dispose);
    await next.start();
    expect(next.outgoing.single['clientId'], id);
    await next.flush();
    expect(next.outgoing.single['clientId'], id);

    nextApi.connected = true;
    await next.flush();
    expect(nextApi.sent.single['clientId'], id);
    expect(nextApi.sent.single['body'], 'Offline message');
    expect(next.outgoing, isEmpty);
    expect(await storage.read('outbox'), '[]');
  });
}

class _TestStorage extends ConnectStorage {
  _TestStorage() : super('test');
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _TestApi extends ConnectApi {
  _TestApi(ConnectStorage storage) : super(() async => 'test', storage);
  final sent = <Json>[];
  bool connected = true;

  @override
  Future<dynamic> request(String method, String path, {Json? body, Map<String, String>? query}) async {
    if (!connected) throw const ConnectException('Offline', 503);
    if (path == '/me') return <String, dynamic>{'id': 'actor', 'name': 'Client', 'trainer': false};
    if (method == 'POST') sent.add(body!);
    return <Json>[];
  }

  @override
  Future<WebSocketChannel> socket() async => throw const ConnectException('Offline', 503);
}
