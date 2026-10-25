// Which User-Agent a request actually goes out with.
//
// A plugin may name its own for its site — some sites challenge the app's
// Chrome UA over Dart's TLS stack but serve a plainly non-browser one, so
// overwriting the plugin's choice made them unreachable. The global UA
// stays the default, and a UA pinned for a Cloudflare-solved host still
// beats everything, because the clearance cookie is bound to it.

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/cloudflare_interceptor.dart';
import 'package:novel/core/network/cloudflare/cloudflare_store.dart';
import 'package:novel/core/network/user_agent.dart';

class _Capture implements HttpClientAdapter {
  String? sent;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sent = options.headers['User-Agent'] as String?;
    return ResponseBody.fromString('ok', 200);
  }
}

void main() {
  late _Capture adapter;
  late Dio dio;

  setUp(() {
    CloudflareStore.instance.resetForTest();
    UserAgentStore.instance.set('GlobalUA/1.0');
    adapter = _Capture();
    // The production order: global UA first, then the Cloudflare pin.
    dio = Dio()
      ..interceptors.add(UserAgentInterceptor())
      ..interceptors.add(CloudflareInterceptor())
      ..httpClientAdapter = adapter;
  });
  tearDown(() {
    CloudflareStore.instance.resetForTest();
    UserAgentStore.instance.set(null);
  });

  test('a request that names no UA gets the global one', () async {
    await dio.get<String>('https://site.test/');
    expect(adapter.sent, 'GlobalUA/1.0');
  });

  test("a plugin's own UA is sent as is", () async {
    await dio.get<String>(
      'https://site.test/',
      options: Options(headers: {'user-agent': 'PluginUA/2.0'}),
    );
    expect(adapter.sent, 'PluginUA/2.0');
  });

  test('a blank plugin UA does not blank the header', () async {
    await dio.get<String>(
      'https://site.test/',
      options: Options(headers: {'User-Agent': '  '}),
    );
    expect(adapter.sent, 'GlobalUA/1.0');
  });

  test(
    'a Cloudflare-solved host keeps its pinned UA over a plugin UA',
    () async {
      await CloudflareStore.instance.save('solved.test', 'SolvedUA/9.9');
      await dio.get<String>(
        'https://solved.test/',
        options: Options(headers: {'User-Agent': 'PluginUA/2.0'}),
      );
      expect(
        adapter.sent,
        'SolvedUA/9.9',
        reason: 'cf_clearance is bound to it',
      );
    },
  );
}
