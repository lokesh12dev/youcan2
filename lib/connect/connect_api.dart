import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:clerk_auth/clerk_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

const connectBackend = String.fromEnvironment('YOUCAN_CONNECT_URL');
const clerkPublishableKey = String.fromEnvironment('CLERK_PUBLISHABLE_KEY');
const connectTerms = String.fromEnvironment('YOUCAN_CONNECT_TERMS_URL');
const connectPrivacy = String.fromEnvironment('YOUCAN_CONNECT_PRIVACY_URL');

typedef Json = Map<String, dynamic>;

const _secure = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
);

class ConnectStorage {
  ConnectStorage(this.prefix);
  final String prefix;
  final _memory = <String, String>{};

  Future<String?> read(String key) async => kIsWeb ? _memory[key] : _secure.read(key: '$prefix.$key');

  Future<void> write(String key, String value) async {
    if (kIsWeb) {
      _memory[key] = value;
    } else {
      await _secure.write(key: '$prefix.$key', value: value);
    }
  }

  Future<void> delete(String key) async {
    if (kIsWeb) {
      _memory.remove(key);
    } else {
      await _secure.delete(key: '$prefix.$key');
    }
  }

  Future<void> clear() async {
    if (kIsWeb) {
      _memory.clear();
      return;
    }
    final keys = (await _secure.readAll()).keys;
    for (final key in keys.where((key) => key.startsWith('$prefix.'))) {
      await _secure.delete(key: key);
    }
  }

  /// Whether any value for this scope is stored (used to decide whether an
  /// offline continuation after a failed restore is legitimate).
  Future<bool> hasKeys() async {
    if (kIsWeb) return _memory.isNotEmpty;
    final keys = (await _secure.readAll()).keys;
    return keys.any((key) => key.startsWith('$prefix.'));
  }
}

class SecureClerkPersistor implements Persistor {
  SecureClerkPersistor()
    : storage = ConnectStorage('youcan.clerk.${Uri.encodeComponent(clerkPublishableKey)}');
  final ConnectStorage storage;

  @override
  Future<void> initialize() async {}

  @override
  void terminate() {}

  @override
  Future<T?> read<T>(String key) async {
    final value = await storage.read(key);
    return value == null ? null : jsonDecode(value) as T?;
  }

  @override
  Future<void> write<T>(String key, T value) => storage.write(key, jsonEncode(value));

  @override
  Future<void> delete(String key) => storage.delete(key);
}

class ConnectException implements Exception {
  const ConnectException(this.message, [this.status]);
  final String message;
  final int? status;

  bool get retryable => status == null || status == 401 || status == 409 || status == 429 || status! >= 500;

  @override
  String toString() => message;
}

String connectError(Object error) => error is ConnectException
    ? error.message
    : 'Couldn’t reach YouCan Connect. Check your connection and try again.';

String operationId() {
  final generator = Random.secure();
  final bytes = List.generate(16, (_) => generator.nextInt(256));
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

class ConnectApi {
  ConnectApi(this.token, this.storage) : _base = Uri.parse(connectBackend);
  final Future<String> Function() token;
  final ConnectStorage storage;
  final Uri _base;
  final _client = http.Client();

  Uri uri(String path, [Map<String, String>? query]) =>
      _base.replace(path: '/v1$path', queryParameters: query);

  Future<Map<String, String>> authorization() async => {'Authorization': 'Bearer ${await token()}'};

  Future<dynamic> request(String method, String path, {Json? body, Map<String, String>? query}) async {
    final request = http.Request(method, uri(path, query))..headers.addAll(await authorization());
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 12));
    return _decode(response);
  }

  Future<Uint8List> image(String path) async {
    final response = await _client
        .get(uri(path), headers: await authorization())
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) _decode(response);
    return response.bodyBytes;
  }

  Future<void> uploadPhoto(Uint8List bytes) async {
    final response = await _client
        .put(
          uri('/me/photo'),
          headers: {...await authorization(), 'Content-Type': 'application/octet-stream'},
          body: bytes,
        )
        .timeout(const Duration(seconds: 30));
    _decode(response);
  }

  Future<Json> upload(
    String conversation,
    String id,
    String filename,
    int bytes,
    Stream<List<int>> stream,
    void Function(double) progress,
    Future<void> abort,
  ) async {
    final request =
        http.AbortableStreamedRequest(
            'PUT',
            uri('/conversations/$conversation/attachments/$id', {'filename': filename}),
            abortTrigger: abort,
          )
          ..contentLength = bytes
          ..headers.addAll(await authorization())
          ..headers['Content-Type'] = 'application/octet-stream';
    int sent = 0;
    final sending = _client.send(request).then(http.Response.fromStream);
    unawaited(sending.catchError((Object _) => http.Response('', 503)));
    final writing = request.sink
        .addStream(
          stream.map((chunk) {
            sent += chunk.length;
            progress((sent / bytes).clamp(0, 1));
            return chunk;
          }),
        )
        .whenComplete(request.sink.close);
    final response = await Future.wait<Object?>([
      writing,
      sending,
    ], eagerError: true).timeout(const Duration(minutes: 2));
    return _decode(response.last! as http.Response) as Json;
  }

  Future<WebSocketChannel> socket() async {
    final jwt = await token();
    final channel = WebSocketChannel.connect(
      uri('/realtime').replace(scheme: _base.scheme == 'https' ? 'wss' : 'ws'),
    );
    try {
      await channel.ready.timeout(const Duration(seconds: 8));
      channel.sink.add(jwt);
      return channel;
    } catch (_) {
      unawaited(channel.sink.close());
      rethrow;
    }
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode == 204) return null;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }
    String? message;
    try {
      final value = jsonDecode(utf8.decode(response.bodyBytes));
      if (value is Json && value['error'] is String) message = value['error'];
    } on FormatException {
      // A reverse proxy may return plain text; do not show the response body.
    }
    throw ConnectException(message ?? 'The request could not be completed.', response.statusCode);
  }

  void close() => _client.close();
}
