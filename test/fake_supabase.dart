// Um Supabase de mentira: o cliente de verdade, com as respostas dadas pelo teste.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class FakeSupabase {
  /// Pedidos recebidos: "GET rest/v1/levels", com os parâmetros e o corpo.
  final List<({String what, Map<String, String> query, Object? body})> calls = [];

  /// Resposta de cada endereço ("GET levels", "RPC metricas", "AUTH token"): um valor
  /// (vira JSON) ou um [http.Response] pronto.
  final Map<String, Object?> answers = {};
  bool offline = false;

  ({String what, Map<String, String> query, Object? body}) get last => calls.last;

  Future<http.Response> _handle(http.Request r) async {
    if (offline) throw http.ClientException('sem rede');
    final path = r.url.pathSegments;
    final what = path.first == 'auth'
        ? 'AUTH ${path.last}'
        : path.contains('rpc')
        ? 'RPC ${path.last}'
        : '${r.method} ${path.last}';
    calls.add((what: what, query: r.url.queryParameters, body: r.body.isEmpty ? null : jsonDecode(r.body)));
    final a = answers[what];
    if (a is http.Response) return http.Response.bytes(a.bodyBytes, a.statusCode, headers: a.headers, request: r);
    if (a == null && !answers.containsKey(what)) return http.Response('', 204, request: r);
    return http.Response.bytes(utf8.encode(jsonEncode(a)), 200, headers: {'content-type': 'application/json; charset=utf-8'}, request: r);
  }

  Future<void> install() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://fake.supabase.co',
      publishableKey: 'sb_publishable_teste',
      httpClient: MockClient(_handle),
      debug: false,
      authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage(), detectSessionInUri: false, autoRefreshToken: false),
    );
  }

  static http.Response error(int code, Map<String, Object?> body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), code, headers: {'content-type': 'application/json; charset=utf-8'});

  static Map<String, Object?> user({String id = 'u1', String email = 'ana@x.com', Map<String, Object?> meta = const {'display_name': 'Ana'}}) => {
        'id': id,
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': email,
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, Object?>{},
        'user_metadata': meta,
      };

  static Map<String, Object?> session({Map<String, Object?>? as}) {
    String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    final exp = DateTime.now().add(const Duration(hours: 5)).millisecondsSinceEpoch ~/ 1000;
    return {
      'access_token': '${b64({'alg': 'HS256', 'typ': 'JWT'})}.${b64({'sub': 'u1', 'exp': exp})}.${b64('x')}',
      'token_type': 'bearer',
      'expires_in': 18000,
      'expires_at': exp,
      'refresh_token': 'r',
      'user': as ?? user(),
    };
  }
}

/// Abridor de endereços que só anota (o login do Google abre uma página).
class FakeLauncher extends UrlLauncherPlatform {
  final List<String> opened = [];
  bool ok = true;

  @override
  LinkDelegate? get linkDelegate => null;
  @override
  Future<bool> canLaunch(String url) async => ok;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return ok;
  }

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => true;
  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => false;
}
