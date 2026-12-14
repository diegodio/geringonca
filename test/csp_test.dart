import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// A política de segurança da página (CSP) libera o script embutido pelo hash.
/// Se o script mudar sem atualizar o hash, o navegador o bloqueia: este teste avisa.
void main() {
  test('o hash do script embutido bate com a política de segurança', () {
    final html = File('web/index.html').readAsStringSync();
    final csp = RegExp(r'http-equiv="Content-Security-Policy" content="([^"]+)"').firstMatch(html)!.group(1)!;
    final scripts = RegExp(r'<script>(.*?)</script>', dotAll: true).allMatches(html).map((m) => m.group(1)!).toList();
    expect(scripts, isNotEmpty);
    for (final s in scripts) {
      final h = base64.encode(sha256.convert(utf8.encode(s)).bytes);
      expect(csp, contains("'sha256-$h'"), reason: 'atualize o hash do script embutido na CSP de web/index.html');
    }
    expect(csp, contains("object-src 'none'"));
  });
}
